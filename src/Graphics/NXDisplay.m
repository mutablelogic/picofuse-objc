#include "../Application/NXApplication+Private.h"
#include "../Application/NXEventSource+Private.h"
#include "NXGraphicsContext+Private.h"
#include <Graphics/Graphics.h>
#include <picofuse/pix.h>
#include <picofuse/sys.h>
#include <runtime/gcc/runtime.h>
#if !defined(SYSTEM_NAME_PICO)
#include <pthread.h>
#endif

@interface NXDisplay (Private) <NXEventSourcePrivate>
- (void)drawBitmap:(pix_bitmap_t *)bitmap;
- (void)waitForDraw;
@end

// The thread which is running, which isn't 0. On a Pico, each worker is a core of its
// own, and Objective-C doesn't run in an interrupt, so it's the core.
static uintptr_t current_thread(void) {
#if defined(SYSTEM_NAME_PICO)
  return (uintptr_t)sys_thread_core() + 1;
#else
  return (uintptr_t)pthread_self();
#endif
}

// pix's display manager, while the run loop runs: on every worker, each display which
// has changed, is ready, and is attached, so has a draw callback, has its draw posted,
// and whichever worker takes it draws it. A display which was released while it drew
// is deallocated with the event's pool, once pix has finished with it.
static pix_t *displays = NULL;

static void start_displays(sys_event_queue_t *queue) {
  displays = pix_init(queue);
  if (displays == NULL) {
    sys_panicf("-[NXApplication run] the displays couldn't be started");
  }
}

static void poll_displays(void) {
  pix_poll(displays);
}

static BOOL handle_display(sys_event_t event) {
  if (!pix_event_owned(displays, event)) {
    return NO;
  }
  pix_draw(displays, event);
  return YES;
}

static void stop_displays(void) {
  pix_deinit(displays);
  displays = NULL;
}

static const NXApplicationHandler display_handler = {
    .start = start_displays,
    .poll = poll_displays,
    .handle = handle_display,
    .stop = stop_displays,
};

// pix's draw callback, while it's attached: pix_display_deinit() waits for it to
// return, so the display is there until it does
static void draw_display(pix_display_t *display, pix_bitmap_t *bitmap, void *userdata) {
  (void)display;
  [(NXDisplay *)userdata drawBitmap:bitmap];
}

@implementation NXDisplay

- (id)initWithDisplay:(pix_display_t *)display {
  self = [super init];
  if (self == nil) {
    return nil;
  }
  _display = display;
  _context = [[NXGraphicsContext alloc] init];
  if (_display == NULL || _context == nil) {
    [self release];
    return nil;
  }
  return self;
}

- (void)dealloc {
  // It isn't attached, as the application retains it then, so isn't drawn from here,
  // and freeing the pix display waits for a draw which is running
  if (_display != NULL) {
    pix_display_set_callback(_display, NULL, NULL);
    [self deinitDisplay:_display];
    _display = NULL;
  }
  [_context release];
  [super dealloc];
}

- (void)deinitDisplay:(pix_display_t *)display {
  pix_display_deinit(display);
}

- (pix_display_t *)display {
  return _display;
}

- (NXSize)size {
  pix_size_t size = pix_display_size(_display);
  return NXMakeSize(size.w, size.h);
}

- (BOOL)isEPaper {
  return NO;
}

- (id<NXDisplayDelegate>)delegate {
  return _delegate;
}

- (void)setDelegate:(id<NXDisplayDelegate>)delegate {
  _delegate = delegate;
  [self setNeedsDisplay];
}

- (void)setInterval:(NXDuration)interval {
  uint32_t ms = interval <= 0 ? 0 : NXDurationMilliseconds(interval);
  pix_display_set_interval(_display, interval > 0 && ms == 0 ? 1 : ms);
}

- (void)setNeedsDisplay {
  pix_display_invalidate_all(_display);
}

- (void)setNeedsDisplayInRect:(NXRect)rect {
  pix_display_invalidate(_display, (pix_point_t){.x = rect.origin.x, .y = rect.origin.y},
                         (pix_size_t){.w = rect.size.width, .h = rect.size.height});
}

- (BOOL)isAttached {
  return _attached;
}

@end

@implementation NXDisplay (Private)

// The delegate draws what has changed, if it can, with the context for this bitmap,
// unless it's been detached since pix took its callback. It's retained until the event
// is done, so its delegate can detach and release it, as pix_display_deinit() waits
// for the draw.
- (void)drawBitmap:(pix_bitmap_t *)bitmap {
  @synchronized(self) {
    if (!_attached) {
      return;
    }
    _drawing = current_thread();
  }
  [[self retain] autorelease];
  pix_point_t origin = {0};
  pix_size_t size = bitmap->size;
  pix_display_dirty(_display, &origin, &size);
  NXRect rect = NXMakeRect(origin.x, origin.y, size.w, size.h);

  id<NXDisplayDelegate> delegate = _delegate;
  SEL selector = @selector(display:drawRect:inContext:);
  if (delegate != nil && class_respondsToSelector(object_getClass(delegate), selector)) {
    [_context setBitmap:bitmap];
    void (*imp)(void) = (void (*)(void))objc_msg_lookup(delegate, selector);
    ((void (*)(id, SEL, id, NXRect, id))imp)(delegate, selector, self, rect, _context);
    [_context setBitmap:NULL];
  }
  @synchronized(self) {
    _drawing = 0;
  }
}

// It's drawn while it's attached, and the application runs
- (BOOL)attachToHID:(hid_t *)hid {
  (void)hid;
  if (!NXApplicationAddHandler(&display_handler)) {
    return NO;
  }
  @synchronized(self) {
    _attached = YES;
  }
  pix_display_set_callback(_display, draw_display, self);
  return YES;
}

// No draw starts once it's not attached. This is under the application's lock, which
// a delegate may want while it draws, so one which has started is waited for after,
// by -detachDisplay:.
- (void)detachFromHID:(hid_t *)hid {
  (void)hid;
  @synchronized(self) {
    _attached = NO;
  }
  pix_display_set_callback(_display, NULL, NULL);
}

// Waits for a draw which started on another thread. One on this thread is its delegate
// detaching it, which can't wait for itself.
- (void)waitForDraw {
  uintptr_t thread = current_thread();
  for (;;) {
    uintptr_t drawing;
    @synchronized(self) {
      drawing = _drawing;
    }
    if (drawing == 0 || drawing == thread) {
      break;
    }
    sys_sleep_ms(1);
  }
}

- (BOOL)ownsEvent:(hid_event_t *)event {
  (void)event;
  return NO;
}

- (void)handleEvent:(hid_event_t *)event {
  (void)event;
}

@end

@implementation NXApplication (Graphics)

- (BOOL)attachDisplay:(NXDisplay *)display {
  return [self attachEventSource:display];
}

// It's retained while a draw on another worker finishes, as detaching it can release it
- (void)detachDisplay:(NXDisplay *)display {
  [display retain];
  [self detachEventSource:display];
  [display waitForDraw];
  [display release];
}

@end
