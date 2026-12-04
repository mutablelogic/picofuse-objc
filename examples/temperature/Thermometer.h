// Prints the temperature sensor's reading whenever it changes, read every --interval
#pragma once
#include <Application/Application.h>

@interface Thermometer : NXObject <NXApplicationDelegate> {
@private
  NXAnalogInput *_sensor;
}
@end
