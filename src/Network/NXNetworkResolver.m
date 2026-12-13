#include "../Application/NXEventDispatch+Private.h"
#include "../Application/NXEventSource+Private.h"
#include "NXMethod+Private.h"
#include "NXNetwork+Private.h"
#include <picofuse/net.h>
#include <runtime/gcc/runtime.h>

// As many lookups as picofuse's resolver has waiting at once
#define LOOKUPS 4
_Static_assert(LOOKUPS == NET_DNS_MAX_LOOKUPS, "one slot for each lookup");

@interface NXNetworkResolver (Private) <NXEventSourcePrivate>
- (void)cancelLookups;
@end

// The resolver, which is made once, and kept
static NXNetworkResolver *shared_resolver = nil;

@implementation NXNetworkResolver

+ (NXNetworkResolver *)sharedResolver {
  NXNetworkResolver *resolver;
  @synchronized([NXNetworkResolver class]) {
    if (shared_resolver == nil) {
      NXEventDispatch *dispatch = [[NXEventDispatch alloc] init];
      net_dns_t *dns = dispatch != nil ? net_dns_init(0) : NULL;
      if (dns != NULL) {
        shared_resolver = [[NXNetworkResolver alloc] init];
        if (shared_resolver == nil) {
          net_dns_deinit(dns);
        } else {
          shared_resolver->_dns = dns;
          shared_resolver->_dispatch = [dispatch retain];
        }
      }
      [dispatch release];
    }
    resolver = shared_resolver;
  }
  return resolver;
}

- (void)dealloc {
  [self cancelLookups];
  net_dns_deinit(_dns);
  [_dispatch release];
  [_target release];
  [super dealloc];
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

- (BOOL)lookupHost:(NXString *)host {
  return [self lookupHost:host IPv6:NO];
}

- (BOOL)lookupHost:(NXString *)host IPv6:(BOOL)ipv6 {
  return [self lookupHost:host IPv6:ipv6 target:nil selector:NULL] != 0;
}

- (BOOL)isAttached {
  BOOL attached;
  @synchronized(self) {
    attached = _device != NULL;
  }
  return attached;
}

@end

@implementation NXNetworkResolver (Lookup)

// Its id's kept with its name under the lock, so its result, which may come at
// once, waits for it
- (uint32_t)lookupHost:(NXString *)host
                  IPv6:(BOOL)ipv6
                target:(id)target
              selector:(SEL)selector {
  if (host == nil) {
    return 0;
  }
  uint32_t id = 0;
  @synchronized(self) {
    int slot = -1;
    for (int i = 0; i < LOOKUPS && slot < 0; i++) {
      if (_ids[i] == 0) {
        slot = i;
      }
    }
    if (_device != NULL && slot >= 0) {
      id = net_dns_lookup(_dns, [host cStr],
                          ipv6 ? net_addr_family_v6 : net_addr_family_v4);
      if (id != 0) {
        _ids[slot] = id;
        _hosts[slot] = [host copy];
        _targets[slot] = [target retain];
        _selectors[slot] = selector;
      }
    }
  }
  return id;
}

- (void)cancelLookup:(uint32_t)lookup {
  id target = nil;
  @synchronized(self) {
    for (int i = 0; i < LOOKUPS && lookup != 0; i++) {
      if (_ids[i] == lookup) {
        net_dns_cancel(_dns, _ids[i]);
        _ids[i] = 0;
        [_hosts[i] release];
        _hosts[i] = nil;
        target = _targets[i];
        _targets[i] = nil;
        _selectors[i] = NULL;
      }
    }
  }
  [target release];
}

@end

@implementation NXNetworkResolver (Private)

// Lookups waiting end, without results
- (void)cancelLookups {
  id targets[LOOKUPS] = {nil};
  @synchronized(self) {
    for (int i = 0; i < LOOKUPS; i++) {
      if (_ids[i] != 0) {
        net_dns_cancel(_dns, _ids[i]);
        _ids[i] = 0;
        [_hosts[i] release];
        _hosts[i] = nil;
        targets[i] = _targets[i];
        _targets[i] = nil;
        _selectors[i] = NULL;
      }
    }
  }
  for (int i = 0; i < LOOKUPS; i++) {
    [targets[i] release];
  }
}

// picofuse's DNS HID device, which reports each lookup's result
- (BOOL)attachToHID:(hid_t *)hid {
  BOOL attached;
  @synchronized(self) {
    if (_device == NULL) {
      _device = net_dns_register_hid(hid, _dns, NULL);
    }
    attached = _device != NULL;
  }
  return attached;
}

- (void)detachFromHID:(hid_t *)hid {
  @synchronized(self) {
    if (_device != NULL) {
      hid_deregister(hid, _device);
      _device = NULL;
    }
    [self cancelLookups];
  }
}

- (BOOL)ownsEvent:(hid_event_t *)event {
  BOOL owns;
  @synchronized(self) {
    owns = _device != NULL && event->device == _device;
  }
  return owns;
}

// A result goes to the target, if there is one, with its name, while it's
// attached; one whose lookup it no longer has, as it was detached since, isn't.
// Its target's taken under its lock, and the message is sent outside it, so the
// target can attach or detach sources; detaching waits for it - see
// NXEventDispatch.
- (void)handleEvent:(hid_event_t *)event {
  net_dns_result_t result;
  NXNetworkEvent *e;
  id target;
  SEL selector;
  id previous;
  @synchronized(self) {
    if (_device == NULL || event->device != _device ||
        !net_dns_event_result(event, &result)) {
      return;
    }
    int slot = -1;
    for (int i = 0; i < LOOKUPS && slot < 0; i++) {
      if (_ids[i] == result.id) {
        slot = i;
      }
    }
    if (slot < 0) {
      return;
    }
    NXString *host = [_hosts[slot] autorelease];
    // A lookup with its own target is sent there, and not to the resolver's
    target = [_targets[slot] autorelease];
    selector = _selectors[slot];
    _ids[slot] = 0;
    _hosts[slot] = nil;
    _targets[slot] = nil;
    _selectors[slot] = NULL;
    if (target == nil) {
      target = _target;
      selector = _selector;
    }
    if (target == nil) {
      return;
    }
    NXArray *addresses = [NXArray array];
    for (uint8_t i = 0; result.status == net_dns_status_done && i < result.count; i++) {
      char buf[48];
      if (net_addr_to_string(&result.addrs[i], buf, sizeof(buf)) > 0) {
        [addresses appendObject:[NXString stringWithCString:buf]];
      }
    }
    e = [NXNetworkEvent eventWithHost:host addresses:addresses source:self];
    if (e == nil) {
      return;
    }
    [target retain];
    previous = [_dispatch enter];
  }
  void (*imp)(void) = (void (*)(void))objc_msg_lookup(target, selector);
  ((void (*)(id, SEL, id))imp)(target, selector, e);
  [target release];
  [_dispatch leave:previous];
}

- (void)waitForMessages {
  [_dispatch wait];
}

@end
