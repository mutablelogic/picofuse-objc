#include "NXEventSource+Private.h"
#include "NXMethod+Private.h"
#include <Application/Application.h>
#include <picofuse/hid.h>
#include <picofuse/hw.h>
#include <runtime/gcc/runtime.h>

///////////////////////////////////////////////////////////////////////////////
// NXPin

@implementation NXPin

- (uint8_t)bank {
  return _bank;
}

- (uint8_t)pin {
  return _pin;
}

- (BOOL)boolValue {
  return NO;
}

- (NXString *)description {
  return [NXString stringWithFormat:@"<%s %u:%u %s>", object_getClassName(self),
                                    (unsigned)_bank, (unsigned)_pin,
                                    [self boolValue] ? "high" : "low"];
}

@end

///////////////////////////////////////////////////////////////////////////////
// NXDigitalOutput

@implementation NXDigitalOutput

+ (NXDigitalOutput *)outputWithPin:(uint8_t)pin {
  return [self outputWithBank:0 pin:pin];
}

+ (NXDigitalOutput *)outputWithBank:(uint8_t)bank pin:(uint8_t)pin {
  hw_gpio_t *gpio = hw_gpio_init(bank, pin, hw_gpio_output);
  if (gpio == NULL) {
    return nil;
  }
  NXDigitalOutput *output = [[[self alloc] init] autorelease];
  if (output == nil) {
    hw_gpio_deinit(gpio);
    return nil;
  }
  output->_bank = bank;
  output->_pin = pin;
  output->_gpio = gpio;
  hw_gpio_set(gpio, false);
  return output;
}

- (void)dealloc {
  if (_gpio != NULL) {
    hw_gpio_deinit(_gpio);
  }
  [super dealloc];
}

- (BOOL)boolValue {
  return _gpio != NULL && hw_gpio_get(_gpio);
}

- (void)setBoolValue:(BOOL)value {
  if (_gpio != NULL) {
    hw_gpio_set(_gpio, value);
  }
}

- (void)toggle {
  @synchronized(self) {
    [self setBoolValue:![self boolValue]];
  }
}

@end

///////////////////////////////////////////////////////////////////////////////
// NXDigitalInput

@interface NXDigitalInput (Private) <NXEventSourcePrivate>
- (void)attachEdgesToHID:(hid_t *)hid;
@end

// Numbers each attachment, which its events carry as their keycode, so those from one
// before can't be taken for this one's
static uint16_t attachments = 0;

// An input which isn't debounced: each edge of its pin is a keycode event of its HID
// device, whose userdata is the attachment. Called in an interrupt on a Pico, or on a
// thread of the pin's own, so it only queues them.
static void _edge(hw_gpio_t *gpio, hw_gpio_event_t event, void *userdata) {
  (void)gpio;
  hid_device_t *device = userdata;
  uint16_t keycode = (uint16_t)(uintptr_t)hid_device_userdata(device);
  if (event & hw_gpio_rising) {
    hid_event_queue_keycode(device, hid_state_on, keycode);
  }
  if (event & hw_gpio_falling) {
    hid_event_queue_keycode(device, hid_state_off, keycode);
  }
}

@implementation NXDigitalInput

+ (NXDigitalInput *)inputWithPin:(uint8_t)pin
                            pull:(NXPinPull)pull
                          target:(id)target
                        selector:(SEL)selector {
  return [self inputWithBank:0 pin:pin pull:pull target:target selector:selector];
}

+ (NXDigitalInput *)inputWithBank:(uint8_t)bank
                              pin:(uint8_t)pin
                             pull:(NXPinPull)pull
                           target:(id)target
                         selector:(SEL)selector {
  if (target == nil || selector == NULL || NXMethodArguments(selector) != 1 ||
      (pull != NXPinPullNone && pull != NXPinPullUp && pull != NXPinPullDown)) {
    return nil;
  }
  const char *types = object_getMethodTypes(target, selector);
  if (types == NULL || !NXMethodReturnsScalar(types) || !NXMethodTakesObject(types)) {
    return nil;
  }
  NXDigitalInput *input = [[[self alloc] init] autorelease];
  if (input != nil) {
    input->_bank = bank;
    input->_pin = pin;
    input->_pull = pull;
    input->_target = [target retain];
    input->_selector = selector;
  }
  return input;
}

+ (NXDigitalInput *)userButtonWithTarget:(id)target selector:(SEL)selector {
  // Which pin it is, if the board has one
  hw_gpio_t *gpio = hw_gpio_init_userbutton();
  if (gpio == NULL) {
    return nil;
  }
  uint8_t bank = hw_gpio_bank(gpio);
  uint8_t pin = hw_gpio_pin(gpio);
  hw_gpio_deinit(gpio);

  NXDigitalInput *input = [self inputWithBank:bank
                                          pin:pin
                                         pull:NXPinPullUp
                                       target:target
                                     selector:selector];
  if (input != nil) {
    input->_userButton = YES;
  }
  return input;
}

- (void)dealloc {
  [_target release];
  [super dealloc];
}

- (NXPinPull)pull {
  return _pull;
}

- (BOOL)isAttached {
  BOOL attached;
  @synchronized(self) {
    attached = _device != NULL;
  }
  return attached;
}

- (BOOL)isDebounced {
  BOOL debounced;
  @synchronized(self) {
    debounced = !_undebounced;
  }
  return debounced;
}

- (void)setDebounced:(BOOL)debounced {
  @synchronized(self) {
    _undebounced = !debounced;
  }
}

- (BOOL)boolValue {
  BOOL value = NO;
  @synchronized(self) {
    if (_device != NULL) {
      hw_gpio_t *gpio = _gpio != NULL ? _gpio : hid_device_handle(_device);
      value = gpio != NULL && hw_gpio_get(gpio);
    }
  }
  return value;
}

@end

@implementation NXDigitalInput (Private)

// A HID GPIO device, whose events carry the number of this attachment as their keycode
- (BOOL)attachToHID:(hid_t *)hid {
  BOOL attached = NO;
  @synchronized(self) {
    if (_device == NULL) {
      @synchronized([NXDigitalInput class]) {
        attachments = attachments == UINT16_MAX ? 1 : attachments + 1;
        _attachment = attachments;
      }
      if (_undebounced) {
        [self attachEdgesToHID:hid];
      } else if (_userButton) {
        _device = hid_register_user_button(hid, _attachment, NULL);
      } else if (_pull == NXPinPullUp) {
        _device = hid_register_gpio_pullup(hid, _bank, _pin, _attachment, false, NULL);
      } else if (_pull == NXPinPullDown) {
        _device = hid_register_gpio_pulldown(hid, _bank, _pin, _attachment, false, NULL);
      } else {
        _device = hid_register_gpio_input(hid, _bank, _pin, _attachment, NULL);
      }
    }
    attached = _device != NULL;
  }
  return attached;
}

// The pin, and a HID device of its own for its edges, which aren't debounced
- (void)attachEdgesToHID:(hid_t *)hid {
  hw_gpio_mode_t mode = _pull == NXPinPullUp     ? hw_gpio_pullup
                        : _pull == NXPinPullDown ? hw_gpio_pulldown
                                                 : hw_gpio_input;
  hw_gpio_t *gpio = _userButton ? hw_gpio_init_userbutton() : hw_gpio_init(_bank, _pin, mode);
  if (gpio == NULL) {
    return;
  }
  uint32_t id = ((uint32_t)_bank << 16) | (uint32_t)_pin;
  hid_device_t *device = hid_register(hid, "gpio-edges", id, hid_type_other, hid_class_unknown,
                                      0, (void *)(uintptr_t)_attachment,
                                      (hid_device_callbacks_t){0});
  if (device == NULL) {
    hw_gpio_deinit(gpio);
    return;
  }
  if (!hw_gpio_set_callback(gpio, _edge, device)) {
    hw_gpio_deinit(gpio);
    hid_deregister(hid, device);
    return;
  }
  _gpio = gpio;
  _device = device;
}

- (void)detachFromHID:(hid_t *)hid {
  @synchronized(self) {
    // The pin's first, which stops its callback, so no more of its edges are queued
    if (_gpio != NULL) {
      hw_gpio_deinit(_gpio);
      _gpio = NULL;
    }
    if (_device != NULL) {
      hid_deregister(hid, _device);
      _device = NULL;
    }
  }
}

- (BOOL)ownsEvent:(hid_event_t *)event {
  BOOL owns;
  @synchronized(self) {
    owns = _device != NULL && event->type == hid_event_type_keycode &&
           event->device == _device && event->data.keycode.keycode == _attachment;
  }
  return owns;
}

// Sends the message, if the event is still this attachment's: it may have been
// detached and attached again since the application found it was
- (void)handleEvent:(hid_event_t *)event {
  if (![self ownsEvent:event]) {
    return;
  }
  [self retain];
  void (*imp)(void) = (void (*)(void))objc_msg_lookup(_target, _selector);
  ((void (*)(id, SEL, id))imp)(_target, _selector, self);
  [self release];
}

@end
