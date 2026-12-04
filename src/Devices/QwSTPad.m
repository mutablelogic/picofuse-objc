#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/pimoroni/qwstpad.h>
#include <picofuse/hw.h>

@interface QwSTPad (Private) <NXEventSourcePrivate>
@end

// The I2C bus on Linux without "bus", which is a Raspberry Pi's, on its header
#define LINUX_BUS "/dev/i2c-1"

// How often a held button repeats without "repeat"
#define REPEAT_MS 100

// Its addresses, which are tried in order without "address"
static const uint8_t addresses[] = {DEV_QWSTPAD_I2C_ADDR, 0x23, 0x25, 0x27};

// The I2C device of a pad at an address, on a bus, which is an adapter, such as
// /dev/i2c-1, on Linux, or else the board's own, and its driver, or NULL if there
// isn't one
static dev_qwstpad_t *open_pad(NXString *bus, uint8_t address, hw_deviceio_t **out) {
#if defined(SYSTEM_NAME_LINUX)
  hw_deviceio_t *device = hw_i2c_init_device([bus length] > 0 ? [bus cStr] : LINUX_BUS, address);
#else
  (void)bus;
  hw_deviceio_t *device = hw_i2c_count() > 0 ? hw_i2c_init_default(address) : NULL;
#endif
  if (device == NULL) {
    return NULL;
  }
  dev_qwstpad_t *pad = hw_i2c_detect(device, address) ? dev_qwstpad_init(device) : NULL;
  if (pad == NULL) {
    hw_deviceio_deinit(device);
    return NULL;
  }
  *out = device;
  return pad;
}

@implementation QwSTPad

- (void)dealloc {
  dev_qwstpad_deinit(_pad);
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

- (BOOL)setLEDs:(uint8_t)leds {
  return dev_qwstpad_set_leds(_pad, leds) ? YES : NO;
}

- (uint8_t)address {
  return _address;
}

- (NXString *)description {
  return [NXString stringWithFormat:@"<QwSTPad 0x%02X>", (unsigned)_address];
}

///////////////////////////////////////////////////////////////////////////////
// INPUT DEVICE

// Its settings are bus, on Linux, address, or else the first it's found at, and
// repeat, in milliseconds. One which isn't found isn't made.
- (id)initWithArchive:(NXArchive *)archive {
  NXString *bus = [archive decodeObjectOfClass:[NXString class] forKey:@"bus"];
  uint8_t address = (uint8_t)NXDisplaySetting(archive, @"address", 0, 0x7F);
  uint16_t repeat = [archive containsKey:@"repeat"]
                        ? (uint16_t)NXDisplaySetting(archive, @"repeat", 0, UINT16_MAX)
                        : REPEAT_MS;
  if ([archive failed] || (self = [super init]) == nil) {
    [self release];
    return nil;
  }
  hw_deviceio_t *device = NULL;
  dev_qwstpad_t *pad = NULL;
  if (address != 0) {
    pad = open_pad(bus, address, &device);
  } else {
    for (size_t i = 0; i < sizeof(addresses) && pad == NULL; i++) {
      address = addresses[i];
      pad = open_pad(bus, address, &device);
    }
  }
  if (pad == NULL) {
    [self release];
    return nil;
  }
  _bus = device;
  _pad = pad;
  _path = [bus copy];
  _address = address;
  _repeat = repeat;
  return self;
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  return [archive encodeObject:_path forKey:@"bus"] &&
         [archive encodeUnsignedInt32:_address forKey:@"address"] &&
         [archive encodeUnsignedInt32:_repeat forKey:@"repeat"];
}

+ (NXString *)deviceHint {
  return @"Is it on the board's I2C bus, or the one \"bus\" names on Linux, such as "
         @"/dev/i2c-1, with I2C enabled, at 0x21, 0x23, 0x25 or 0x27?";
}

@end

@implementation QwSTPad (Private)

// picofuse's HID device, which reads its buttons on HID's polls
- (BOOL)attachToHID:(hid_t *)hid {
  BOOL attached;
  @synchronized(self) {
    if (_device == NULL) {
      dev_qwstpad_config_t config = {.repeat_interval_ms = _repeat};
      _device = dev_qwstpad_register_hid(hid, _pad, &config, self);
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

// Its buttons go to the target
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
