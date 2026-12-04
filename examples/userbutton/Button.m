#include "Button.h"

@implementation Button

- (void)applicationDidStart:(NXApplication *)application {
  NXDigitalInput *button = [NXDigitalInput userButtonWithTarget:self
                                                       selector:@selector(changed:)];
  if (button == nil || ![application attachEventSource:button]) {
    NXLog(@"There's no user button");
    [application terminateWithStatus:1];
    return;
  }
  NXLog(@"Press the user button");
}

// The button connects its pin to ground, so it's low while it's pressed
- (void)changed:(NXDigitalInput *)button {
  NXLog(@"%@", [button boolValue] ? @"released" : @"pressed");
}

@end
