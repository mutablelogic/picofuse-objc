#include "NXApplication+Private.h"
#include "NXEventSource+Private.h"
#include "NXRunLoop+Private.h"
#include <Application/Application.h>
#include <picofuse/hid.h>
#include <picofuse/hw.h>
#include <picofuse/sys.h>
#include <runtime/gcc/runtime.h>

static NXApplication *shared = nil;

// Other frameworks' poll functions: set once each, before the count which publishes it
#define NXAPPLICATION_POLLS 4
static void (*polls[NXAPPLICATION_POLLS])(void) = {NULL};
static sys_atomic_t poll_count = {0};

// Other frameworks' handlers: set once each, before the count which publishes it
#define NXAPPLICATION_HANDLERS 4
static const NXApplicationHandler *handlers[NXAPPLICATION_HANDLERS] = {NULL};
static sys_atomic_t handler_count = {0};

// Held while the hardware's polled - see NXApplicationHardwareLock()
static NXObject *hardware_lock = nil;

BOOL NXApplicationAddPoll(void (*poll)(void)) {
  if (poll == NULL) {
    return NO;
  }
  BOOL added = NO;
  @synchronized([NXApplication class]) {
    uint32_t count = sys_atomic_get(&poll_count);
    for (uint32_t i = 0; i < count && !added; i++) {
      added = polls[i] == poll;
    }
    if (!added && count < NXAPPLICATION_POLLS) {
      polls[count] = poll;
      sys_atomic_set(&poll_count, count + 1);
      added = YES;
    }
  }
  return added;
}

@interface NXApplication (Private)
- (BOOL)handleHIDEvent:(sys_event_t)event;
- (void)pollHID;
- (void)startHandler:(const NXApplicationHandler *)handler;
@end

// Started then if the run loop's running, and only then published to the workers, under
// the application's lock, so it's started once, by this or as the run loop starts
BOOL NXApplicationAddHandler(const NXApplicationHandler *handler) {
  if (handler == NULL) {
    return NO;
  }
  NXApplication *app = [NXApplication sharedApplication];
  BOOL found = NO;
  BOOL added = NO;
  @synchronized(app) {
    @synchronized([NXApplication class]) {
      uint32_t count = sys_atomic_get(&handler_count);
      for (uint32_t i = 0; i < count && !found; i++) {
        found = handlers[i] == handler;
      }
      if (!found && count < NXAPPLICATION_HANDLERS) {
        [app startHandler:handler];
        handlers[count] = handler;
        sys_atomic_set(&handler_count, count + 1);
        added = YES;
      }
    }
  }
  return found || added;
}

// The run loop's event handler and poll function, for HID and the other frameworks
static BOOL handle_event(sys_event_t event) {
  if ([shared handleHIDEvent:event]) {
    return YES;
  }
  uint32_t count = sys_atomic_get(&handler_count);
  for (uint32_t i = 0; i < count; i++) {
    if (handlers[i]->handle != NULL && handlers[i]->handle(event)) {
      return YES;
    }
  }
  return NO;
}

static void poll_hid(void) {
  [shared pollHID];
}

// Returns the index of an object in an array, by identity, or NXNotFound
static size_t index_of(NXArray *array, id object) {
  for (size_t i = 0; i < [array count]; i++) {
    if ([array objectAtIndex:i] == object) {
      return i;
    }
  }
  return NXNotFound;
}

@implementation NXApplication

+ (NXApplication *)sharedApplication {
  @synchronized([NXApplication class]) {
    if (shared == nil) {
      shared = [[NXApplication alloc] init];
      if (shared == nil) {
        sys_panicf("+[NXApplication sharedApplication] out of memory");
      }
    }
  }
  return shared;
}

+ (int)run {
  return [[self sharedApplication] run];
}

- (id)init {
  self = [super init];
  if (self != nil) {
    _runLoop = [[NXRunLoop alloc] init];
    _sources = [[NXArray alloc] init];
    if (_runLoop == nil || _sources == nil) {
      [self release];
      return nil;
    }
    [_runLoop setDelegate:self];
    [_runLoop setEventHandler:handle_event poll:poll_hid];
    _workers = 1;
  }
  return self;
}

- (void)dealloc {
  [_runLoop release];
  [_sources release];
  [_environment release];
  [_flags release];
  [(id)_fileManager release];
  [(id)_deviceManager release];
  [super dealloc];
}

- (int)run {
  _signal = 0;
  return [_runLoop runWithWorkers:_workers];
}

- (NXRunLoop *)runLoop {
  return _runLoop;
}

- (NXEnvironment *)environment {
  return _environment;
}

- (NXMap *)flags {
  return _flags;
}

- (NXDeviceManager *)deviceManager {
  return _deviceManager;
}

- (NXFileManager *)fileManager {
  return _fileManager;
}

- (uint8_t)workers {
  return _workers;
}

- (void)setWorkers:(uint8_t)workers {
  _workers = workers;
}

- (id<NXApplicationDelegate>)delegate {
  return _delegate;
}

- (void)setDelegate:(id<NXApplicationDelegate>)delegate {
  _delegate = delegate;
}

- (void)terminateWithStatus:(int)status {
  [_runLoop shutdownWithStatus:status];
}

- (BOOL)attachEventSource:(id<NXEventSource>)source {
  if (source == nil ||
      !class_conformsTo(object_getClass(source),
                        (objc_protocol_t *)@protocol(NXEventSourcePrivate))) {
    return NO;
  }
  BOOL attached = NO;
  @synchronized(self) {
    if (index_of(_sources, source) == NXNotFound &&
        (_hid == NULL || [(id<NXEventSourcePrivate>)source attachToHID:_hid])) {
      attached = [_sources appendObject:source];
      if (!attached && _hid != NULL) {
        [(id<NXEventSourcePrivate>)source detachFromHID:_hid];
      }
    }
  }
  return attached;
}

- (void)detachEventSource:(id<NXEventSource>)source {
  id detached = nil;
  @synchronized(self) {
    size_t index = index_of(_sources, source);
    if (index != NXNotFound) {
      detached = [[_sources objectAtIndex:index] retain];
      if (_hid != NULL) {
        [(id<NXEventSourcePrivate>)source detachFromHID:_hid];
      }
      [_sources removeObjectAtIndex:index];
    }
  }
  // Messages it's still sending finish before this returns: outside the lock, as a
  // target may attach or detach sources
  if (detached != nil &&
      class_respondsToSelector(object_getClass(detached), @selector(waitForMessages))) {
    [detached waitForMessages];
  }
  [detached release];
}

// HID starts on the run loop's queue, with every source attached, before any event is
// dispatched
- (void)runLoopDidStart:(NXRunLoop *)runLoop {
  // Sources which can't start, such as when there's no HID timer left, are detached
  NXArray *failed = [NXArray array];
  @synchronized(self) {
    _hid = hid_init([runLoop queue]);
    if (_hid == NULL) {
      sys_panicf("-[NXApplication run] HID couldn't be initialized");
    }
    uint32_t count = sys_atomic_get(&handler_count);
    for (uint32_t i = 0; i < count; i++) {
      [self startHandler:handlers[i]];
    }
    // In the order they were attached, so the first get what HID has
    size_t i = 0;
    while (i < [_sources count]) {
      id<NXEventSourcePrivate> source = [_sources objectAtIndex:i];
      if ([source attachToHID:_hid]) {
        i++;
      } else {
        [failed appendObject:source];
        [_sources removeObjectAtIndex:i];
      }
    }
  }
  (void)failed; // released with the pool, outside the lock
  // The delegate's method with the watchdog's reset if it has it, or else the one without
  SEL selector = @selector(applicationDidStart:watchdogReset:);
  SEL plain = @selector(applicationDidStart:);
  if (_delegate != nil && class_respondsToSelector(object_getClass(_delegate), selector)) {
    void (*imp)(void) = (void (*)(void))objc_msg_lookup(_delegate, selector);
    ((void (*)(id, SEL, id, BOOL))imp)(_delegate, selector, self, _watchdogReset);
  } else if (_delegate != nil && class_respondsToSelector(object_getClass(_delegate), plain)) {
    void (*imp)(void) = (void (*)(void))objc_msg_lookup(_delegate, plain);
    ((void (*)(id, SEL, id))imp)(_delegate, plain, self);
  }
}

// Once every worker has finished, the delegate is told, then every source is detached
// and HID stops
- (void)runLoopWillStop:(NXRunLoop *)runLoop {
  (void)runLoop;
  SEL selector = @selector(applicationWillTerminate:signal:);
  if (_delegate != nil && class_respondsToSelector(object_getClass(_delegate), selector)) {
    void (*imp)(void) = (void (*)(void))objc_msg_lookup(_delegate, selector);
    ((void (*)(id, SEL, id, int))imp)(_delegate, selector, self, _signal);
  }
  @synchronized(self) {
    for (id<NXEventSourcePrivate> source in _sources) {
      [source detachFromHID:_hid];
    }
    hid_deinit(_hid);
    _hid = NULL;
    uint32_t count = sys_atomic_get(&handler_count);
    for (uint32_t i = 0; i < count; i++) {
      if (handlers[i]->stop != NULL) {
        handlers[i]->stop();
      }
    }
  }
}

@end

@implementation NXApplication (Private)

// A HID event goes to the source it's from, if it's still attached, and is then freed.
// One from a device which was deregistered since it was queued isn't handled, as a
// source which detaches and another which attaches can have the same device slot.
- (BOOL)handleHIDEvent:(sys_event_t)event {
  hid_t *hid = _hid;
  if (hid == NULL || !hid_event_owned(hid, event)) {
    return NO;
  }
  // From a device which has gone since it was queued, even if its slot's another's
  // now, so it isn't handled
  if (!hid_event_current(event)) {
    hid_event_free(event);
    return YES;
  }
  id<NXEventSourcePrivate> source = nil;
  @synchronized(self) {
    for (id<NXEventSourcePrivate> s in _sources) {
      if ([s ownsEvent:event]) {
        source = (id<NXEventSourcePrivate>)[(NXObject *)s retain];
        break;
      }
    }
  }
  [source handleEvent:event];
  [(NXObject *)source release];
  hid_event_free(event);
  return YES;
}

// While it runs, which is while there's HID
- (void)startHandler:(const NXApplicationHandler *)handler {
  if (_hid != NULL && handler->start != NULL) {
    handler->start([_runLoop queue]);
  }
}

// On every worker, after each event, or every few ms without one: HID, the hardware and
// other frameworks' handlers, which skip the parts tied to the main worker elsewhere; and
// on the main worker only, other frameworks' poll functions
- (void)pollHID {
  hid_t *hid = _hid;
  if (hid != NULL) {
    hid_poll(hid);
  }
  if (_hardware) {
    @synchronized(NXApplicationHardwareLock()) {
      hw_poll();
    }
  }
  uint32_t handled = sys_atomic_get(&handler_count);
  for (uint32_t i = 0; i < handled; i++) {
    if (handlers[i]->poll != NULL) {
      handlers[i]->poll();
    }
  }
  if (!sys_runloop_main()) {
    return;
  }
  uint32_t count = sys_atomic_get(&poll_count);
  for (uint32_t i = 0; i < count; i++) {
    polls[i]();
  }
}

@end

@implementation NXApplication (Main)

- (void)setEnvironment:(NXEnvironment *)environment flags:(NXMap *)flags {
  [_environment release];
  [_flags release];
  _environment = [environment retain];
  _flags = [flags retain];
}

- (void)setDeviceManager:(NXDeviceManager *)deviceManager {
  [(id)_deviceManager release];
  _deviceManager = [(id)deviceManager retain];
}

- (void)setFileManager:(NXFileManager *)fileManager {
  [(id)_fileManager release];
  _fileManager = [(id)fileManager retain];
}

- (void)setHardware:(BOOL)hardware {
  _hardware = hardware;
}

- (void)setWatchdogReset:(BOOL)reset {
  _watchdogReset = reset;
}

- (void)terminateWithSignal:(int)signal {
  _signal = signal;
  [self terminateWithStatus:128 + signal];
}

@end

id NXApplicationHardwareLock(void) {
  @synchronized([NXApplication class]) {
    if (hardware_lock == nil) {
      hardware_lock = [[NXObject alloc] init];
    }
  }
  return hardware_lock;
}
