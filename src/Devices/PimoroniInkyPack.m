#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/pimoroni/inkypack.h>

// NXDisplay's event source methods, which draw it, which this extends with its buttons
@interface NXDisplay (Private) <NXEventSourcePrivate>
@end

@interface PimoroniInkyPack ()
- (BOOL)registerButtons;
@end

@implementation PimoroniInkyPack

+ (PimoroniInkyPack *)inkyPack {
  return [self inkyPackWithRotation:0];
}

+ (PimoroniInkyPack *)inkyPackWithRotation:(uint16_t)rotation {
  return [[[self alloc] initWithRotation:rotation] autorelease];
}

+ (PimoroniInkyPack *)inkyPackWithRotation:(uint16_t)rotation
                                     speed:(PimoroniInkyPackSpeed)speed
                                   partial:(uint8_t)partial {
  return [[[self alloc] initWithRotation:rotation speed:speed partial:partial] autorelease];
}

- (id)initWithRotation:(uint16_t)rotation {
  return [self initWithRotation:rotation speed:PimoroniInkyPackSpeedDefault partial:0];
}

// The pack owns its display, so it's freed with the pack
- (id)initWithRotation:(uint16_t)rotation
                 speed:(PimoroniInkyPackSpeed)speed
               partial:(uint8_t)partial {
  dev_uc8151_config_t config = {
      .rotation = rotation, .speed = (dev_uc8151_speed_t)speed, .partial = partial};
  dev_inkypack_t *pack = dev_inkypack_init(&config);
  _pack = pack;
  return [super initWithDisplay:dev_inkypack_display(pack)];
}

- (void)deinitDisplay:(pix_display_t *)display {
  (void)display;
  dev_inkypack_deinit(_pack);
  _pack = NULL;
}


///////////////////////////////////////////////////////////////////////////////
// DISPLAY DEVICE

// Its settings are rotate, partial, and speed: default, medium, fast or turbo
- (id)initWithArchive:(NXArchive *)archive {
  uint16_t rotation = (uint16_t)NXDisplaySetting(archive, @"rotate", 0, UINT16_MAX);
  uint8_t partial = (uint8_t)NXDisplaySetting(archive, @"partial", 0, UINT8_MAX);
  NXString *speed = [archive decodeObjectOfClass:[NXString class] forKey:@"speed"];
  if ([archive failed]) {
    [self release];
    return nil;
  }
  return [self initWithRotation:rotation
                          speed:[speed isEqual:@"turbo"]    ? PimoroniInkyPackSpeedTurbo
                                : [speed isEqual:@"fast"]   ? PimoroniInkyPackSpeedFast
                                : [speed isEqual:@"medium"] ? PimoroniInkyPackSpeedMedium
                                                            : PimoroniInkyPackSpeedDefault
                        partial:partial];
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  (void)archive;
  return YES;
}

+ (NXString *)deviceHint {
  return @"Is a Pimoroni Pico Inky Pack fitted?";
}

- (BOOL)isEPaper {
  return YES;
}


///////////////////////////////////////////////////////////////////////////////
// BUTTONS

- (void)dealloc {
  [_target release];
  [super dealloc];
}

- (BOOL)setTarget:(id)target selector:(SEL)selector {
  if (!NXDeviceTargetIsValid(target, selector)) {
    return NO;
  }
  id old;
  BOOL ok;
  @synchronized(self) {
    old = _target;
    _target = [target retain];
    _selector = target == nil ? NULL : selector;
    ok = [self registerButtons];
  }
  [old release];
  return ok;
}

// Its buttons, with a target, once it's attached, or NO if they can't be. Under its
// lock.
- (BOOL)registerButtons {
  if (_target == nil || _hid == NULL || _buttons) {
    return YES;
  }
  _buttons = dev_inkypack_register_hid(_pack, _hid, self) ? YES : NO;
  return _buttons;
}

// Drawn, and its buttons read, with a target: it's still drawn if they can't be
- (BOOL)attachToHID:(hid_t *)hid {
  if (![super attachToHID:hid]) {
    return NO;
  }
  @synchronized(self) {
    _hid = hid;
    if (![self registerButtons]) {
      NXLog(@"%@: its buttons can't be read", self);
    }
  }
  return YES;
}

- (void)detachFromHID:(hid_t *)hid {
  @synchronized(self) {
    if (_buttons) {
      NXDeviceDeregister(hid, self);
      _buttons = NO;
    }
    _hid = NULL;
  }
  [super detachFromHID:hid];
}

// Each button is its own HID device, registered with this as its userdata
- (BOOL)ownsEvent:(hid_event_t *)event {
  BOOL owns;
  @synchronized(self) {
    owns = _buttons && event->device != NULL && hid_device_userdata(event->device) == self;
  }
  return owns;
}

// Presses and releases go to the target, if it's still attached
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
  NXDeviceSendInput(target, selector, event, self);
  [target release];
}

@end
