// The ball: a square which moves in a straight line, at a steady speed, and turns
// back from the edges of the display, and from the bricks it hits, a little off the
// way it would go, so it doesn't go round the same path for ever.
#pragma once
#include <Devices/Devices.h>

@interface Ball : NXObject {
@private
  uint16_t _size;
  float _x, _y;   // its top left, to a fraction of a pixel
  float _vx, _vy; // how far it goes in a millisecond, across and down
  float _speed;   // how far it goes in a millisecond, whichever way
}

// A ball of a size, somewhere in the bounds, going some way at a speed, in pixels a
// millisecond, so it doesn't start on the same path each time
- (id)initWithSize:(uint16_t)size speed:(float)speed within:(NXSize)bounds;

// Where it is
- (NXRect)frame;

// The most it moves in a millisecond, across or down
- (float)pixelsPerMillisecond;

// Moves it across, or down, for a time, by how far it goes in that time
- (void)moveAcross:(float)ms;
- (void)moveDown:(float)ms;

// Turns it back the way it came, across, or down, a little off
- (void)turnAcross;
- (void)turnDown;

// Turns it back, a little off, from an edge it's gone past, across, or down, so it's
// within the bounds again. Returns YES if it was turned.
- (BOOL)keepAcrossWithin:(NXSize)bounds;
- (BOOL)keepDownWithin:(NXSize)bounds;

// Puts it with its middle at a point, such as under a finger, but within the bounds
- (void)centerAt:(NXPoint)point within:(NXSize)bounds;

@end
