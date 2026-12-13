// Prints the temperature sensor's reading whenever it changes, which is read every
// --interval, its default on a Pico, with no command line, until it's interrupted
#include "Thermometer.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureMulticore | NXApplicationFeatureSignals |
                               NXApplicationFeatureStdioUSB,
                           [Thermometer class]);
}
