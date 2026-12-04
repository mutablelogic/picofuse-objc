#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/ltr559.h>
#include <picofuse/hw.h>

@interface LTR559Sensor (Private) <NXEventSourcePrivate>
@end

// The I2C bus on Linux without "bus", which is a Raspberry Pi's, on its header
#define LINUX_BUS "/dev/i2c-1"

// The I2C device of an LTR-559 on a bus, which is an adapter, such as /dev/i2c-1, on
// Linux, or else the board's own, and its driver, or NULL if there isn't one
static dev_ltr559_t *open_ltr559(NXString *bus, hw_deviceio_t **out) {
#if defined(SYSTEM_NAME_LINUX)
  hw_deviceio_t *device = hw_i2c_init_device([bus length] > 0 ? [bus cStr] : LINUX_BUS, DEV_LTR559_I2C_ADDR);
#else
  (void)bus;
  hw_deviceio_t *device = hw_i2c_count() > 0 ? hw_i2c_init_default(DEV_LTR559_I2C_ADDR) : NULL;
#endif
  if (device == NULL) {
    return NULL;
  }
  dev_ltr559_t *ltr559 = hw_i2c_detect(device, DEV_LTR559_I2C_ADDR) ? dev_ltr559_init(device, NULL) : NULL;
  if (ltr559 == NULL) {
    hw_deviceio_deinit(device);
    return NULL;
  }
  *out = device;
  return ltr559;
}

@implementation LTR559Sensor

- (void)dealloc {
  dev_ltr559_deinit(_ltr559);
  hw_deviceio_deinit(_bus);
  [_path release];
  [_target release];
  [super dealloc];
}

- (BOOL)setTarget:(id)target selector:(SEL)selector {
  if (!NXDeviceTargetIsValid(target, selector)) {
    return NO;
  }
  id old;
  @synchronized(self) {
    old = _target;
    _target = [target retain];
    _selector = target == nil ? NULL : selector;
  }
  [old release];
  return YES;
}

- (uint8_t)address {
  return DEV_LTR559_I2C_ADDR;
}

- (NXString *)description {
  return [NXString stringWithFormat:@"<LTR559Sensor 0x%02X>", (unsigned)DEV_LTR559_I2C_ADDR];
}

///////////////////////////////////////////////////////////////////////////////
// SENSOR DEVICE

// Its settings are bus, on Linux, and interval, in milliseconds. One which isn't
// found isn't made.
- (id)initWithArchive:(NXArchive *)archive {
  NXString *bus = [archive decodeObjectOfClass:[NXString class] forKey:@"bus"];
  uint32_t interval = NXDisplaySetting(archive, @"interval", 0, UINT32_MAX);
  if ([archive failed] || (self = [super init]) == nil) {
    [self release];
    return nil;
  }
  hw_deviceio_t *device = NULL;
  dev_ltr559_t *ltr559 = open_ltr559(bus, &device);
  if (ltr559 == NULL) {
    [self release];
    return nil;
  }
  _bus = device;
  _ltr559 = ltr559;
  _path = [bus copy];
  _interval = interval;
  return self;
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  return [archive encodeObject:_path forKey:@"bus"] &&
         [archive encodeUnsignedInt32:_interval forKey:@"interval"];
}

+ (NXString *)deviceHint {
  return @"Is it on the board's I2C bus, or the one \"bus\" names on Linux, such as "
         @"/dev/i2c-1, with I2C enabled, at 0x23?";
}

@end

@implementation LTR559Sensor (Private)

// picofuse's HID sensor, which reads it every interval
- (BOOL)attachToHID:(hid_t *)hid {
  BOOL attached;
  @synchronized(self) {
    if (_device == NULL) {
      _device = dev_ltr559_register_hid(hid, _ltr559, _interval, self);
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
    owns = _device != NULL && event->device == _device;
  }
  return owns;
}

// Its readings go to the target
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
