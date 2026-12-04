// The game: the ball bounces around the display, breaking the bricks it hits, until
// they're all gone, and then the wall is built again. Dragging moves the ball, which
// stays where it's let go for a while.
#pragma once
#include "Ball.h"
#include "Wall.h"
#include <Devices/Devices.h>

@interface Game : NXObject <NXApplicationDelegate, NXDisplayDelegate> {
@private
  NXDisplay *_display;
  NXLight *_light;  // the display's own, if it has one
  NXBuzzer *_buzzer; // the display's own, if it has one
  Ball *_ball;
  Wall *_wall;
  NXArray *_colors; // each row's
  NXColor *_background, *_foreground;
  uint64_t _moved;  // when the ball was last moved
  uint64_t _rest;   // when the ball can move again, once it's let go
  uint64_t _build;  // when to build the wall again, once it's gone, or 0
  size_t _note;     // the next note of the tune, as the wall's built again
  uint64_t _noteAt; // when it's played
  BOOL _held;       // the ball's being dragged
  BOOL _hovering;   // a mouse's pointer is shown, at _cursor
  NXRect _cursor;
}
@end
