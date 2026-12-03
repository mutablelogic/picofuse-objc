#include "HelloWorld.h"
#include <Application/Application.h>

// Bootstrap the application, with stdio over USB on the pico
int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv, NXApplicationFeatureStdioUSB,
                           [HelloWorld class]);
}
