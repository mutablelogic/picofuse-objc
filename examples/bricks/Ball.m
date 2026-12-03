#include "Ball.h"
#include <math.h>

// How far off each turn can be, as a part of its speed, and the shallowest and
// steepest it can go, so it never goes nearly flat, or nearly straight up and down
#define VARY 0.1f
#define SHALLOWEST 0.35f
#define STEEPEST 0.94f

@interface Ball ()
- (void)vary;
@end

@implementation Ball

- (id)initWithSize:(uint16_t)size speed:(float)speed within:(NXSize)bounds {
  self = [super init];
  if (self != nil) {
    _size = size;
    _speed = speed;
    _x = (float)(NXRandUnsignedInt32() % (uint32_t)(bounds.width - size));
    _y = (float)(bounds.height - size); // from the bottom, so it starts below the bricks
    // At 45 degrees, left or right, and up
    float component = speed * 0.7071f;
    _vx = (NXRandUnsignedInt32() & 1u) ? component : -component;
    _vy = -component;
  }
  return self;
}

- (NXRect)frame {
  return NXMakeRect((int16_t)_x, (int16_t)_y, _size, _size);
}

- (float)pixelsPerMillisecond {
  float across = _vx < 0 ? -_vx : _vx, down = _vy < 0 ? -_vy : _vy;
  return across > down ? across : down;
}

- (void)moveAcross:(float)ms {
  _x += _vx * ms;
}

- (void)moveDown:(float)ms {
  _y += _vy * ms;
}

- (void)turnAcross {
  _vx = -_vx;
  [self vary];
}

- (void)turnDown {
  _vy = -_vy;
  [self vary];
}

// Changes the way it's going a little, at random, at the same speed, keeping it going
// left or right, and up or down, as it was
- (void)vary {
  float random = (float)(NXRandUnsignedInt32() % 2001u) / 1000.0f - 1.0f; // -1 to 1
  float across = fabsf(_vx) + _speed * VARY * random;
  float shallowest = _speed * SHALLOWEST, steepest = _speed * STEEPEST;
  across = across < shallowest ? shallowest : across > steepest ? steepest : across;
  float down = sqrtf(_speed * _speed - across * across);
  _vx = _vx < 0 ? -across : across;
  _vy = _vy < 0 ? -down : down;
}

// A position turned back from either end, from 0 to limit, as a reflection, so it's
// as far inside as it went outside
static BOOL keep(float *position, float *velocity, float limit) {
  if (*position < 0) {
    *position = -*position;
  } else if (*position > limit) {
    *position = 2 * limit - *position;
  } else {
    return NO;
  }
  *velocity = -*velocity;
  return YES;
}

- (BOOL)keepAcrossWithin:(NXSize)bounds {
  if (!keep(&_x, &_vx, (float)(bounds.width - _size))) {
    return NO;
  }
  [self vary];
  return YES;
}

- (BOOL)keepDownWithin:(NXSize)bounds {
  if (!keep(&_y, &_vy, (float)(bounds.height - _size))) {
    return NO;
  }
  [self vary];
  return YES;
}

- (void)centerAt:(NXPoint)point within:(NXSize)bounds {
  float x = (float)point.x - _size / 2.0f;
  float y = (float)point.y - _size / 2.0f;
  float right = (float)(bounds.width - _size), bottom = (float)(bounds.height - _size);
  _x = x < 0 ? 0 : x > right ? right : x;
  _y = y < 0 ? 0 : y > bottom ? bottom : y;
}

@end
