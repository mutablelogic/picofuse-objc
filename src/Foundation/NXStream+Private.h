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
 * Hands its stream over, to be closed by whoever takes it, with what's behind it, such
 * as a string or bytes, which goes once that's closed: it's closed from here. Returns
 * NULL if it's closed, or it doesn't own its stream, such as the standard input, or a
 * byte's been peeked at, which would be lost, or it's out of memory.
 */
- (sys_iostream_t *)takeStream;

/*
 * Gives a stream made with -init, which has none, its stream, which it owns: one which
 * comes later, such as a network connection's. Returns NO, changing nothing, if it has
 * one, or the stream's NULL.
 */
- (BOOL)openStream:(sys_iostream_t *)stream;

@end
