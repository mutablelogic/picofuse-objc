#include "../Application/NXEventDispatch+Private.h"
#include "../Application/NXEventSource+Private.h"
#include "NXMethod+Private.h"
#include "NXNetwork+Private.h"
#include "NXStream+Private.h"
#include <picofuse/net.h>
#include <runtime/gcc/runtime.h>

// The events waiting to be sent, in the order they're sent
enum {
  PENDING_CONNECTED = 1u << 0,
  PENDING_NOT_CONNECTED = 1u << 1,
  PENDING_READABLE = 1u << 2,
  PENDING_CLOSED = 1u << 3,
};

// Whether its peer's closed it: once it has, and nothing's left to read, Closed is sent
enum {
  PEER_OPEN = 0,
  PEER_CLOSED,
  PEER_CLOSED_SENT,
};

// Numbers each stream device's registration, which its events carry, so those
// from one before, or another connection's which had the same device slot, are
// ignored
static uintptr_t attachments = 0;

// picofuse's net device, and how many connections and listeners have it
static hid_device_t *net_device = NULL;
static unsigned net_device_count = 0;

BOOL NXNetworkDeviceAttach(hid_t *hid) {
  BOOL attached;
  @synchronized([NXNetworkConnection class]) {
    if (net_device == NULL) {
      net_device = net_register_hid(hid, NULL);
    }
    if (net_device != NULL) {
      net_device_count++;
    }
    attached = net_device != NULL;
  }
  return attached;
}

// Once none has it, connections being made stop
void NXNetworkDeviceDetach(hid_t *hid) {
  @synchronized([NXNetworkConnection class]) {
    if (net_device_count > 0 && --net_device_count == 0) {
      hid_deregister(hid, net_device);
      net_device = NULL;
    }
  }
}

@interface NXNetworkConnection (Source) <NXEventSourcePrivate>
- (BOOL)watchStream;
- (void)unwatchStream;
- (uint32_t)stopConnecting;
- (void)queueClosedIfRead;
- (void)sendPending;
- (void)hostResolved:(NXNetworkEvent *)event attempt:(unsigned)attempt;
@end

// What a lookup's result is sent to, with the attempt it's for, so a result for one
// which was stopped can't be taken for a later one's
@interface NXNetworkConnectionLookup : NXObject {
@public
  NXNetworkConnection *_connection; ///< Retained
  unsigned _attempt;
}
- (void)resolved:(NXNetworkEvent *)event;
@end

@implementation NXNetworkConnectionLookup

- (void)dealloc {
  [_connection release];
  [super dealloc];
}

- (void)resolved:(NXNetworkEvent *)event {
  [_connection hostResolved:event attempt:_attempt];
}

@end

@implementation NXNetworkConnection

+ (NXNetworkConnection *)connectionToHost:(NXString *)host port:(uint16_t)port {
  if (host == nil || port == 0) {
    return nil;
  }
  NXEventDispatch *dispatch = [[[NXEventDispatch alloc] init] autorelease];
  NXNetworkConnection *connection = [[[self alloc] init] autorelease];
  if (dispatch == nil || connection == nil) {
    return nil;
  }
  connection->_host = [host copy];
  connection->_port = port;
  connection->_dispatch = [dispatch retain];
  return connection;
}

- (void)dealloc {
  [_host release];
  [_target release];
  [_dispatch release];
  [super dealloc];
}

- (NXString *)host {
  return _host;
}

- (uint16_t)port {
  return _port;
}

- (BOOL)setTarget:(id)target selector:(SEL)selector {
  if (target != nil) {
    if (selector == NULL || NXMethodArguments(selector) != 1) {
      return NO;
    }
    const char *types = object_getMethodTypes(target, selector);
    if (types == NULL || !NXMethodReturnsScalar(types) || !NXMethodTakesObject(types)) {
      return NO;
    }
  }
  id old;
  @synchronized(self) {
    old = _target;
    _target = [target retain];
    _selector = target == nil ? NULL : selector;
  }
  [old release];
  return YES;
}

- (NXDuration)timeout {
  NXDuration timeout;
  @synchronized(self) {
    timeout = _timeout;
  }
  return timeout;
}

- (BOOL)setTimeout:(NXDuration)timeout {
  if (timeout < 0) {
    return NO;
  }
  @synchronized(self) {
    _timeout = timeout;
  }
  return YES;
}

- (BOOL)isAttached {
  BOOL attached;
  @synchronized(self) {
    attached = _hid != NULL;
  }
  return attached;
}

- (BOOL)isConnected {
  BOOL connected;
  @synchronized(self) {
    connected = [self stream] != NULL;
  }
  return connected;
}

// Its stream device goes first, under the lock, so an event being handled
// doesn't look at a stream which is closed; and a lookup or connection being made
// stops, with the events waiting
- (void)close {
  uint32_t lookup;
  @synchronized(self) {
    [self unwatchStream];
    lookup = [self stopConnecting];
    _pending = 0;
    _ended = YES;
    [super close];
  }
  if (lookup != 0) {
    [[NXNetworkResolver sharedResolver] cancelLookup:lookup];
  }
}

// Once its peer's closed it, a read which leaves nothing to read has Closed sent next
- (size_t)readBytes:(void *)bytes length:(size_t)length {
  size_t count = [super readBytes:bytes length:length];
  BOOL closed;
  @synchronized(self) {
    [self queueClosedIfRead];
    closed = (_pending & PENDING_CLOSED) != 0;
  }
  if (closed) {
    [self sendPending];
  }
  return count;
}

- (NXString *)description {
  return
      [NXString stringWithFormat:@"<NXNetworkConnection %@:%u>", _host, (unsigned)_port];
}

@end

@implementation NXNetworkConnection (Private)

- (id)initWithStream:(sys_iostream_t *)stream host:(NXString *)host port:(uint16_t)port {
  NXEventDispatch *dispatch = [[NXEventDispatch alloc] init];
  self = [super init];
  if (self == nil || dispatch == nil || host == nil || ![self openStream:stream]) {
    sys_iostream_close(stream);
    [dispatch release];
    [self release];
    return nil;
  }
  _host = [host copy];
  _port = port;
  _dispatch = dispatch;
  _started = YES;
  return self;
}

@end

@implementation NXNetworkConnection (Source)

// Its stream's HID device, under its lock, so each time it can be read is an
// event
- (BOOL)watchStream {
  sys_iostream_t *stream = [self stream];
  if (_device == NULL && _hid != NULL && stream != NULL) {
    @synchronized([NXNetworkConnection class]) {
      _attachment = ++attachments;
    }
    _device = hid_register_iostream(_hid, stream, (void *)_attachment);
  }
  return _device != NULL;
}

- (void)unwatchStream {
  if (_device != NULL) {
    hid_deregister(_hid, _device);
    _device = NULL;
  }
}

// A lookup or connection being made stops, under its lock, and it can start again.
// Returns the lookup, which the caller cancels outside its lock.
- (uint32_t)stopConnecting {
  uint32_t lookup = _lookup;
  if (_connect != 0) {
    net_connect_cancel(_connect);
  }
  if (_connect != 0 || _lookup != 0) {
    _started = NO;
  }
  _connect = 0;
  _lookup = 0;
  return lookup;
}

// Under its lock: once its peer's closed it, and nothing's left to read, which a peek
// keeps for the next read if there is, Closed's next, and its stream device goes
- (void)queueClosedIfRead {
  if (_peer == PEER_CLOSED && [self stream] != NULL && [self peek] == NXStreamEnd) {
    _peer = PEER_CLOSED_SENT;
    [self unwatchStream];
    _pending |= PENDING_CLOSED;
  }
}

// The net device, and then: the stream device, if it's connected; or, the first
// time, the host's lookup, or the connection, if it's an address. It fails, and
// isn't attached, if it's closed, or can't start.
- (BOOL)attachToHID:(hid_t *)hid {
  BOOL started = NO;
  @synchronized(self) {
    if (_hid != NULL) {
      started = YES;
    } else if (!_ended && NXNetworkDeviceAttach(hid)) {
      _hid = hid;
      if ([self stream] != NULL) {
        started = [self watchStream];
      } else if (!_started) {
        net_addr_t addr;
        if (net_addr_parse([_host cStr], &addr)) {
          _connect = net_connect(net_proto_tcp, &addr, _port, NXDurationMilliseconds(_timeout));
          started = _connect != 0;
        } else {
          // The resolver's attached too, if it isn't: this is called with the
          // application's lock held, which can be taken again
          NXNetworkResolver *resolver = [NXNetworkResolver sharedResolver];
          if (resolver != nil && ![resolver isAttached]) {
            [[NXApplication sharedApplication] attachEventSource:resolver];
          }
          NXNetworkConnectionLookup *lookup =
              [[[NXNetworkConnectionLookup alloc] init] autorelease];
          if (lookup != nil) {
            lookup->_connection = [self retain];
            lookup->_attempt = ++_attempt;
            _lookup = [resolver lookupHost:_host
                                      IPv6:NO
                                    target:lookup
                                  selector:@selector(resolved:)];
          }
          started = _lookup != 0;
        }
        _started = started;
      }
      if (!started) {
        _hid = NULL;
        NXNetworkDeviceDetach(hid);
      }
    }
  }
  return started;
}

// A lookup or connection being made stops, to start again if it's attached again, and
// one made's left open, without events
- (void)detachFromHID:(hid_t *)hid {
  uint32_t lookup = 0;
  @synchronized(self) {
    if (_hid != NULL) {
      [self unwatchStream];
      lookup = [self stopConnecting];
      _pending = 0;
      _hid = NULL;
      NXNetworkDeviceDetach(hid);
    }
  }
  // Outside its lock, as for -close
  if (lookup != 0) {
    [[NXNetworkResolver sharedResolver] cancelLookup:lookup];
  }
}

- (BOOL)ownsEvent:(hid_event_t *)event {
  BOOL owns = NO;
  @synchronized(self) {
    net_connection_t connection;
    if (_hid == NULL) {
      owns = NO;
    } else if (event->type == hid_event_type_iostream) {
      owns = _device != NULL && event->device == _device &&
             event->data.iostream.userdata == (void *)_attachment;
    } else {
      owns = _connect != 0 && net_event_connection(event, &connection) &&
             connection.id == _connect;
    }
  }
  return owns;
}

// A connection's made, or not; or its stream can be read, which it's sent even once
// its peer's closed it, so what's left is read, before Closed
- (void)handleEvent:(hid_event_t *)event {
  @synchronized(self) {
    if (![self ownsEvent:event]) {
      return;
    }
    if (event->type == hid_event_type_iostream) {
      if (event->data.iostream.events & sys_iostream_event_read) {
        _pending |= PENDING_READABLE;
        if (_peer == PEER_OPEN && sys_iostream_eof([self stream])) {
          _peer = PEER_CLOSED;
        }
      }
    } else {
      net_connection_t connection;
      net_event_connection(event, &connection);
      _connect = 0;
      sys_iostream_t *stream = connection.connected ? net_event_take_stream(event) : NULL;
      // Without its stream device, it couldn't say when it can be read, so it's
      // closed, as one is which was closed while it was being made
      if (stream != NULL && !_ended && [self openStream:stream]) {
        stream = NULL;
        if ([self watchStream]) {
          _pending |= PENDING_CONNECTED;
        } else {
          [super close];
          _pending |= PENDING_NOT_CONNECTED;
        }
      } else {
        sys_iostream_close(stream);
        _pending |= PENDING_NOT_CONNECTED;
      }
    }
  }
  [self sendPending];
}

// The host's lookup, sent by the resolver: it connects to its first address. A
// result for an attempt which was stopped is ignored.
- (void)hostResolved:(NXNetworkEvent *)event attempt:(unsigned)attempt {
  @synchronized(self) {
    if (_hid == NULL || _lookup == 0 || attempt != _attempt) {
      return;
    }
    _lookup = 0;
    NXArray *addresses = [event addresses];
    net_addr_t addr;
    if ([addresses count] > 0 &&
        net_addr_parse([[addresses objectAtIndex:0] cStr], &addr)) {
      _connect = net_connect(net_proto_tcp, &addr, _port, NXDurationMilliseconds(_timeout));
    }
    if (_connect == 0) {
      _pending |= PENDING_NOT_CONNECTED;
    }
  }
  [self sendPending];
}

// The events waiting go to its target, one at a time, in order, by one thread:
// any other which has more leaves them to it. Each is sent outside its lock, so
// the target can detach it, or close it; once it's detached, none is.
- (void)sendPending {
  id previous = nil;
  BOOL sending = NO;
  BOOL done = NO;
  BOOL readable = NO; // a Readable was just sent, after which Closed may be next
  while (!done) {
    NXNetworkEventType type = NXNetworkEventClosed;
    id target = nil;
    SEL selector = NULL;
    @synchronized(self) {
      if (readable) {
        [self queueClosedIfRead];
      }
      if (_hid == NULL || _target == nil) {
        _pending = 0;
      }
      if (!sending && (_sending || _pending == 0)) {
        done = YES;
      } else {
        if (!sending) {
          _sending = sending = YES;
          previous = [_dispatch enter];
        }
        unsigned bit = _pending & -_pending;
        _pending &= ~bit;
        switch (bit) {
        case 0:
          _sending = NO;
          done = YES;
          break;
        case PENDING_CONNECTED:
          type = NXNetworkEventConnected;
          break;
        case PENDING_NOT_CONNECTED:
          type = NXNetworkEventNotConnected;
          break;
        case PENDING_READABLE:
          type = NXNetworkEventReadable;
          break;
        default:
          break;
        }
        if (!done) {
          target = [_target retain];
          selector = _selector;
        }
      }
    }
    if (target != nil) {
      NXNetworkEvent *e = [NXNetworkEvent eventWithType:type connection:self source:self];
      if (e != nil) {
        void (*imp)(void) = (void (*)(void))objc_msg_lookup(target, selector);
        ((void (*)(id, SEL, id))imp)(target, selector, e);
      }
      [target release];
    }
    readable = target != nil && type == NXNetworkEventReadable;
  }
  if (sending) {
    [_dispatch leave:previous];
  }
}

- (void)waitForMessages {
  [_dispatch wait];
}

@end
