#include "../Application/NXEventDispatch+Private.h"
#include "../Application/NXEventSource+Private.h"
#include "NXMethod+Private.h"
#include "NXNetwork+Private.h"
#include <picofuse/net.h>
#include <runtime/gcc/runtime.h>

@interface NXNetworkListener (Private) <NXEventSourcePrivate>
@end

// Numbers each attachment, which its connections' events carry, as picofuse reuses a
// listener's slot: one queued for a listener before it with the same address is ignored
static uintptr_t attachments = 0;

@implementation NXNetworkListener

+ (NXNetworkListener *)listenerOnPort:(uint16_t)port {
  if (port == 0) {
    return nil;
  }
  NXEventDispatch *dispatch = [[[NXEventDispatch alloc] init] autorelease];
  NXNetworkListener *listener = [[[self alloc] init] autorelease];
  if (dispatch == nil || listener == nil) {
    return nil;
  }
  listener->_port = port;
  listener->_dispatch = [dispatch retain];
  return listener;
}

- (void)dealloc {
  [_target release];
  [_dispatch release];
  [super dealloc];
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

- (BOOL)isAttached {
  BOOL attached;
  @synchronized(self) {
    attached = _hid != NULL;
  }
  return attached;
}

- (NXString *)description {
  return [NXString stringWithFormat:@"<NXNetworkListener %u>", (unsigned)_port];
}

@end

@implementation NXNetworkListener (Private)

// The net device, which has the connections it accepts, and then the listener;
// it fails if the port can't be listened on
- (BOOL)attachToHID:(hid_t *)hid {
  BOOL attached = NO;
  @synchronized(self) {
    if (_hid != NULL) {
      attached = YES;
    } else if (NXNetworkDeviceAttach(hid)) {
      net_addr_t any = net_addr_v4_any();
      @synchronized([NXNetworkListener class]) {
        _attachment = ++attachments;
      }
      _listener =
          net_listener_init(net_proto_tcp, &any, _port, NULL, (void *)_attachment);
      if (_listener != NULL) {
        _hid = hid;
        attached = YES;
      } else {
        NXNetworkDeviceDetach(hid);
      }
    }
  }
  return attached;
}

// Connections it's accepted which haven't been sent are closed, as their events
// go
- (void)detachFromHID:(hid_t *)hid {
  @synchronized(self) {
    if (_hid != NULL) {
      net_listener_deinit(_listener);
      _listener = NULL;
      _hid = NULL;
      NXNetworkDeviceDetach(hid);
    }
  }
}

- (BOOL)ownsEvent:(hid_event_t *)event {
  BOOL owns;
  @synchronized(self) {
    net_accept_t accept;
    owns = _listener != NULL && net_event_accept(event, &accept) &&
           accept.listener == _listener && accept.userdata == (void *)_attachment;
  }
  return owns;
}

// The connection goes to the target, as one of its own, from its peer
- (void)handleEvent:(hid_event_t *)event {
  NXNetworkEvent *e = nil;
  id target = nil;
  SEL selector = NULL;
  id previous = nil;
  @synchronized(self) {
    net_accept_t accept;
    if ([self ownsEvent:event] && _target != nil && net_event_accept(event, &accept)) {
      char buf[48];
      net_addr_to_string(&accept.remote, buf, sizeof(buf));
      NXNetworkConnection *connection =
          [[[NXNetworkConnection alloc] initWithStream:net_event_take_stream(event)
                                                  host:[NXString stringWithCString:buf]
                                                  port:accept.remote_port] autorelease];
      e = [NXNetworkEvent eventWithType:NXNetworkEventAccepted
                             connection:connection
                                 source:self];
      if (e != nil) {
        target = [_target retain];
        selector = _selector;
        previous = [_dispatch enter];
      }
    }
  }
  if (e != nil) {
    void (*imp)(void) = (void (*)(void))objc_msg_lookup(target, selector);
    ((void (*)(id, SEL, id))imp)(target, selector, e);
    [target release];
    [_dispatch leave:previous];
  }
}

- (void)waitForMessages {
  [_dispatch wait];
}

@end
