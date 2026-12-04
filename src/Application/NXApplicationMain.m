#include "NXApplication+Private.h"
#include "NXEventSource+Private.h"
#include <Application/Application.h>
#include <picofuse/hid.h>
#include <picofuse/hw.h>
#include <picofuse/sys.h>
#include <runtime/gcc/runtime.h>

///////////////////////////////////////////////////////////////////////////////
// GLOBALS

// The status for a command line which doesn't parse, and for a delegate which can't
// be made
#define STATUS_USAGE 2
#define STATUS_FAILED 1

///////////////////////////////////////////////////////////////////////////////
// SIGNALS

// A source which terminates the application on a signal, with 128 + its number
@interface NXSignalSource : NXObject <NXEventSourcePrivate> {
@private
  void *_device;
}
@end

@implementation NXSignalSource

- (BOOL)attachToHID:(hid_t *)hid {
  BOOL attached = NO;
  @synchronized(self) {
    if (_device == NULL) {
      _device = hid_register_signal(hid, NULL);
    }
    attached = _device != NULL;
  }
  return attached;
}

- (void)detachFromHID:(hid_t *)hid {
  @synchronized(self) {
    if (_device != NULL) {
      hid_deregister(hid, _device);
      _device = NULL;
    }
  }
}

- (BOOL)ownsEvent:(hid_event_t *)event {
  BOOL owns;
  @synchronized(self) {
    owns = _device != NULL && event->type == hid_event_type_signal && event->device == _device;
  }
  return owns;
}

- (void)handleEvent:(hid_event_t *)event {
  int number;
  switch (event->data.signal.signal) {
  case sys_env_signal_int:
    number = 2;
    break;
  case sys_env_signal_quit:
    number = 3;
    break;
  default:
    number = 15;
    break;
  }
  [[NXApplication sharedApplication] terminateWithSignal:number];
}

@end

///////////////////////////////////////////////////////////////////////////////
// HELP

static NXString *const HELP = @"help";

// Writes a line to standard output
static void write_line(NXString *line) {
  NXStream *stream = [NXStream standardOutput];
  [stream writeString:line];
  [stream writeString:@"\n"];
}

///////////////////////////////////////////////////////////////////////////////
// MAIN

// Returns YES if a flag has a name, long or short
static BOOL has_name(NXArray *flags, NXString *name) {
  for (id flag in flags) {
    if (object_isKindOfClass(flag, [NXArgument class]) &&
        ([[(NXArgument *)flag name] isEqual:name] ||
         [[(NXArgument *)flag shortName] isEqual:name])) {
      return YES;
    }
  }
  return NO;
}

// Parses the command line, with --help added unless a flag has that name already, and
// -h unless a flag has that. Returns the flags' values, or nil with a status to return.
static NXMap *parse(NXEnvironment *environment, NXArray *flags, int *status) {
  NXArray *all = [NXArray array];
  if (all == nil) {
    *status = STATUS_FAILED;
    return nil;
  }
  for (id flag in flags) {
    if (![all appendObject:flag]) {
      *status = STATUS_FAILED;
      return nil;
    }
  }
  BOOL hasHelp = has_name(flags, HELP);
  if (!hasHelp) {
    NXArgument *help = [NXArgument argumentWithName:HELP short:has_name(flags, @"h") ? nil : @"h"];
    if (help == nil || ![all appendObject:help]) {
      *status = STATUS_FAILED;
      return nil;
    }
  }

  NXString *error = nil;
  NXMap *values = [environment parseFlags:all error:&error];
  if (values == nil) {
    write_line([NXString stringWithFormat:@"%@: %@", [environment name], error]);
    *status = STATUS_USAGE;
    return nil;
  }
  if (!hasHelp && [[values objectForKey:HELP] boolValue]) {
    write_line([NXString stringWithFormat:@"Usage: %@ [flags]", [environment name]]);
    [environment writeUsageToStream:[NXStream standardOutput] flags:all];
    *status = 0;
    return nil;
  }
  if (!hasHelp) {
    [values removeObjectForKey:HELP];
  }
  return values;
}

// The delegate class's flags, if it has them
static NXArray *flags_of(Class delegateClass) {
  SEL selector = @selector(commandLineFlags);
  if (!class_respondsToSelector(object_getClass(delegateClass), selector)) {
    return nil;
  }
  void (*imp)(void) = (void (*)(void))objc_msg_lookup(delegateClass, selector);
  return ((NXArray * (*)(id, SEL)) imp)(delegateClass, selector);
}

// The Devices framework's manager's class, with NXApplicationFeatureDevices: it's
// found by name, as Application can't link Devices, and is linked when the program
// has the JSON file of devices DEVICES names (see picofuse_objc_devices.cmake)
static Class manager_class(NXApplicationFeatures features) {
  if (!(features & NXApplicationFeatureDevices)) {
    return Nil;
  }
  Class cls = objc_lookupClass("NXDeviceManager");
  if (cls == Nil) {
    write_line(@"NXApplicationMain: there's no NXDeviceManager: build with "
               @"FRAMEWORKS Devices, and a JSON file of devices beside its sources");
  }
  return cls;
}

// The Filesystem framework's manager, with the board's volumes, with
// NXApplicationFeatureFiles, which is retained: it's found by name, as Application can't link Filesystem, and is linked
// when the program has FRAMEWORKS Filesystem (see picofuse_objc.cmake)
static id make_file_manager(NXApplicationFeatures features) {
  if (!(features & NXApplicationFeatureFiles)) {
    return nil;
  }
  Class cls = objc_lookupClass("NXFileManager");
  if (cls == Nil) {
    write_line(@"NXApplicationMain: there's no NXFileManager: build with FRAMEWORKS Filesystem");
    return nil;
  }
  SEL selector = @selector(initWithBoard);
  id files = [cls alloc];
  if (files == nil) {
    return nil;
  }
  void (*imp)(void) = (void (*)(void))objc_msg_lookup(files, selector);
  return ((id (*)(id, SEL))imp)(files, selector);
}

// The delegate's flags, and the manager's, if there's one
static NXArray *all_flags(Class delegateClass, Class managerClass) {
  NXArray *flags = flags_of(delegateClass);
  NXArray *managed = managerClass == Nil ? nil : flags_of(managerClass);
  if ([managed count] == 0) {
    return flags;
  }
  NXArray *all = [NXArray array];
  for (id flag in flags) {
    [all appendObject:flag];
  }
  for (id flag in managed) {
    [all appendObject:flag];
  }
  return all;
}

// The manager, made with the flags' values, which is retained
static id make_manager(Class managerClass, NXMap *values) {
  SEL selector = @selector(initWithFlags:);
  id manager = [managerClass alloc];
  if (manager == nil) {
    return nil;
  }
  void (*imp)(void) = (void (*)(void))objc_msg_lookup(manager, selector);
  return ((id (*)(id, SEL, NXMap *))imp)(manager, selector, values);
}

int NXApplicationMain(int argc, char **argv, NXApplicationFeatures features,
                      Class delegateClass) {
#if defined(SYSTEM_NAME_PICO)
  // A Pico has no command line, and main() isn't given one
  argc = 0;
  argv = NULL;
#endif
  sys_stdio_t stdio = sys_stdio_none;
  if (features & NXApplicationFeatureStdioRTT) {
    stdio = sys_stdio_rtt;
  } else if (features & NXApplicationFeatureStdioUSB) {
    stdio = sys_stdio_usb;
  }
  sys_init(argc, argv, 0, stdio);

  // The hardware, before the delegate is made, so it can make pins
  hw_init();
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  if (pool == nil) {
    sys_panicf("NXApplicationMain out of memory");
  }
  NXApplication *application = [NXApplication sharedApplication];
  int status = STATUS_FAILED;

  // The delegate's class, which conforms to the protocol
  id delegate = nil;
  if (delegateClass == Nil ||
      !class_conformsTo(delegateClass, (objc_protocol_t *)@protocol(NXApplicationDelegate))) {
    write_line(@"NXApplicationMain: the delegate isn't an NXApplicationDelegate");
  } else {
    // The command line
    Class managerClass = manager_class(features);
    NXEnvironment *environment = [NXEnvironment environmentWithArgc:argc argv:argv];
    NXMap *values = environment == nil
                        ? nil
                        : parse(environment, all_flags(delegateClass, managerClass), &status);
    if (values != nil) {
      // The flags, and the devices, before the delegate's made, so it can have them
      [application setEnvironment:environment flags:values];
      if (managerClass != Nil) {
        id manager = make_manager(managerClass, values);
        [application setDeviceManager:manager];
        [manager release];
      }
      id files = make_file_manager(features);
      [application setFileManager:files];
      [files release];
      delegate = [[delegateClass alloc] init];
      if (delegate == nil) {
        write_line(@"NXApplicationMain: the delegate couldn't be made");
      }
    }
  }

  if (delegate != nil) {
    [application setDelegate:delegate];
    [application setWorkers:(features & NXApplicationFeatureMulticore) ? 0 : 1];

    // The run loop polls the hardware, which feeds the watchdog
    [application setHardware:YES];
    hw_watchdog_t *watchdog = NULL;
    if (features & NXApplicationFeatureWatchdog) {
      watchdog = hw_watchdog_init();
      if (watchdog != NULL) {
        [application setWatchdogReset:hw_watchdog_did_reset(watchdog)];
        hw_watchdog_enable(watchdog, true);
      } else {
        NXDebug(@"NXApplicationMain: there's no watchdog");
      }
    }
    NXSignalSource *signals = nil;
    if (features & NXApplicationFeatureSignals) {
      signals = [[NXSignalSource alloc] init];
      if (signals == nil || ![application attachEventSource:signals]) {
        NXDebug(@"NXApplicationMain: signals can't be handled");
      }
    }

    status = [application run];

    if (signals != nil) {
      [application detachEventSource:signals];
      [signals release];
    }
    if (watchdog != NULL) {
      hw_watchdog_enable(watchdog, false);
      hw_watchdog_deinit(watchdog);
    }
    [application setHardware:NO];
    [application setWatchdogReset:NO];
    [application setDelegate:nil];
    [delegate release];
  }
  [application setFileManager:nil]; // before the devices, whose volumes it may have
  [application setDeviceManager:nil];

  // The hardware stops once the delegate and the pool are released, which may have
  // pins. The system keeps running, as on a Pico sys_exit() halts, so this couldn't
  // return.
  [application setEnvironment:nil flags:nil];
  [pool release];
  hw_exit();
  return status;
}
