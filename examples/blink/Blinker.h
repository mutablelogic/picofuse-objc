// Blinks the board's LED, on and off every --interval, until it's interrupted
#pragma once
#include <Application/Application.h>

@interface Blinker : NXObject <NXApplicationDelegate> {
@private
  NXLight *_light;
}
@end
