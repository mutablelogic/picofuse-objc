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

// Tones and stops are one at a time, as picofuse's buzzer can lose its timer to two at
// once, such as from timers firing together: locked on its owner, which other wrappers
// of the same buzzer share, or else on itself
- (BOOL)toneWithFrequency:(uint32_t)frequency duration:(NXDuration)duration {
  BOOL sounding;
  @synchronized(_owner ?: self) {
    if (duration < 0) {
      hw_buzzer_stop(_buzzer);
      sounding = NO;
    } else {
      sounding =
          hw_buzzer_tone(_buzzer, frequency, duration == 0 ? 0 : milliseconds(duration));
    }
  }
  return sounding;
}

- (void)stop {
  @synchronized(_owner ?: self) {
    hw_buzzer_stop(_buzzer);
  }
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
