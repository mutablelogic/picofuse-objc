/**
 * @file LSM6DS3Sensor.h
 * @brief Defines the LSM6DS3Sensor class, an ST LSM6DS3TR-C accelerometer and gyroscope.
 */
#pragma once
#include "NXDeviceManager.h"

/**
 * @brief An ST LSM6DS3TR-C on an I2C bus, as an event source of the application, which
 * is read every interval, and sends a target an NXSensorEvent for each quantity it
 * measures: \@"accel_x", \@"accel_y" and \@"accel_z" (\@"g"), \@"gyro_x",
 * \@"gyro_y" and \@"gyro_z" (\@"dps"), and \@"temp" (\@"C"), its own.
 * @ingroup Devices
 *
 * NXDeviceManager makes one from its description, by the name of its key, such as
 * "motion": { "@class": "LSM6DS3Sensor" }, with "bus", on Linux, its I2C adapter, which
 * is /dev/i2c-1, on a Raspberry Pi's header, without it, or else on a Pico the board's
 * own bus, "address", its I2C address, which is 106 (0x6A), as on Pimoroni's
 * Multi-Sensor Stick, or 107 (0x6B), or else whichever it's found at,
 * and "interval", how often it's read, in milliseconds, which is 5000 without it.
 * Each sensor is a key of its own, with an address of its own. One which isn't found
 * isn't made, which the manager logs.
 *
 * It measures continuously, at 104 Hz, ±2 g and ±245 dps, and each reading's a new
 * measurement, which is waited for without a poll waiting.
 *
 * \headerfile LSM6DS3Sensor.h Devices/Devices.h
 */
@interface LSM6DS3Sensor : NXObject <NXEventSource, NXSensorDevice> {
@private
  void *_bus;            ///< The I2C device
  NXString *_path;       ///< Its adapter on Linux, or nil for the default
  void *_lsm6ds3; ///< picofuse's driver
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
