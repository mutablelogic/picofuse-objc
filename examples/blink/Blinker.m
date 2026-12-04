#include "Blinker.h"

@implementation Blinker

// --interval, -i: how long the LED is on, and off, for
+ (NXArray *)commandLineFlags {
  return [NXArray arrayWithObjects:[NXArgument argumentWithName:@"interval"
                                                          short:@"i"
                                                       duration:250 * NXMillisecond],
                                   nil];
}

- (void)dealloc {
  [_light release];
  [super dealloc];
}

- (void)applicationDidStart:(NXApplication *)application {
  NXDuration interval = [[[application flags] objectForKey:@"interval"] int64Value];
  if (interval <= 0) {
    NXLog(@"The interval has to be more than zero");
    [application terminateWithStatus:2];
    return;
  }

  // The run loop blinks it, until it's set or cleared
  _light = [[NXLight default] retain];
  if (_light == nil || ![_light blinkWithInterval:interval repeats:YES]) {
    NXLog(@"There's no LED, or it can't be controlled: on Linux it needs root, or a "
          @"udev rule, which picofuse's README describes");
    [application terminateWithStatus:1];
    return;
  }
  NXLog(@"Blinking every %t", interval);
}

// Left off, rather than however it was when it was interrupted
- (void)applicationWillTerminate:(NXApplication *)application signal:(int)signal {
  (void)application;
  (void)signal;
  [_light clear];
}

@end
