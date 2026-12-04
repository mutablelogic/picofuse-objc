#pragma once
#include <Foundation/Foundation.h>

@interface NXStream (Private)

/*
 * Returns the stream, or NULL if it's closed
 */
- (sys_iostream_t *)stream;

/*
 * Returns YES if a byte's been peeked at and not read, which a stream which can't go
 * back keeps here, rather than in its stream
 */
- (BOOL)hasPeeked;

@end
