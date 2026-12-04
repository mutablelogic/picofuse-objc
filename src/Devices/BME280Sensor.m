#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/bme280.h>
#include <picofuse/hw.h>

@interface BME280Sensor (Private) <NXEventSourcePrivate>
@end

// The I2C bus on Linux without "bus", which is a Raspberry Pi's, on its header
#define LINUX_BUS "/dev/i2c-1"

// The I2C device of a BME280 at an address, on a bus, which is an adapter, such as
// /dev/i2c-1, on Linux, or else the board's own, and its driver, or NULL if there
// isn't one
static dev_bme280_t *open_bme280(NXString *bus, uint8_t address, hw_deviceio_t **out) {
#if defined(SYSTEM_NAME_LINUX)
  hw_deviceio_t *device = hw_i2c_init_device([bus length] > 0 ? [bus cStr] : LINUX_BUS, address);
#else
  (void)bus;
  hw_deviceio_t *device = hw_i2c_count() > 0 ? hw_i2c_init_default(address) : NULL;
#endif
  if (device == NULL) {
    return NULL;
  }
  dev_bme280_t *bme280 = hw_i2c_detect(device, address) ? dev_bme280_init(device, NULL) : NULL;
  if (bme280 == NULL) {
    hw_deviceio_deinit(device);
    return NULL;
  }
  *out = device;
  return bme280;
}

@implementation BME280Sensor

- (void)dealloc {
  dev_bme280_deinit(_bme280);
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
  return [NXString stringWithFormat:@"<BME280Sensor 0x%02X>", (unsigned)_address];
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
  dev_bme280_t *bme280 = NULL;
  if (address != 0) {
    bme280 = open_bme280(bus, address, &device);
  } else {
    address = DEV_BME280_I2C_ADDR_PRIMARY;
    bme280 = open_bme280(bus, address, &device);
    if (bme280 == NULL) {
      address = DEV_BME280_I2C_ADDR_SECONDARY;
      bme280 = open_bme280(bus, address, &device);
    }
  }
  if (bme280 == NULL) {
    [self release];
    return nil;
  }
  _bus = device;
  _bme280 = bme280;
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
         @"/dev/i2c-1, with I2C enabled, at 0x76 or 0x77?";
}

@end

@implementation BME280Sensor (Private)

// picofuse's HID sensor, which reads it every interval
- (BOOL)attachToHID:(hid_t *)hid {
  BOOL attached;
  @synchronized(self) {
    if (_device == NULL) {
      _device = dev_bme280_register_hid(hid, _bme280, _interval, self);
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
