#include "Sensors.h"

// The keys looked for, in the JSON file: temperature, pressure and humidity, light,
// and motion
static const char *const keys[SENSORS_COUNT] = {"indoor", "light", "motion"};

@implementation Sensors

- (void)dealloc {
  for (int i = 0; i < SENSORS_COUNT; i++) {
    [(id)_sensors[i] release];
  }
  [super dealloc];
}

- (void)applicationDidStart:(NXApplication *)application {
  // Every sensor's readings come here, and NXDeviceManager's logged what to check for
  // one which isn't there
  NXDeviceManager *devices = [application deviceManager];
  BOOL found = NO;
  for (int i = 0; i < SENSORS_COUNT; i++) {
    _sensors[i] = [(id)[devices sensorNamed:[NXString stringWithCString:keys[i]]] retain];
    if (_sensors[i] != nil) {
      NXLog(@"Reading %s, %@, until it's interrupted", keys[i], _sensors[i]);
      found = YES;
    }
  }
  if (!found) {
    [application terminateWithStatus:1];
    return;
  }
  [devices setTarget:self selector:@selector(input:)];
}

// Each reading of each quantity, such as temp, which a sensor's read for
- (void)input:(NXInputEvent *)event {
  if ([event eventKind] != NXInputEventKindSensor) {
    return;
  }
  NXSensorEvent *reading = (NXSensorEvent *)event;
  const char *key = "other";
  for (int i = 0; i < SENSORS_COUNT; i++) {
    if ([reading source] == _sensors[i]) {
      key = keys[i];
    }
  }
  NXLog(@"%s %@ = %.2f %@", key, [reading name], (double)[reading floatValue], [reading unit]);
}

@end
