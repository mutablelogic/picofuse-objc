/**
 * @file NXNetworkResolver.h
 * @brief Defines NXNetworkResolver, which looks up host names' addresses.
 */
#pragma once
#include <Application/NXEventSource.h>
#include <Foundation/Foundation.h>

/**
 * @brief Looks up host names' addresses with DNS, as an event source of the
 * application, which sends a target an NXNetworkEventResolved, or
 * NXNetworkEventUnresolved, for each lookup.
 * @ingroup Network
 *
 * There's one. While it's attached, lookups can be started on any thread, and none
 * waits: each result is an event. A name's answer is cached for as long as its DNS
 * TTL allows, and an address written as one, or `localhost`, needs no lookup. It
 * asks the system's DNS servers: DHCP's on a Pico, or `/etc/resolv.conf`'s. Up to
 * four lookups wait at once.
 *
 * \code
 * NXNetworkResolver *resolver = [NXNetworkResolver sharedResolver];
 * [resolver setTarget:self selector:@selector(resolved:)];
 * [[NXApplication sharedApplication] attachEventSource:resolver];
 * [resolver lookupHost:@"example.com"];
 *
 * - (void)resolved:(NXNetworkEvent *)event {
 *   if ([event type] == NXNetworkEventResolved) {
 *     NXLog(@"%@ is %@", [event host], [[event addresses] objectAtIndex:0]);
 *   }
 * }
 * \endcode
 *
 * The message is sent on any of the run loop's workers, while it's attached: once
 * -[NXApplication detachEventSource:] returns, none is being sent, unless it was
 * called from one.
 *
 * \headerfile NXNetworkResolver.h Network/Network.h
 */
@interface NXNetworkResolver : NXObject <NXEventSource> {
@private
  void *_dns;           ///< picofuse's net_dns_t
  id _target;           ///< Retained, or nil
  SEL _selector;        ///< Has an NXNetworkEvent as its argument
  void *_device;        ///< picofuse's HID device while it's attached, or NULL
  uint32_t _ids[4];     ///< The lookups waiting, or 0
  NXString *_hosts[4];  ///< Their names, retained
  id _targets[4];       ///< What each is sent to, retained, or nil for the target
  SEL _selectors[4];    ///< And its selector
  id _dispatch;         ///< The messages it's sending
}

/**
 * @brief Returns the resolver, or nil if DNS can't be started.
 */
+ (NXNetworkResolver *)sharedResolver;

/**
 * @brief Sets what's sent each lookup's result, or nil for none, and returns NO,
 * changing nothing, if the selector isn't a method of the target which takes one
 * object.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

/**
 * @brief Starts looking up a host name's IPv4 addresses, or returns NO if it isn't
 * attached, the name won't do, or four lookups are waiting already.
 */
- (BOOL)lookupHost:(NXString *)host;

/**
 * @brief Starts looking up a host name's IPv6 addresses, or its IPv4 ones, or
 * returns NO, as for -lookupHost:.
 */
- (BOOL)lookupHost:(NXString *)host IPv6:(BOOL)ipv6;

/**
 * @brief Returns YES if it's attached, and so can look names up.
 */
- (BOOL)isAttached;

@end
