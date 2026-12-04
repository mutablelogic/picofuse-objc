#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/bme680.h>
#include <picofuse/hw.h>

@interface BME680Sensor (Private) <NXEventSourcePrivate>
@end

// The I2C device of a BME680 at an address, and its driver, or NULL if there isn't one
static dev_bme680_t *open_bme680(uint8_t address, hw_deviceio_t **bus) {
  if (hw_i2c_count() == 0) {
    return NULL;
  }
  hw_deviceio_t *device = hw_i2c_init_default(address);
  if (device == NULL) {
    return NULL;
  }
  dev_bme680_t *bme680 = hw_i2c_detect(device, address) ? dev_bme680_init(device, NULL) : NULL;
  if (bme680 == NULL) {
    hw_deviceio_deinit(device);
    return NULL;
  }
  *bus = device;
  return bme680;
}

@implementation BME680Sensor

- (void)dealloc {
  dev_bme680_deinit(_bme680);
  hw_deviceio_deinit(_bus);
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
  return [NXString stringWithFormat:@"<BME680Sensor 0x%02X>", (unsigned)_address];
}

///////////////////////////////////////////////////////////////////////////////
// SENSOR DEVICE

// Its settings are address, or else whichever it's found at, and interval, in
// milliseconds. One which isn't found isn't made.
- (id)initWithArchive:(NXArchive *)archive {
  uint8_t address = (uint8_t)NXDisplaySetting(archive, @"address", 0, 0x7F);
  uint32_t interval = NXDisplaySetting(archive, @"interval", 0, UINT32_MAX);
  if ([archive failed] || (self = [super init]) == nil) {
    [self release];
    return nil;
  }
  hw_deviceio_t *bus = NULL;
  dev_bme680_t *bme680 = NULL;
  if (address != 0) {
    bme680 = open_bme680(address, &bus);
  } else {
    address = DEV_BME680_I2C_ADDR_PRIMARY;
    bme680 = open_bme680(address, &bus);
    if (bme680 == NULL) {
      address = DEV_BME680_I2C_ADDR_SECONDARY;
      bme680 = open_bme680(address, &bus);
    }
  }
  if (bme680 == NULL) {
    [self release];
    return nil;
  }
  _bus = bus;
  _bme680 = bme680;
  _address = address;
  _interval = interval;
  return self;
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  return [archive encodeUnsignedInt32:_address forKey:@"address"] &&
         [archive encodeUnsignedInt32:_interval forKey:@"interval"];
}

+ (NXString *)deviceHint {
  return @"Is it on the board's I2C bus, at 0x76 or 0x77?";
}

@end

@implementation BME680Sensor (Private)

// picofuse's HID sensor, which reads it every interval
- (BOOL)attachToHID:(hid_t *)hid {
  BOOL attached;
  @synchronized(self) {
    if (_device == NULL) {
      _device = dev_bme680_register_hid(hid, _bme680, _interval, self);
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
