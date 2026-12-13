/**
 * @file NXNetworkEvent.h
 * @brief Defines NXNetworkEvent, what a network interface sends its target.
 */
#pragma once
#include <Network/NXWirelessNetwork.h>

@class NXNetworkConnection;

/**
 * @brief What happened to a network interface.
 * @ingroup Network
 */
typedef enum {
  NXNetworkEventScanned = 0,      ///< A scan found a network, which is -network
  NXNetworkEventScanDone,         ///< A scan's finished
  NXNetworkEventJoining,          ///< It's joining a network
  NXNetworkEventConnected,        ///< It's joined a network, which is -network, or
                                  ///< -connection's connected
  NXNetworkEventStatus,           ///< It's still joined, with -network's signal now
  NXNetworkEventDisconnected,     ///< It's left a network, or lost it
  NXNetworkEventBadPassword,      ///< It couldn't join, as the password's wrong
  NXNetworkEventNotFound,         ///< It couldn't join, as the network wasn't found
  NXNetworkEventError,            ///< Something else went wrong
  NXNetworkEventTime,             ///< An NXNetworkTime got the time, which is -date
  NXNetworkEventResolved,         ///< -host was looked up: it's at -addresses
  NXNetworkEventUnresolved,       ///< -host couldn't be looked up, or isn't there
  NXNetworkEventNotConnected,     ///< -connection couldn't look its host up, or connect
  NXNetworkEventReadable,         ///< -connection has something to read
  NXNetworkEventClosed,           ///< -connection's peer closed it: there's no more
  NXNetworkEventAccepted,         ///< A listener accepted -connection
} NXNetworkEventType;

/**
 * @brief What a network interface, an NXNetworkTime, an NXNetworkResolver, an
 * NXNetworkConnection or an NXNetworkListener sends its target: what happened, and
 * the network it happened to, the time it got, the host it looked up, or the
 * connection, if there is one.
 * @ingroup Network
 *
 * An event can't change, so any number of threads can use it at once.
 *
 * \headerfile NXNetworkEvent.h Network/Network.h
 */
@interface NXNetworkEvent : NXObject {
@private
  id _source;                   ///< What sent it, which is retained
  NXNetworkEventType _type;     ///< What happened
  NXWirelessNetwork *_network;  ///< The network, or nil
  NXDate *_date;                ///< The time, or nil
  NXString *_host;              ///< The host name looked up, or nil
  NXArray *_addresses;          ///< Its addresses, or nil
  NXNetworkConnection *_connection; ///< The connection, or nil
}

/**
 * @brief Returns what sent it, the NXNetworkInterface, NXNetworkTime,
 * NXNetworkResolver, NXNetworkConnection or NXNetworkListener.
 */
- (id)source;

/**
 * @brief Returns what happened.
 */
- (NXNetworkEventType)type;

/**
 * @brief Returns the network it happened to, or nil, as when a scan's done.
 */
- (NXWirelessNetwork *)network;

/**
 * @brief Returns the time an NXNetworkTime got, in UTC, for NXNetworkEventTime, or
 * nil.
 */
- (NXDate *)date;

/**
 * @brief Returns the host name an NXNetworkResolver looked up, for
 * NXNetworkEventResolved and NXNetworkEventUnresolved, or nil.
 */
- (NXString *)host;

/**
 * @brief Returns a copy of its addresses, as strings, for NXNetworkEventResolved,
 * or an empty array for NXNetworkEventUnresolved, or nil.
 */
- (NXArray *)addresses;

/**
 * @brief Returns the connection, for an NXNetworkConnection's events, which is
 * what sent it, and for NXNetworkEventAccepted, which is the one accepted; or nil.
 */
- (NXNetworkConnection *)connection;

@end
