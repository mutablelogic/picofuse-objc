// Blinks the board's LED, on and off every --interval, until it's interrupted, which on a
// board, with no command line, is every 250ms until it's turned off
#include "Blinker.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureMulticore | NXApplicationFeatureSignals |
                               NXApplicationFeatureStdioUSB,
                           [Blinker class]);
}
