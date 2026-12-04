#include "Thermometer.h"

@implementation Thermometer

// --interval, -i: how often the sensor's read
+ (NXArray *)commandLineFlags {
  return [NXArray arrayWithObjects:[NXArgument argumentWithName:@"interval"
                                                          short:@"i"
                                                       duration:NXSecond],
                                   nil];
}

- (void)dealloc {
  [_sensor release];
  [super dealloc];
}

- (void)applicationDidStart:(NXApplication *)application {
  NXDuration interval = [[[application flags] objectForKey:@"interval"] int64Value];
  if (interval <= 0) {
    NXLog(@"The interval has to be more than zero");
    [application terminateWithStatus:2];
    return;
  }

  // The sensor, which sends its readings while it's attached
  _sensor = [[NXAnalogInput temperatureWithInterval:interval
                                             target:self
                                           selector:@selector(changed:)] retain];
  if (![application attachEventSource:_sensor]) {
    NXLog(@"There's no temperature sensor");
    [application terminateWithStatus:1];
  }
}

// HID reads it every interval, and this is sent when the reading changes
- (void)changed:(NXAnalogInput *)sensor {
  NXLog(@"%.1fC", (double)[sensor floatValue]);
}

@end
