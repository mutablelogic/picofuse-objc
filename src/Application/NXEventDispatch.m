#include "NXEventDispatch+Private.h"

// The dispatches whose messages this thread is sending, innermost last: a message can
// send another, as when a lookup's result goes to a connection, which sends its target
// one
#define NESTED 8
static __thread NXEventDispatch *sending[NESTED];
static __thread unsigned depth = 0;

@implementation NXEventDispatch

- (id)init {
  self = [super init];
  if (self != nil) {
    _condition = [[NXCondition alloc] init];
    if (_condition == nil) {
      [self release];
      return nil;
    }
  }
  return self;
}

- (void)dealloc {
  [_condition release];
  [super dealloc];
}

- (id)enter {
  [_condition lock];
  _sending++;
  [_condition unlock];
  if (depth >= NESTED) {
    sys_panicf("-[NXEventDispatch enter]: more than %d messages nested", NESTED);
  }
  id previous = depth > 0 ? sending[depth - 1] : nil;
  sending[depth++] = self;
  return previous;
}

- (void)leave:(id)previous {
  (void)previous;
  if (depth > 0) {
    sending[--depth] = nil;
  }
  [_condition lock];
  _sending--;
  [_condition broadcast];
  [_condition unlock];
}

// Not if this thread's sending one of its messages, at any depth, as it would wait for
// itself
- (void)wait {
  for (unsigned i = 0; i < depth; i++) {
    if (sending[i] == self) {
      return;
    }
  }
  [_condition lock];
  while (_sending > 0) {
    [_condition wait];
  }
  [_condition unlock];
}

@end
