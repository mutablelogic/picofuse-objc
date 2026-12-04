/**
 * @file BME680Sensor.h
 * @brief Defines the BME680Sensor class, a Bosch BME680 sensor of temperature,
 * pressure, humidity and gas.
 */
#pragma once
#include "NXDeviceManager.h"

/**
 * @brief A Bosch BME680 on an I2C bus, as an event source of the application,
 * which is read every interval, and sends a target an NXSensorEvent for each quantity
 * it measures: \@"temp" (\@"C"), \@"pressure" (\@"Pa"), \@"humidity" (\@"%") and,
 * when its gas heater's reading is valid, \@"gas" (\@"ohm").
 * @ingroup Devices
 *
 * NXDeviceManager makes one from its description, by the name of its key, such as
 * "indoor": { "@class": "BME680Sensor" }, with "bus", on Linux, its I2C adapter, which
 * is /dev/i2c-1, on a Raspberry Pi's header, without it, or else on a Pico the board's
 * own bus, "address", its I2C address, which is 118
 * (0x76) or 119 (0x77), or else whichever it's found at, and "interval", how often it's
 * read, in milliseconds, which is 5000 without it. Each sensor is a key of its own,
 * with an address of its own. One which isn't found isn't made, which the manager logs.
 *
 * A reading's started on one of HID's polls and fetched on a later one, so nothing
 * waits for the sensor.
 *
 * \headerfile BME680Sensor.h Devices/Devices.h
 */
@interface BME680Sensor : NXObject <NXEventSource, NXSensorDevice> {
@private
  void *_bus;            ///< The I2C device
  NXString *_path;       ///< Its adapter on Linux, or nil for the default
  void *_bme680;         ///< picofuse's driver
  uint8_t _address;      ///< Where it was found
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
 * @brief Returns its I2C address.
 */
- (uint8_t)address;

@end
