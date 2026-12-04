/**
 * @file QwSTPad.h
 * @brief Defines the QwSTPad class, Pimoroni's Qw/ST Pad, a game pad on I2C.
 */
#pragma once
#include "NXDeviceManager.h"

/**
 * @brief Pimoroni's Qw/ST Pad on an I2C bus, as an event source of the application,
 * which sends a target an NXKeyEvent for each of its ten buttons, from a device whose
 * -deviceKind is NXInputDeviceKindJoystick: KEYCODE_UP, KEYCODE_DOWN, KEYCODE_LEFT,
 * KEYCODE_RIGHT, KEYCODE_A, KEYCODE_B, KEYCODE_X, KEYCODE_Y, KEYCODE_KPPLUS and
 * KEYCODE_KPMINUS.
 * @ingroup Devices
 *
 * NXDeviceManager makes one from its description, by the name of its key, such as
 * "pad": { "@class": "QwSTPad" }, with "bus", on Linux, its I2C adapter, which is
 * /dev/i2c-1, on a Raspberry Pi's header, without it, or else on a Pico the board's
 * own bus, "address", its I2C address, which is 33 (0x21), 35 (0x23), 37 (0x25) or
 * 39 (0x27), or else the first it's found at, and "repeat", how often a held button
 * repeats, in milliseconds, which is 100 without it, or 0 for never. Two pads are
 * keys of their own, with addresses of their own. One which isn't found isn't made,
 * which the manager logs.
 *
 * Its buttons are read every 10ms, on HID's polls.
 *
 * \headerfile QwSTPad.h Devices/Devices.h
 */
@interface QwSTPad : NXObject <NXEventSource, NXInputDevice> {
@private
  void *_bus;        ///< The I2C device
  NXString *_path;   ///< Its adapter on Linux, or nil for the default
  void *_pad;        ///< picofuse's driver
  uint8_t _address;  ///< Where it was found
  uint16_t _repeat;  ///< In milliseconds, or 0 for none
  id _target;        ///< Retained
  SEL _selector;     ///< Has an NXInputEvent as its argument
  void *_device;     ///< Its HID device while it's attached, or NULL
}

/**
 * @brief Sets what its buttons are sent to, or nil for nowhere.
 * @param target What the message is sent to, which is retained, or nil.
 * @param selector A method of the target which has an NXInputEvent as its one
 * argument, such as -input:.
 * @return YES, or NO if the selector isn't a method of the target which takes one
 * object.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

/**
 * @brief Lights its four LEDs, a bit each, from bit 0, the LED marked 1.
 * @return YES, or NO if it couldn't be written to.
 */
- (BOOL)setLEDs:(uint8_t)leds;

/**
 * @brief Returns its I2C address.
 */
- (uint8_t)address;

@end
