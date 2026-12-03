#include "Wall.h"

BOOL RectsIntersect(NXRect a, NXRect b) {
  return a.origin.x < b.origin.x + b.size.width && b.origin.x < a.origin.x + a.size.width &&
         a.origin.y < b.origin.y + b.size.height && b.origin.y < a.origin.y + a.size.height;
}

@implementation Wall

- (id)initWithFrame:(NXRect)frame brickWidth:(uint16_t)width gap:(uint16_t)gap {
  self = [super init];
  if (self != nil) {
    _frame = frame;
    _gap = gap;
    uint16_t columns = width == 0 ? 1 : frame.size.width / width;
    _columns = columns < 1 ? 1 : columns > WALL_COLUMNS_MAX ? WALL_COLUMNS_MAX : (uint8_t)columns;
    [self build];
  }
  return self;
}

- (void)build {
  for (uint8_t row = 0; row < WALL_ROWS; row++) {
    for (uint8_t column = 0; column < _columns; column++) {
      _standing[row][column] = YES;
    }
  }
  _count = WALL_ROWS * _columns;
}

- (size_t)count {
  return _count;
}

// Where a brick is: the wall's width and height shared out between them, less a gap
// on the right and at the bottom of each
- (NXRect)frameOfRow:(uint8_t)row column:(uint8_t)column {
  int16_t left = _frame.origin.x + (int16_t)(_frame.size.width * column / _columns);
  int16_t right = _frame.origin.x + (int16_t)(_frame.size.width * (column + 1) / _columns);
  int16_t top = _frame.origin.y + (int16_t)(_frame.size.height * row / WALL_ROWS);
  int16_t bottom = _frame.origin.y + (int16_t)(_frame.size.height * (row + 1) / WALL_ROWS);
  return NXMakeRect(left, top, (uint16_t)(right - left - _gap), (uint16_t)(bottom - top - _gap));
}

- (BOOL)breakBrickIn:(NXRect)rect frame:(NXRect *)frame row:(uint8_t *)row {
  if (!RectsIntersect(rect, _frame)) {
    return NO;
  }
  for (uint8_t r = 0; r < WALL_ROWS; r++) {
    for (uint8_t column = 0; column < _columns; column++) {
      NXRect brick = [self frameOfRow:r column:column];
      if (_standing[r][column] && RectsIntersect(rect, brick)) {
        _standing[r][column] = NO;
        _count--;
        *frame = brick;
        *row = r;
        return YES;
      }
    }
  }
  return NO;
}

- (void)drawRect:(NXRect)rect inContext:(NXGraphicsContext *)context colors:(NXArray *)colors {
  if (!RectsIntersect(rect, _frame)) {
    return;
  }
  for (uint8_t row = 0; row < WALL_ROWS; row++) {
    NXColor *color = [colors objectAtIndex:row % [colors count]];
    for (uint8_t column = 0; column < _columns; column++) {
      NXRect brick = [self frameOfRow:row column:column];
      if (_standing[row][column] && RectsIntersect(rect, brick)) {
        [context fillRect:brick withColor:color];
      }
    }
  }
}

@end
