#include "Ball.h"

@implementation Ball

- (id)initWithSize:(uint16_t)size speed:(float)speed within:(NXSize)bounds {
  self = [super init];
  if (self != nil) {
    _size = size;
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
}

- (void)turnDown {
  _vy = -_vy;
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
  return keep(&_x, &_vx, (float)(bounds.width - _size));
}

- (BOOL)keepDownWithin:(NXSize)bounds {
  return keep(&_y, &_vy, (float)(bounds.height - _size));
}

- (void)centerAt:(NXPoint)point within:(NXSize)bounds {
  float x = (float)point.x - _size / 2.0f;
  float y = (float)point.y - _size / 2.0f;
  float right = (float)(bounds.width - _size), bottom = (float)(bounds.height - _size);
  _x = x < 0 ? 0 : x > right ? right : x;
  _y = y < 0 ? 0 : y > bottom ? bottom : y;
}

@end
