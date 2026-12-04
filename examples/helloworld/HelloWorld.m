#include "HelloWorld.h"

@implementation HelloWorld

// Prints "Hello world" when the application starts, then quits
- (void)applicationDidStart:(NXApplication *)application {
  // Log "Hello world" to stdout
  NXLog(@"Hello world");

  // Signal successful termination to the application. Without this
  // line, the application would continue running indefinitely, but
  // with nothing to do.
  [application terminateWithStatus:0];
}

@end
