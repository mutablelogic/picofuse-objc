// NXBuzzer: on a Pimoroni Presto, its piezo on GP43, or else GP2 on a Pico, a tone
// for a duration, and one shorter than a millisecond, until it's stopped, and one
// replacing it, each read back from the pin, which toggles while it sounds and is low
// once it's silent; a frequency out of range, or a duration less than zero, refused;
// and a buzzer on a pin made, and made again once released, and the board's own, on a
// board with one, such as a Presto. Where there's no PWM, as on a Mac, or GPIO, as in a container, there's no
// buzzer, and no default one.
#include "../../src/Application/NXBuzzer+Private.h"
#include <Application/Application.h>
#include <picofuse/hw.h>
#include <test/test.h>

// The Presto's piezo, from CMake, or else GP2
#if defined(SYSTEM_NAME_PICO) && !defined(BUZZER_PIN)
#define BUZZER_PIN 2
#endif

// The board's own buzzer's pin, or HW_BUZZER_GPIO_NONE
#define DEFAULT_BUZZER_PIN hw_buzzer_gpio_default()

#if defined(BUZZER_PIN)
// How often the pin changes over 10 ms, which is about 17 times at 880 Hz, and none
// when it's silent
static unsigned toggles(hw_gpio_t *gpio) {
  unsigned count = 0;
  bool last = hw_gpio_get(gpio);
  uint64_t until = sys_timestamp_ms() + 10;
  while (sys_timestamp_ms() < until) {
    bool level = hw_gpio_get(gpio);
    count += level != last;
    last = level;
  }
  return count;
}

// Sounding, or silent and low, which is from the end of the PWM's period, as a Pico's
// takes a new level then: a few milliseconds, for the tones here
static BOOL sounding(hw_gpio_t *gpio) {
  return toggles(gpio) > 4;
}
static BOOL silent(hw_gpio_t *gpio) {
  sys_sleep_ms(5);
  return toggles(gpio) == 0 && !hw_gpio_get(gpio);
}
#endif

test_main(0) {
  hw_init(); // as NXApplicationMain does

#if defined(BUZZER_PIN)
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];

  // Made here, so the pin can be read back, as a device's buzzer is
  hw_gpio_t *gpio = hw_gpio_init(0, BUZZER_PIN, hw_gpio_pwm);
  test_assert(gpio != NULL);
  hw_pwm_config_t config = {.period_ns = 1000000u, .duty_percent = 0.0f, .enabled = true};
  hw_pwm_t *pwm = hw_pwm_init(gpio, NULL, NULL, &config);
  test_assert(pwm != NULL);
  hw_buzzer_t *hw = hw_buzzer_init_pwm(pwm);
  test_assert(hw != NULL);
  NXBuzzer *buzzer = [NXBuzzer buzzerWithBuzzer:hw owner:[[[NXObject alloc] init] autorelease]];
  test_assert(buzzer != nil);
  test_assert(silent(gpio));

  // For a duration, then silent
  test_assert([buzzer toneWithFrequency:880 duration:100 * NXMillisecond]);
  test_assert(sounding(gpio));
  sys_sleep_ms(150);
  test_assert(silent(gpio));

  // Shorter than a millisecond, which is rounded up to one, rather than down to
  // sounding until it's stopped
  test_assert([buzzer toneWithFrequency:880 duration:NXMicrosecond]);
  sys_sleep_ms(20);
  test_assert(silent(gpio));

  // Until it's stopped, and replaced by one for a duration, which isn't
  test_assert([buzzer toneWithFrequency:440 duration:0]);
  sys_sleep_ms(100);
  test_assert(sounding(gpio));
  test_assert([buzzer toneWithFrequency:660 duration:100 * NXMillisecond]);
  sys_sleep_ms(150);
  test_assert(silent(gpio));
  test_assert([buzzer toneWithFrequency:440 duration:0]);
  test_assert(sounding(gpio));
  [buzzer stop];
  test_assert(silent(gpio));

  // Out of range, or less than zero, refused, and silent
  test_assert(![buzzer toneWithFrequency:19 duration:100 * NXMillisecond]);
  test_assert(![buzzer toneWithFrequency:20001 duration:100 * NXMillisecond]);
  test_assert([buzzer toneWithFrequency:440 duration:0]);
  test_assert(![buzzer toneWithFrequency:440 duration:-1]);
  test_assert(silent(gpio));
  [pool release];
  hw_buzzer_deinit(hw);
  hw_pwm_deinit(pwm);
  hw_gpio_deinit(gpio);

  // On a pin, and released with it, so it can be made again
  pool = [[NXAutoreleasePool alloc] init];
  test_assert([NXBuzzer buzzerWithPin:BUZZER_PIN] != nil);
  [pool release];
  pool = [[NXAutoreleasePool alloc] init];
  test_assert([NXBuzzer buzzerWithPin:BUZZER_PIN] != nil);
  [pool release];

  // The board's own, which sounds, on a board with one, made again once released,
  // but not twice at once, as its pin's in use; none on other boards
  pool = [[NXAutoreleasePool alloc] init];
  NXBuzzer *board = [NXBuzzer default];
  if (DEFAULT_BUZZER_PIN != HW_BUZZER_GPIO_NONE) {
    test_assert(board != nil);
    test_assert([NXBuzzer default] == nil);
    test_assert([board toneWithFrequency:880 duration:50 * NXMillisecond]);
    sys_sleep_ms(100);
  } else {
    test_assert(board == nil);
  }
  [pool release];
  if (DEFAULT_BUZZER_PIN != HW_BUZZER_GPIO_NONE) {
    pool = [[NXAutoreleasePool alloc] init];
    test_assert([NXBuzzer default] != nil);
    [pool release];
  }
#else
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  NXBuzzer *buzzer = [NXBuzzer buzzerWithPin:17];
  sys_printf("[application_009] buzzer=%s\n", buzzer == nil ? "none" : "made");
  test_assert(DEFAULT_BUZZER_PIN == HW_BUZZER_GPIO_NONE);
  test_assert([NXBuzzer default] == nil);
  [buzzer toneWithFrequency:440 duration:NXMillisecond];
  [pool release];
#endif

  hw_exit();
}
