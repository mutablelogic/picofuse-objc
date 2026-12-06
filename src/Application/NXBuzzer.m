#include "NXBuzzer+Private.h"
#include <Application/Application.h>
#include <picofuse/hw.h>

///////////////////////////////////////////////////////////////////////////////
// PRIVATE METHODS

// A duration in whole milliseconds, rounded up
static uint32_t milliseconds(NXDuration duration) {
  NXDuration ms = (duration - 1) / NXMillisecond + 1;
  return ms > UINT32_MAX ? UINT32_MAX : (uint32_t)ms;
}

@implementation NXBuzzer

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

+ (NXBuzzer *)buzzerWithPin:(uint8_t)pin {
  hw_gpio_t *gpio = hw_gpio_init(0, pin, hw_gpio_pwm);
  if (gpio == NULL) {
    return nil;
  }
  hw_pwm_config_t config = {.period_ns = 1000000u, .duty_percent = 0.0f, .enabled = true};
  hw_pwm_t *pwm = hw_pwm_init(gpio, NULL, NULL, &config);
  hw_buzzer_t *buzzer = pwm == NULL ? NULL : hw_buzzer_init_pwm(pwm);
  NXBuzzer *object = buzzer == NULL ? nil : [[[self alloc] init] autorelease];
  if (object == nil) {
    hw_buzzer_deinit(buzzer);
    hw_pwm_deinit(pwm);
    hw_gpio_deinit(gpio);
    return nil;
  }
  object->_buzzer = buzzer;
  object->_gpio = gpio;
  object->_pwm = pwm;
  return object;
}

// The board's own, which makes its pin and PWM, and releases them
+ (NXBuzzer *)default {
  hw_buzzer_t *buzzer = hw_buzzer_init_default();
  NXBuzzer *object = buzzer == NULL ? nil : [[[self alloc] init] autorelease];
  if (object == nil) {
    hw_buzzer_deinit(buzzer);
    return nil;
  }
  object->_buzzer = buzzer;
  return object;
}

- (void)dealloc {
  if (_owner != nil) {
    [_owner release];
  } else {
    hw_buzzer_deinit(_buzzer);
    hw_pwm_deinit(_pwm);
    hw_gpio_deinit(_gpio);
  }
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// METHODS

// picofuse's buzzer takes calls from several threads, one after another, so there's
// no lock here
- (BOOL)toneWithFrequency:(uint32_t)frequency duration:(NXDuration)duration {
  if (duration < 0) {
    hw_buzzer_stop(_buzzer);
    return NO;
  }
  return hw_buzzer_tone(_buzzer, frequency, duration == 0 ? 0 : milliseconds(duration));
}

- (void)stop {
  hw_buzzer_stop(_buzzer);
}

@end

@implementation NXBuzzer (Private)

// A buzzer for its owner's, as it is
+ (NXBuzzer *)buzzerWithBuzzer:(hw_buzzer_t *)buzzer owner:(id)owner {
  if (buzzer == NULL || owner == nil) {
    return nil;
  }
  NXBuzzer *object = [[[self alloc] init] autorelease];
  if (object != nil) {
    object->_buzzer = buzzer;
    object->_owner = [owner retain];
  }
  return object;
}

@end
