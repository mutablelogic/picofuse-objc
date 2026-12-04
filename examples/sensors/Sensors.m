#include "Sensors.h"

@implementation Sensors

- (void)dealloc {
  [(id)_indoor release];
  [super dealloc];
}

- (void)applicationDidStart:(NXApplication *)application {
  // Every sensor's readings come here, and NXDeviceManager's logged what to check for
  // one which isn't there
  NXDeviceManager *devices = [application deviceManager];
  _indoor = [(id)[devices sensorNamed:@"indoor"] retain];
  if (_indoor == nil) {
    [application terminateWithStatus:1];
    return;
  }
  [devices setTarget:self selector:@selector(input:)];
  NXLog(@"Reading %@, until it's interrupted", _indoor);
}

// Each reading of each quantity, such as temp, which a sensor's read for
- (void)input:(NXInputEvent *)event {
  if ([event eventKind] != NXInputEventKindSensor) {
    return;
  }
  NXSensorEvent *reading = (NXSensorEvent *)event;
  NXLog(@"%s %@ = %.2f %@", [reading source] == _indoor ? "indoor" : "other", [reading name],
        (double)[reading floatValue], [reading unit]);
}

@end
