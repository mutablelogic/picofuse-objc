// Logs sensors' readings, as the JSON file DEVICES names describes them
#pragma once
#include <Devices/Devices.h>

// The keys of the sensors it looks for
#define SENSORS_COUNT 3

@interface Sensors : NXObject <NXApplicationDelegate> {
@private
  id<NXSensorDevice> _sensors[SENSORS_COUNT]; // each key's sensor, if it's there
}
@end
