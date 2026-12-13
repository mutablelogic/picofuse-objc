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

/*
 * Hands its stream over, to be closed by whoever takes it: it's closed from here, but
 * what's behind the stream, such as a string or bytes, is kept while this is, so
 * this has to be kept for as long as the stream's used. Returns NULL if it's closed,
 * or it doesn't own its stream, such as the standard input, or a byte's been peeked
 * at, which would be lost.
 */
- (sys_iostream_t *)takeStream;

@end
