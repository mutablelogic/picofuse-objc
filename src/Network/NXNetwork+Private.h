#pragma once
#include <Network/Network.h>
#include <picofuse/hid.h>
#include <picofuse/hw.h>

@interface NXWirelessNetwork (Private)
// A network as picofuse describes it, from a scan or a connection
+ (NXWirelessNetwork *)networkWithWiFiNetwork:(const hw_wifi_network_t *)network;
// It as picofuse describes it, to join
- (void)getWiFiNetwork:(hw_wifi_network_t *)network;
@end

@interface NXNetworkEvent (Private)
// An event for a HID Wi-Fi event, from a source
+ (NXNetworkEvent *)eventWithHIDEvent:(const hid_event_t *)event source:(id)source;
// An event for a host an NXNetworkResolver looked up: resolved if it has addresses
+ (NXNetworkEvent *)eventWithHost:(NXString *)host
                         addresses:(NXArray *)addresses
                            source:(id)source;
// An event for the time an NXNetworkTime got
+ (NXNetworkEvent *)eventWithDate:(NXDate *)date source:(id)source;
// An event for a connection, from a source
+ (NXNetworkEvent *)eventWithType:(NXNetworkEventType)type
                         connection:(NXNetworkConnection *)connection
                             source:(id)source;
@end

@interface NXNetworkResolver (Lookup)
// Starts a lookup whose result is sent to a target of its own, and not the
// resolver's. Returns its id, or 0 as for -lookupHost:IPv6:.
- (uint32_t)lookupHost:(NXString *)host
                  IPv6:(BOOL)ipv6
                target:(id)target
              selector:(SEL)selector;
// Stops a lookup, which then has no result, or does nothing if it's ended
- (void)cancelLookup:(uint32_t)lookup;
@end

@interface NXNetworkConnection (Private)
// A connection accepted by a listener, from its peer, which owns the stream
- (id)initWithStream:(sys_iostream_t *)stream host:(NXString *)host port:(uint16_t)port;
@end

// picofuse's net HID device, which connections and listeners share: each which is
// attached has it registered, and it's deregistered once none is. Returns NO if it
// can't be registered.
BOOL NXNetworkDeviceAttach(hid_t *hid);
void NXNetworkDeviceDetach(hid_t *hid);
