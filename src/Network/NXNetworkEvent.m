#include "NXNetwork+Private.h"

@implementation NXNetworkEvent

- (void)dealloc {
  [_source release];
  [_network release];
  [_date release];
  [_host release];
  [_addresses release];
  [_connection release];
  [super dealloc];
}

- (id)source {
  return _source;
}

- (NXNetworkEventType)type {
  return _type;
}

- (NXWirelessNetwork *)network {
  return _network;
}

- (NXDate *)date {
  return _date;
}

- (NXString *)host {
  return _host;
}

// A copy, as an array can be changed, and an event can't
- (NXArray *)addresses {
  return _addresses != nil ? [[_addresses copy] autorelease] : nil;
}

- (NXNetworkConnection *)connection {
  return _connection;
}

- (NXString *)description {
  static const char *names[] = {"scanned",       "scan done", "joining",
                                "connected",     "status",    "disconnected",
                                "bad password",  "not found", "error",
                                "time",          "resolved",  "unresolved",
                                "not connected", "readable",  "closed",
                                "accepted"};
  if (_connection != nil) {
    return [NXString stringWithFormat:@"<NXNetworkEvent %s %@:%u>", names[_type],
                                      [_connection host], (unsigned)[_connection port]];
  }
  if (_host != nil) {
    return [NXString stringWithFormat:@"<NXNetworkEvent %s %@ %@>", names[_type], _host,
                                      _addresses];
  }
  if (_date != nil) {
    return [NXString stringWithFormat:@"<NXNetworkEvent %s %@>", names[_type], _date];
  }
  return [NXString stringWithFormat:@"<NXNetworkEvent %s %@>", names[_type],
                                    _network != nil ? [_network name] : @""];
}

@end

@implementation NXNetworkEvent (Private)

+ (NXNetworkEvent *)eventWithHost:(NXString *)host
                         addresses:(NXArray *)addresses
                            source:(id)source {
  if (host == nil || addresses == nil) {
    return nil;
  }
  NXNetworkEvent *e = [[[NXNetworkEvent alloc] init] autorelease];
  if (e != nil) {
    e->_source = [source retain];
    e->_type = [addresses count] > 0 ? NXNetworkEventResolved : NXNetworkEventUnresolved;
    e->_host = [host retain];
    e->_addresses = [addresses retain];
  }
  return e;
}

+ (NXNetworkEvent *)eventWithType:(NXNetworkEventType)type
                         connection:(NXNetworkConnection *)connection
                             source:(id)source {
  if (connection == nil) {
    return nil;
  }
  NXNetworkEvent *e = [[[NXNetworkEvent alloc] init] autorelease];
  if (e != nil) {
    e->_source = [source retain];
    e->_type = type;
    e->_connection = [connection retain];
  }
  return e;
}

+ (NXNetworkEvent *)eventWithDate:(NXDate *)date source:(id)source {
  if (date == nil) {
    return nil;
  }
  NXNetworkEvent *e = [[[NXNetworkEvent alloc] init] autorelease];
  if (e != nil) {
    e->_source = [source retain];
    e->_type = NXNetworkEventTime;
    e->_date = [date retain];
  }
  return e;
}

+ (NXNetworkEvent *)eventWithHIDEvent:(const hid_event_t *)event source:(id)source {
  if (event->type != hid_event_type_wifi) {
    return nil;
  }
  const hid_wifi_t *wifi = &event->data.wifi;
  NXNetworkEventType type;
  switch (wifi->event) {
  case hw_wifi_event_scan:
    type = wifi->has_network ? NXNetworkEventScanned : NXNetworkEventScanDone;
    break;
  case hw_wifi_event_joining:
    type = NXNetworkEventJoining;
    break;
  case hw_wifi_event_connected:
    type = NXNetworkEventConnected;
    break;
  case hw_wifi_event_status:
    type = NXNetworkEventStatus;
    break;
  case hw_wifi_event_disconnected:
    type = NXNetworkEventDisconnected;
    break;
  case hw_wifi_event_badauth:
    type = NXNetworkEventBadPassword;
    break;
  case hw_wifi_event_notfound:
    type = NXNetworkEventNotFound;
    break;
  default:
    type = NXNetworkEventError;
    break;
  }
  NXNetworkEvent *e = [[[self alloc] init] autorelease];
  if (e != nil) {
    e->_source = [source retain];
    e->_type = type;
    if (wifi->has_network) {
      e->_network = [[NXWirelessNetwork networkWithWiFiNetwork:&wifi->network] retain];
    }
  }
  return e;
}

@end
