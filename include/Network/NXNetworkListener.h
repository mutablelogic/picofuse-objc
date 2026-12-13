/**
 * @file NXNetworkListener.h
 * @brief Defines NXNetworkListener, which accepts TCP connections on a port.
 */
#pragma once
#include <Application/NXEventSource.h>
#include <Foundation/Foundation.h>

/**
 * @brief Accepts TCP connections on a port, as an event source of the
 * application, which sends a target an NXNetworkEventAccepted for each.
 * @ingroup Network
 *
 * It listens while it's attached, on every interface. Each connection is the
 * event's -connection, connected already: attach it, with a target, for its
 * events, or read and write it as it is; it's closed once it's released, unless
 * it's attached. Up to four wait to be accepted, and any more are closed. On a
 * Pico, the radio has to be on, as +[NXNetworkInterface defaultInterface] turns
 * it on, or it can't be attached.
 *
 * \code
 * NXNetworkListener *listener = [NXNetworkListener listenerOnPort:8080];
 * [listener setTarget:self selector:@selector(accepted:)];
 * [[NXApplication sharedApplication] attachEventSource:listener];
 *
 * - (void)accepted:(NXNetworkEvent *)event {
 *   NXNetworkConnection *connection = [event connection];
 *   [connection setTarget:self selector:@selector(changed:)];
 *   [[NXApplication sharedApplication] attachEventSource:connection];
 * }
 * \endcode
 *
 * The message is sent on any of the run loop's workers, while it's attached:
 * once
 * -[NXApplication detachEventSource:] returns, none is being sent, unless it
 * was called from one.
 *
 * \headerfile NXNetworkListener.h Network/Network.h
 */
@interface NXNetworkListener : NXObject <NXEventSource> {
@private
  uint16_t _port;        ///< The port
  id _target;            ///< Retained, or nil
  SEL _selector;         ///< Has an NXNetworkEvent as its argument
  void *_hid;            ///< picofuse's hid_t while it's attached, or NULL
  void *_listener;       ///< picofuse's net_listener_t while it's attached, or NULL
  uintptr_t _attachment; ///< Which its connections' events carry
  id _dispatch;          ///< The messages it's sending
}

/**
 * @brief Returns a listener for a port, which listens once it's attached, or
 * nil if the port's 0.
 */
+ (NXNetworkListener *)listenerOnPort:(uint16_t)port;

/**
 * @brief Returns its port.
 */
- (uint16_t)port;

/**
 * @brief Sets what's sent each connection, or nil for none, and returns NO,
 * changing nothing, if the selector isn't a method of the target which takes
 * one object. Without a target, connections are closed.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

/**
 * @brief Returns YES if it's attached, and so listening.
 */
- (BOOL)isAttached;

@end
