// Logs a BME680's readings, as the JSON file DEVICES names describes it
#pragma once
#include <Devices/Devices.h>

@interface Sensors : NXObject <NXApplicationDelegate> {
@private
  id<NXSensorDevice> _indoor; // the sensor called "indoor", if it's there
}
@end
