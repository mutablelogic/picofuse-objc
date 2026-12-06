/**
 * @file NXBuzzer.h
 * @brief Defines NXBuzzer, a piezo buzzer.
 */
#pragma once
#include <Foundation/Foundation.h>

/**
 * @brief A piezo buzzer on a pin driven by PWM, which sounds a tone, at a frequency,
 * for a duration.
 * @ingroup Application
 *
 * It's a buzzer of picofuse's hardware. A device can have a buzzer of its own too, such
 * as -[PimoroniPresto buzzer].
 *
 * \code
 * NXBuzzer *buzzer = [NXBuzzer default]; // or [NXBuzzer buzzerWithPin:43]
 * [buzzer toneWithFrequency:440 duration:200 * NXMillisecond];
 * \endcode
 *
 * A tone returns at once, and a timer silences it once its duration's up, so nothing
 * waits for it. A tone replaces one sounding. Buzzers can be used from any thread.
 *
 * Buzzers need picofuse's hardware to have started, which NXApplicationMain does before
 * it makes the delegate, or hw_init() does. It's the buzzer's from when it's made until
 * it's deallocated, and its pin is released, silent, then.
 *
 * \headerfile NXBuzzer.h Application/Application.h
 */
@interface NXBuzzer : NXObject {
@private
  void *_buzzer; ///< picofuse's buzzer
  void *_gpio;   ///< The pin, if the buzzer made it, or NULL
  void *_pwm;    ///< The PWM, if the buzzer made it, or NULL
  id _owner;     ///< What owns the buzzer, if this didn't make it, which is retained
}

/**
 * @brief Returns the board's own buzzer, such as a Pimoroni Presto's piezo.
 * @return The buzzer, which is silent, or nil if the board has none, as on a Mac or
 * Linux, or its pin's in use, such as by another default one, or a device which
 * has the buzzer, such as PimoroniPresto: use -[PimoroniPresto buzzer] then.
 */
+ (NXBuzzer *)default;

/**
 * @brief Returns a buzzer on a pin of bank 0 driven by PWM.
 * @return The buzzer, which is silent, or nil if the pin can't be driven by PWM, such
 * as on a Mac.
 */
+ (NXBuzzer *)buzzerWithPin:(uint8_t)pin;

/**
 * @brief Sounds a tone, which replaces one sounding.
 * @param frequency In hertz, from 20 to 20000.
 * @param duration How long it sounds for, rounded up to a millisecond, or 0 until it's
 * stopped.
 * @return YES if it's sounding, or NO if the frequency's out of range, the duration's
 * less than zero, or it can't, and it's silent.
 */
- (BOOL)toneWithFrequency:(uint32_t)frequency duration:(NXDuration)duration;

/**
 * @brief Silences it.
 */
- (void)stop;

@end
