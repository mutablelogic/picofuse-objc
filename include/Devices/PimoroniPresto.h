/**
 * @file PimoroniPresto.h
 * @brief Defines the PimoroniPresto class, Pimoroni's Presto.
 */
#pragma once
#include <Graphics/NXDisplay.h>
#include "NXDeviceManager.h"

/**
 * @brief The system clock a Presto sets as it starts.
 * @ingroup Devices
 */
typedef enum {
  PimoroniPrestoClockKeep = 0, ///< As it is
  PimoroniPrestoClock150MHz,   ///< 150 MHz, the RP2350's rating
  PimoroniPrestoClock200MHz,   ///< 200 MHz, faster than its rating, for more frames a second
} PimoroniPrestoClock;

/**
 * @brief Pimoroni's Presto: a 480x480 color display, as 240x240 doubled, in SRAM, or
 * 480x480, in two framebuffers in PSRAM which swap, so it doesn't tear, and its
 * touchscreen.
 * @ingroup Devices
 *
 * Its backlight is on when it's made, and can be changed with -backlight. With a
 * target, set with -setTarget:selector:, each touch while it's attached with
 * -[NXApplication attachDisplay:] is an NXMoveEvent, in the display's pixels, for up to
 * two fingers, in slots 0 and 1. Setting the
 * system clock changes the clock of peripherals such as UARTs, SPI and PWM, so make it
 * before they're set up.
 *
 * The display runs from interrupts on the core which makes it, which only that core
 * can stop, so the Presto, and its backlight, which retains it, must be released on
 * the same core, or picofuse panics. An application with one worker, as by default,
 * always is.
 *
 * \headerfile PimoroniPresto.h Devices/Devices.h
 */
@interface PimoroniPresto : NXDisplay <NXDisplayDevice, NXInputDevice> {
@private
  void *_presto; ///< picofuse's dev_presto_t
  id _target;    ///< Retained, or nil
  SEL _selector; ///< Has an NXInputEvent as its argument
  void *_hid;    ///< The application's HID while it's attached, or NULL
  void *_device; ///< picofuse's touch HID device while it's attached, with a target
}

/**
 * @brief Returns the Presto, 240x240 and upright, at the system clock as it is, or nil
 * if it isn't a Presto, or it's in use.
 */
+ (PimoroniPresto *)presto;

/**
 * @brief Returns the Presto at a size, 240 or 480, a rotation, 0 or 180, and a system
 * clock, or nil if they aren't allowed, it isn't a Presto, or it's in use.
 */
+ (PimoroniPresto *)prestoWithSize:(uint16_t)size
                          rotation:(uint16_t)rotation
                             clock:(PimoroniPrestoClock)clock;

/**
 * @brief Initializes the Presto, as +prestoWithSize:rotation:clock:.
 */
- (id)initWithSize:(uint16_t)size rotation:(uint16_t)rotation clock:(PimoroniPrestoClock)clock;

/**
 * @brief Returns its backlight, which can be dimmed, or turned off. The light retains
 * the Presto, so it's there while the light is.
 */
- (NXLight *)backlight;

/**
 * @brief Returns its buzzer, a piezo. The buzzer retains the Presto, so it's there
 * while the buzzer is.
 */
- (NXBuzzer *)buzzer;

/**
 * @brief Sets what's sent each touch, or nil for none, and returns NO, changing
 * nothing, if the selector isn't a method of the target which takes one object. The
 * touchscreen's set up once it's attached with a target, and if it doesn't answer, it's
 * still drawn, and this returns NO if it's attached.
 * @param target What the message is sent to, which is retained, or nil.
 * @param selector A method of the target which has an NXInputEvent as its one argument.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

@end
