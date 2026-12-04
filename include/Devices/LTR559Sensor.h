/**
 * @file LTR559Sensor.h
 * @brief Defines the LTR559Sensor class, a Lite-On LTR-559 sensor of light and
 * proximity.
 */
#pragma once
#include "NXDeviceManager.h"

/**
 * @brief A Lite-On LTR-559 on an I2C bus, as an event source of the application,
 * which is read every interval, and sends a target an NXSensorEvent for each quantity
 * it measures: \@"light" (\@"lux") and \@"proximity" (\@""), from 0, nothing near,
 * to 2047.
 * @ingroup Devices
 *
 * NXDeviceManager makes one from its description, by the name of its key, such as
 * "light": { "@class": "LTR559Sensor" }, with "bus", on Linux, its I2C adapter, which
 * is /dev/i2c-1, on a Raspberry Pi's header, without it, or else on a Pico the board's
 * own bus, and "interval", how often it's read, in milliseconds, which is 5000
 * without it. Its I2C address is always 35 (0x23), so there's one on a bus. One which
 * isn't found isn't made, which the manager logs.
 *
 * It measures continuously, and each reading's a new measurement, which is waited
 * for without a poll waiting.
 *
 * \headerfile LTR559Sensor.h Devices/Devices.h
 */
@interface LTR559Sensor : NXObject <NXEventSource, NXSensorDevice> {
@private
  void *_bus;            ///< The I2C device
  NXString *_path;       ///< Its adapter on Linux, or nil for the default
  void *_ltr559;         ///< picofuse's driver
  uint32_t _interval;    ///< In milliseconds, or 0 for 5000
  id _target;            ///< Retained
  SEL _selector;         ///< Has an NXInputEvent as its argument
  void *_device;         ///< Its HID device while it's attached, or NULL
}

/**
 * @brief Sets what its readings are sent to, or nil for nowhere.
 * @param target What the message is sent to, which is retained, or nil.
 * @param selector A method of the target which has an NXInputEvent as its one
 * argument, such as -input:.
 * @return YES, or NO if the selector isn't a method of the target which takes one
 * object.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

/**
 * @brief Returns its I2C address, which is always 0x23.
 */
- (uint8_t)address;

@end
