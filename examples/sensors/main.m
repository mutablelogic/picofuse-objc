// Logs a BME680's readings of temperature, pressure, humidity and gas, every two
// seconds, until it's interrupted. The sensor's described in a JSON file here, which
// DEVICES names in CMake, or make: on the board's I2C bus of a Raspberry Pi
// (host.json, the default), or a Pimoroni Pico LiPo (picolipo.json), as "indoor":
//
//   "indoor": { "@class": "BME680Sensor", "interval": 2000 }
//
// Another sensor is another key, with its own "address", such as 119 (0x77).
#include "Sensors.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureSignals | NXApplicationFeatureStdioUSB |
                               NXApplicationFeatureDevices,
                           [Sensors class]);
}
