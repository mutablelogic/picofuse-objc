// Logs sensors' readings every two seconds, until it's interrupted. The sensors are
// described in a JSON file here, which DEVICES names in CMake, or make: on the board's
// I2C bus of a Raspberry Pi (host.json, the default), or a Pimoroni Pico LiPo, with a
// BME680 (picolipo.json) or Pimoroni's Multi-Sensor Stick (picolipo-stick.json), as
// "indoor", "light" and "motion", of which at least one's there:
//
//   "indoor": { "@class": "BME680Sensor", "interval": 2000 }
//   "light": { "@class": "LTR559Sensor", "interval": 2000 }
//   "motion": { "@class": "LSM6DS3Sensor", "interval": 2000 }
#include "Sensors.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureMulticore | NXApplicationFeatureSignals |
                               NXApplicationFeatureStdioUSB | NXApplicationFeatureDevices,
                           [Sensors class]);
}
