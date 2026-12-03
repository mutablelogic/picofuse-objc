// The wall: rows of bricks across the top of the display, each of which breaks when
// the ball hits it, until there are none left and it's built again.
#pragma once
#include <Devices/Devices.h>

#define WALL_ROWS 5
#define WALL_COLUMNS_MAX 16

@interface Wall : NXObject {
@private
  NXRect _frame;
  uint8_t _columns;
  uint16_t _gap;                                // between bricks, in pixels
  BOOL _standing[WALL_ROWS][WALL_COLUMNS_MAX];  // YES until a brick's broken
  size_t _count;                                // how many are standing
}

// A wall filling a rectangle, with bricks about as wide as a width, and gaps between
// them, which is built
- (id)initWithFrame:(NXRect)frame brickWidth:(uint16_t)width gap:(uint16_t)gap;

// Puts every brick back
- (void)build;

// How many bricks are standing
- (size_t)count;

// Breaks the first brick standing where a rectangle is, such as the ball, and returns
// YES with where it was, and its row, or NO if there's none there
- (BOOL)breakBrickIn:(NXRect)rect frame:(NXRect *)frame row:(uint8_t *)row;

// Draws the bricks standing in a rectangle, each row in its color
- (void)drawRect:(NXRect)rect inContext:(NXGraphicsContext *)context colors:(NXArray *)colors;

@end

// YES if two rectangles overlap
BOOL RectsIntersect(NXRect a, NXRect b);
