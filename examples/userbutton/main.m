// Prints whether the board's user button is pressed whenever it changes, until it's
// interrupted
#include "Button.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureMulticore | NXApplicationFeatureSignals |
                               NXApplicationFeatureStdioUSB,
                           [Button class]);
}
