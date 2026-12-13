#pragma once
#include <Foundation/Foundation.h>

/*
 * The messages an event source is sending its target, which it sends outside its
 * own lock, so a target can attach or detach sources without a deadlock: the
 * application holds its lock while it takes a source's. A source counts each
 * message, and -[NXApplication detachEventSource:] waits, outside its lock, for
 * those being sent, unless it's called from one of them.
 */
@interface NXEventDispatch : NXObject {
@private
  NXCondition *_condition; ///< Guards the count, which it's signalled when it falls
  unsigned _sending;       ///< Messages being sent
}

// A message starts being sent, on this thread: under the source's lock, once it's
// checked it's attached, so none starts once it's detached. Returns what this thread
// was sending before, which -leave: is given.
- (id)enter;

// It's been sent
- (void)leave:(id)previous;

// Until none is being sent, unless this thread is sending one, even with another
// source's message sent from it, as it would wait for itself
- (void)wait;

@end
