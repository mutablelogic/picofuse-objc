// NXBuzzer: on a Pimoroni Presto, its piezo on GP43, or else GP2 on a Pico, a tone
// for a duration, until it's stopped, and one replacing it, and a frequency out of
// range, or a duration less than zero, refused. Where there's no PWM, as on a Mac, or
// GPIO, as in a container, there's no buzzer.
#include <Application/Application.h>
#include <picofuse/hw.h>
#include <test/test.h>

// The Presto's piezo, from CMake, or else GP2
#if defined(SYSTEM_NAME_PICO) && !defined(BUZZER_PIN)
#define BUZZER_PIN 2
#endif

test_main(0) {
  hw_init(); // as NXApplicationMain does

#if defined(BUZZER_PIN)
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  NXBuzzer *buzzer = [NXBuzzer buzzerWithPin:BUZZER_PIN];
  test_assert(buzzer != nil);

  // For a duration, and until it's stopped, and replacing one sounding
  test_assert([buzzer toneWithFrequency:880 duration:100 * NXMillisecond]);
  sys_sleep_ms(150);
  test_assert([buzzer toneWithFrequency:440 duration:0]);
  sys_sleep_ms(100);
  test_assert([buzzer toneWithFrequency:660 duration:100 * NXMillisecond]);
  sys_sleep_ms(150);
  [buzzer stop];

  // Out of range, or less than zero, refused
  test_assert(![buzzer toneWithFrequency:19 duration:100 * NXMillisecond]);
  test_assert(![buzzer toneWithFrequency:20001 duration:100 * NXMillisecond]);
  test_assert(![buzzer toneWithFrequency:440 duration:-1]);

  // The pin's released with it, so it can be made again
  [pool release];
  pool = [[NXAutoreleasePool alloc] init];
  test_assert([NXBuzzer buzzerWithPin:BUZZER_PIN] != nil);
  [pool release];
#else
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  NXBuzzer *buzzer = [NXBuzzer buzzerWithPin:17];
  sys_printf("[application_009] buzzer=%s\n", buzzer == nil ? "none" : "made");
  [buzzer toneWithFrequency:440 duration:NXMillisecond];
  [pool release];
#endif

  hw_exit();
}
