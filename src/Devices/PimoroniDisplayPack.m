#include "NXDisplayDevice+Private.h"
#include "../Application/NXLight+Private.h"
#include <picofuse/dev/pimoroni/picodisplay.h>

// NXDisplay's event source methods, which draw it, which this extends with its buttons
@interface NXDisplay (Private) <NXEventSourcePrivate>
@end

@interface PimoroniDisplayPack ()
- (BOOL)registerButtons;
@end

@implementation PimoroniDisplayPack

+ (PimoroniDisplayPack *)displayPack {
  return [self displayPackWithRotation:90];
}

+ (PimoroniDisplayPack *)displayPackWithRotation:(uint16_t)rotation {
  return [[[self alloc] initWithRotation:rotation] autorelease];
}

+ (PimoroniDisplayPack *)displayPackWithSize:(PimoroniDisplayPackSize)size
                                    rotation:(uint16_t)rotation {
  return [[[self alloc] initWithSize:size rotation:rotation] autorelease];
}

- (id)initWithRotation:(uint16_t)rotation {
  return [self initWithSize:PimoroniDisplayPack114 rotation:rotation];
}

// The pack owns its display, so it's freed with the pack
- (id)initWithSize:(PimoroniDisplayPackSize)size rotation:(uint16_t)rotation {
  dev_picodisplay_t *pack = size == PimoroniDisplayPack28 ? dev_picodisplay28_init(rotation)
                            : size == PimoroniDisplayPack114 ? dev_picodisplay_init(rotation)
                                                             : NULL;
  _pack = pack;
  return [super initWithDisplay:dev_picodisplay_display(pack)];
}

- (NXLight *)light {
  return [NXLight lightWithLED:dev_picodisplay_led(_pack) owner:self count:1];
}

- (NXLight *)backlight {
  return [NXLight lightWithLED:dev_picodisplay_backlight(_pack) owner:self count:1];
}

- (void)deinitDisplay:(pix_display_t *)display {
  (void)display;
  dev_picodisplay_deinit(_pack);
  _pack = NULL;
}


///////////////////////////////////////////////////////////////////////////////
// DISPLAY DEVICE

// Its settings are inches, 1.14 or 2.8, which is 1.14 without it, and rotate, which is
// 90 without it
- (id)initWithArchive:(NXArchive *)archive {
  float inches = [archive containsKey:@"inches"] ? [archive decodeFloat32ForKey:@"inches"] : 1.14f;
  uint16_t rotation = (uint16_t)NXDisplaySetting(archive, @"rotate", 90, UINT16_MAX);
  if ([archive failed]) {
    [self release];
    return nil;
  }
  return [self initWithSize:inches > 2 ? PimoroniDisplayPack28 : PimoroniDisplayPack114
                   rotation:rotation];
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  NXSize size = [self size];
  return [archive encodeFloat32:(size.width > 240 || size.height > 240) ? 2.8f : 1.14f
                         forKey:@"inches"];
}

+ (NXString *)deviceHint {
  return @"Is a Pimoroni Pico Display Pack fitted?";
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
  _buttons = dev_picodisplay_register_hid(_pack, _hid, self) ? YES : NO;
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
