#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/lsm6ds3.h>
#include <picofuse/hw.h>

@interface LSM6DS3Sensor (Private) <NXEventSourcePrivate>
@end

// The I2C bus on Linux without "bus", which is a Raspberry Pi's, on its header
#define LINUX_BUS "/dev/i2c-1"

// The I2C device of a LSM6DS3 at an address, on a bus, which is an adapter, such as
// /dev/i2c-1, on Linux, or else the board's own, and its driver, or NULL if there
// isn't one
static dev_lsm6ds3_t *open_lsm6ds3(NXString *bus, uint8_t address, hw_deviceio_t **out) {
#if defined(SYSTEM_NAME_LINUX)
  hw_deviceio_t *device = hw_i2c_init_device([bus length] > 0 ? [bus cStr] : LINUX_BUS, address);
#else
  (void)bus;
  hw_deviceio_t *device = hw_i2c_count() > 0 ? hw_i2c_init_default(address) : NULL;
#endif
  if (device == NULL) {
    return NULL;
  }
  dev_lsm6ds3_t *lsm6ds3 = hw_i2c_detect(device, address) ? dev_lsm6ds3_init(device, NULL) : NULL;
  if (lsm6ds3 == NULL) {
    hw_deviceio_deinit(device);
    return NULL;
  }
  *out = device;
  return lsm6ds3;
}

@implementation LSM6DS3Sensor

- (void)dealloc {
  dev_lsm6ds3_deinit(_lsm6ds3);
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
  return _address;
}

- (NXString *)description {
  return [NXString stringWithFormat:@"<LSM6DS3Sensor 0x%02X>", (unsigned)_address];
}

///////////////////////////////////////////////////////////////////////////////
// SENSOR DEVICE

// Its settings are bus, on Linux, address, or else whichever it's found at, and
// interval, in milliseconds. One which isn't found isn't made.
- (id)initWithArchive:(NXArchive *)archive {
  NXString *bus = [archive decodeObjectOfClass:[NXString class] forKey:@"bus"];
  uint8_t address = (uint8_t)NXDisplaySetting(archive, @"address", 0, 0x7F);
  uint32_t interval = NXDisplaySetting(archive, @"interval", 0, UINT32_MAX);
  if ([archive failed] || (self = [super init]) == nil) {
    [self release];
    return nil;
  }
  hw_deviceio_t *device = NULL;
  dev_lsm6ds3_t *lsm6ds3 = NULL;
  if (address != 0) {
    lsm6ds3 = open_lsm6ds3(bus, address, &device);
  } else {
    address = DEV_LSM6DS3_I2C_ADDR_PRIMARY;
    lsm6ds3 = open_lsm6ds3(bus, address, &device);
    if (lsm6ds3 == NULL) {
      address = DEV_LSM6DS3_I2C_ADDR_SECONDARY;
      lsm6ds3 = open_lsm6ds3(bus, address, &device);
    }
  }
  if (lsm6ds3 == NULL) {
    [self release];
    return nil;
  }
  _bus = device;
  _lsm6ds3 = lsm6ds3;
  _path = [bus copy];
  _address = address;
  _interval = interval;
  return self;
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  return [archive encodeObject:_path forKey:@"bus"] &&
         [archive encodeUnsignedInt32:_address forKey:@"address"] &&
         [archive encodeUnsignedInt32:_interval forKey:@"interval"];
}

+ (NXString *)deviceHint {
  return @"Is it on the board's I2C bus, or the one \"bus\" names on Linux, such as "
         @"/dev/i2c-1, with I2C enabled, at 0x6A or 0x6B?";
}

@end

@implementation LSM6DS3Sensor (Private)

// picofuse's HID sensor, which reads it every interval
- (BOOL)attachToHID:(hid_t *)hid {
  BOOL attached;
  @synchronized(self) {
    if (_device == NULL) {
      _device = dev_lsm6ds3_register_hid(hid, _lsm6ds3, _interval, self);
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
