#include "HelloWorld.h"

@implementation HelloWorld

// Prints "Hello world" when the application starts, then quits
- (void)applicationDidStart:(NXApplication *)application {
  NXLog(@"Hello world");
  [application terminateWithStatus:0];
}

@end
