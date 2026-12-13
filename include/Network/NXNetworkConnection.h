/**
 * @file NXNetworkConnection.h
 * @brief Defines NXNetworkConnection, a TCP connection to a host.
 */
#pragma once
#include <Application/NXEventSource.h>
#include <Foundation/Foundation.h>

/**
 * @brief A TCP connection, as a stream, and an event source of the application, which
 * sends a target what happens to it.
 * @ingroup Network
 *
 * One to a host is made once it's attached, and nothing waits: its host's looked up
 * with the NXNetworkResolver, which is attached too if it isn't, unless it's an
 * address, and then it connects. Its target's sent an NXNetworkEventConnected, or an
 * NXNetworkEventNotConnected; then an NXNetworkEventReadable each time there's
 * something to read, and an NXNetworkEventClosed once its peer's closed it and
 * everything's been read: if a target leaves something unread, Closed is sent once it
 * reads the rest, after its message if it's read from one, or else before the read
 * returns. An NXNetworkListener makes them too, connected already.
 *
 * \code
 * NXNetworkConnection *connection = [NXNetworkConnection connectionToHost:@"example.com"
 *                                                                    port:80];
 * [connection setTarget:self selector:@selector(changed:)];
 * [[NXApplication sharedApplication] attachEventSource:connection];
 *
 * - (void)changed:(NXNetworkEvent *)event {
 *   NXNetworkConnection *connection = [event connection];
 *   switch ([event type]) {
 *   case NXNetworkEventConnected:
 *     [connection writeString:@"GET / HTTP/1.0\r\n\r\n"];
 *     break;
 *   case NXNetworkEventReadable:
 *     NXLog(@"%@", [connection readStringWithLength:256]);
 *     break;
 *   default:
 *     [[NXApplication sharedApplication] detachEventSource:connection];
 *     [connection close];
 *   }
 * }
 * \endcode
 *
 * Its messages are sent on any of the run loop's workers, one at a time, in order,
 * while it's attached: once -[NXApplication detachEventSource:] returns, none is being
 * sent, unless it was called from one. Detaching it stops a connection being made,
 * which starts again if it's attached again, and leaves one made open, to read and
 * write without events, until it's closed. Closing it stops one being made too.
 * Reading and writing don't wait, unless the peer's slow to take what's written.
 *
 * -[NXApplication attachEventSource:] returns NO if it can't start: if it's closed, or
 * the resolver can't take another lookup, or, on a Pico, the radio's off, as it is
 * until +[NXNetworkInterface defaultInterface] turns it on. Attached before the
 * application runs, it's detached then instead.
 *
 * A connection's for one thread at a time. Don't attach an NXStreamSource for it.
 *
 * \headerfile NXNetworkConnection.h Network/Network.h
 */
@interface NXNetworkConnection : NXStream <NXEventSource> {
@private
  NXString *_host;       ///< The host, or the peer's address
  uint16_t _port;        ///< Its port
  NXDuration _timeout;   ///< How long connecting may take, or 0 for picofuse's
  id _target;            ///< Retained, or nil
  SEL _selector;         ///< Has an NXNetworkEvent as its argument
  void *_hid;            ///< picofuse's hid_t while it's attached, or NULL
  void *_device;         ///< picofuse's stream HID device, or NULL
  uintptr_t _attachment; ///< Which the stream device's events carry
  uint32_t _lookup;      ///< Its host's lookup, or 0
  uint32_t _connect;     ///< picofuse's connection being made, or 0
  BOOL _started;         ///< Whether it's started connecting, or was accepted
  unsigned _attempt;     ///< Numbers each lookup, so a stopped one's result is ignored
  int _peer;             ///< Whether its peer's closed it, and Closed's been sent
  BOOL _ended;           ///< Whether it's closed, or its peer has
  unsigned _pending;     ///< The events to send
  BOOL _sending;         ///< Whether a thread's sending them
  id _dispatch;          ///< The messages it's sending
}

/**
 * @brief Returns a connection to a host's port, to be made once it's attached,
 * or nil if the host's nil or the port's 0.
 * @param host A host name, or an address written as one.
 * @param port The port.
 */
+ (NXNetworkConnection *)connectionToHost:(NXString *)host port:(uint16_t)port;

/**
 * @brief Returns its host, or the address of the peer a listener accepted.
 */
- (NXString *)host;

/**
 * @brief Returns the host's port, or the peer's.
 */
- (uint16_t)port;

/**
 * @brief Sets what's sent its events, or nil for none, and returns NO, changing
 * nothing, if the selector isn't a method of the target which takes one object.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

/**
 * @brief Returns how long connecting may take, once its host's been looked up, or 0
 * for picofuse's default, 30 seconds.
 */
- (NXDuration)timeout;

/**
 * @brief Sets how long connecting may take, once its host's been looked up, after
 * which it's NXNetworkEventNotConnected, or 0 for picofuse's default, 30 seconds;
 * or returns NO, changing nothing, if it's negative. It's used from the next time
 * it starts connecting: set it before it's attached. Looking a host up has the
 * resolver's own limit, 3 seconds. It's rounded up to a millisecond.
 */
- (BOOL)setTimeout:(NXDuration)timeout;

/**
 * @brief Returns YES if it's attached.
 */
- (BOOL)isAttached;

/**
 * @brief Returns YES if it's connected, and not closed.
 */
- (BOOL)isConnected;

@end
