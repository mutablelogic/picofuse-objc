#include "../Application/NXEventSource+Private.h"
#include "../Application/NXInputEvent+Private.h"
#include "../Application/NXBuzzer+Private.h"
#include "../Application/NXLight+Private.h"
#include "NXMethod+Private.h"
#include <Devices/Devices.h>
#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/pimoroni/presto.h>
#include <runtime/gcc/runtime.h>

// NXDisplay's event source methods, which draw it, which this extends with touch
@interface NXDisplay (Private) <NXEventSourcePrivate>
@end

@interface PimoroniPresto (Touch)
- (BOOL)registerTouch;
@end

@implementation PimoroniPresto

+ (PimoroniPresto *)presto {
  return [self prestoWithSize:240 rotation:0 clock:PimoroniPrestoClockKeep];
}

+ (PimoroniPresto *)prestoWithSize:(uint16_t)size
                          rotation:(uint16_t)rotation
                             clock:(PimoroniPrestoClock)clock {
  return [[[self alloc] initWithSize:size rotation:rotation clock:clock] autorelease];
}

// The Presto owns its display, so it's freed with the Presto
- (id)initWithSize:(uint16_t)size rotation:(uint16_t)rotation clock:(PimoroniPrestoClock)clock {
  dev_presto_t *presto = NULL;
  if ((size == 240 || size == 480) &&
      (clock == PimoroniPrestoClockKeep || clock == PimoroniPrestoClock150MHz ||
       clock == PimoroniPrestoClock200MHz)) {
    dev_presto_config_t config = {
        .size = size == 480 ? dev_presto_size_480 : dev_presto_size_240,
        .rotation = rotation,
        .clock = clock == PimoroniPrestoClock200MHz   ? dev_presto_clock_200mhz
                 : clock == PimoroniPrestoClock150MHz ? dev_presto_clock_150mhz
                                                      : dev_presto_clock_keep,
    };
    presto = dev_presto_init(&config);
  }
  _presto = presto;
  return [super initWithDisplay:dev_presto_display(presto)];
}

- (NXLight *)backlight {
  return [NXLight lightWithLED:dev_presto_backlight(_presto) owner:self count:1];
}

- (NXBuzzer *)buzzer {
  return [NXBuzzer buzzerWithBuzzer:dev_presto_buzzer(_presto) owner:self];
}

- (BOOL)setTarget:(id)target selector:(SEL)selector {
  if (target != nil) {
    if (selector == NULL || NXMethodArguments(selector) != 1) {
      return NO;
    }
    const char *types = object_getMethodTypes(target, selector);
    if (types == NULL || !NXMethodReturnsScalar(types) || !NXMethodTakesObject(types)) {
      return NO;
    }
  }
  id old;
  BOOL ok;
  @synchronized(self) {
    old = _target;
    _target = [target retain];
    _selector = target == nil ? NULL : selector;
    ok = [self registerTouch];
  }
  [old release];
  return ok;
}

- (void)dealloc {
  [_target release];
  [super dealloc];
}

- (void)deinitDisplay:(pix_display_t *)display {
  (void)display;
  dev_presto_deinit(_presto);
  _presto = NULL;
}


///////////////////////////////////////////////////////////////////////////////
// DISPLAY DEVICE

// Its settings are size, 240 or 480, which is 240 without it, rotate, and clock, in
// MHz, 150 or 200, which is as it is without it
- (id)initWithArchive:(NXArchive *)archive {
  uint16_t size = (uint16_t)NXDisplaySetting(archive, @"size", 240, UINT16_MAX);
  uint16_t rotation = (uint16_t)NXDisplaySetting(archive, @"rotate", 0, UINT16_MAX);
  uint32_t mhz = NXDisplaySetting(archive, @"clock", 0, UINT32_MAX);
  if ([archive failed]) {
    [self release];
    return nil;
  }
  return [self initWithSize:size
                   rotation:rotation
                      clock:mhz == 200   ? PimoroniPrestoClock200MHz
                            : mhz == 150 ? PimoroniPrestoClock150MHz
                                         : PimoroniPrestoClockKeep];
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  return [archive encodeUnsignedInt32:[self size].width forKey:@"size"];
}

+ (NXString *)deviceHint {
  return @"Is this a Pimoroni Presto?";
}

@end

@implementation PimoroniPresto (Touch)

// Its touch HID device, with a target, once it's attached, which sets up the
// touchscreen, or NO if it doesn't answer. Under its lock.
- (BOOL)registerTouch {
  if (_target == nil || _hid == NULL || _device != NULL) {
    return YES;
  }
  _device = dev_presto_register_hid(_presto, _hid, NULL);
  return _device != NULL;
}

// Drawn, and touched, with a target, if the touchscreen answers: it's still drawn if
// it doesn't
- (BOOL)attachToHID:(hid_t *)hid {
  if (![super attachToHID:hid]) {
    return NO;
  }
  @synchronized(self) {
    _hid = hid;
    if (![self registerTouch]) {
      NXLog(@"%@: the touchscreen doesn't answer", self);
    }
  }
  return YES;
}

- (void)detachFromHID:(hid_t *)hid {
  @synchronized(self) {
    if (_device != NULL) {
      hid_deregister(hid, _device);
      _device = NULL;
    }
    _hid = NULL;
  }
  [super detachFromHID:hid];
}

- (BOOL)ownsEvent:(hid_event_t *)event {
  BOOL owns;
  @synchronized(self) {
    owns = _device != NULL && event->device == _device;
  }
  return owns;
}

// Touches go to the target, if there is one, and it's still attached, as it may have
// been detached since the application found it was
- (void)handleEvent:(hid_event_t *)event {
  if (![self ownsEvent:event]) {
    return;
  }
  id target;
  SEL selector;
  @synchronized(self) {
    target = [_target retain];
    selector = _selector;
  }
  NXInputEvent *input = target == nil ? nil : [NXInputEvent eventWithHIDEvent:event source:self];
  if (input != nil) {
    void (*imp)(void) = (void (*)(void))objc_msg_lookup(target, selector);
    ((void (*)(id, SEL, id))imp)(target, selector, input);
  }
  [target release];
}

@end
