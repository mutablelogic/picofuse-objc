#include "HelloWorld.h"
#include <Application/Application.h>

// Define the features to enable for the application
NXApplicationFeature features =
    NXApplicationFeatureStdioUSB | // Output over USB
    NXApplicationFeatureSignal; // Enable signal handling, which quits on CTRL+C
                                // on Mac and Linux

// Define the application class to use for bootstrapping
Class appClass = [HelloWorld class];

// Bootstrap the application
int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv, features, appClass);
}
