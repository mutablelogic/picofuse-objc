#include "HelloWorld.h"
#include <Application/Application.h>

// Define the features to enable for the application
NXApplicationFeatures features =
    NXApplicationFeatureMulticore | // A worker on every core
    NXApplicationFeatureStdioUSB |  // Output over USB
    NXApplicationFeatureSignals;    // Enable signal handling, which quits on CTRL+C
                                    // on Mac and Linux

// Bootstrap the application, with the application class to use
int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv, features, [HelloWorld class]);
}
