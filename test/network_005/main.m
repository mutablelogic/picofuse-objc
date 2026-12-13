// NXNetworkConnection and NXNetworkListener: arguments and targets; then,
// attached before the application runs, a listener, a connection to it by name,
// which attaches the resolver, and one to a port nothing listens on. The
// connection's Connected, then Readable for the reply, then Closed once the
// listener's end closes; the accepted one's Readable for the request; the
// other's NotConnected. Each without the run loop waiting. A Pico's network has
// no loopback, so there only the arguments, and that the listener listens once
// the radio's on, are tested.
#include <Network/Network.h>
#include <picofuse/hw.h>
#include <string.h>
#include <test/test.h>

#define WAIT_MS 10000
#define PORT 18085
#define REFUSED_PORT 1
#define EVENTS 16

@interface Test : NXObject <NXApplicationDelegate> {
@public
  NXNetworkListener *listener;
  NXNetworkConnection *client;
  NXNetworkConnection *refused;
  NXNetworkConnection *server;
  NXNetworkEventType events[EVENTS]; // the client's, in order
  int count;
  NXNetworkEventType refusedEvent;
  char request[16];
  size_t requestLength;
  char reply[16];
  size_t replyLength;
  BOOL replied;
}
@end

@implementation Test

- (void)event {
}

- (void)finishIfDone {
  BOOL done;
  @synchronized(self) {
    done = count > 0 && events[count - 1] == NXNetworkEventClosed &&
           refusedEvent == NXNetworkEventNotConnected;
  }
  if (done) {
    [[NXApplication sharedApplication] terminateWithStatus:0];
  }
}

- (void)accepted:(NXNetworkEvent *)event {
  test_assert([event source] == listener && [event type] == NXNetworkEventAccepted);
  NXNetworkConnection *connection = [event connection];
  test_assert(connection != nil && [connection isConnected] && ![connection isAttached]);
  sys_printf("[network_005] %s\n", [[event description] cStr]);
  @synchronized(self) {
    test_assert(server == nil);
    server = [connection retain];
  }
  test_assert([connection setTarget:self selector:@selector(serverChanged:)]);
  test_assert([[NXApplication sharedApplication] attachEventSource:connection]);
}

// The request's read, and once it's all here, the reply's written and its end
// closed
- (void)serverChanged:(NXNetworkEvent *)event {
  NXNetworkConnection *connection = [event connection];
  test_assert([event source] == connection && connection == server);
  if ([event type] != NXNetworkEventReadable) {
    return;
  }
  BOOL respond = NO;
  @synchronized(self) {
    requestLength += [connection readBytes:request + requestLength
                                    length:sizeof(request) - 1 - requestLength];
    respond = !replied && requestLength == 4;
    replied = replied || respond;
  }
  if (respond) {
    test_assert(memcmp(request, "ping", 4) == 0);
    test_assert([connection writeString:@"pong"] == 4);
    [[NXApplication sharedApplication] detachEventSource:connection];
    test_assert(![connection isAttached]);
    [connection close];
    test_assert(![connection isConnected]);
  }
}

- (void)clientChanged:(NXNetworkEvent *)event {
  test_assert([event source] == client && [event connection] == client);
  sys_printf("[network_005] %s\n", [[event description] cStr]);
  @synchronized(self) {
    test_assert(count < EVENTS);
    events[count++] = [event type];
  }
  switch ([event type]) {
  case NXNetworkEventConnected:
    test_assert([client isConnected]);
    test_assert([client writeString:@"ping"] == 4);
    break;
  case NXNetworkEventReadable:
    @synchronized(self) {
      replyLength += [client readBytes:reply + replyLength
                                length:sizeof(reply) - 1 - replyLength];
    }
    break;
  case NXNetworkEventClosed:
    [[NXApplication sharedApplication] detachEventSource:client];
    [client close];
    break;
  default:
    break;
  }
  [self finishIfDone];
}

- (void)refusedChanged:(NXNetworkEvent *)event {
  test_assert([event source] == refused);
  sys_printf("[network_005] %s\n", [[event description] cStr]);
  @synchronized(self) {
    refusedEvent = [event type];
  }
  [self finishIfDone];
}

- (void)timeout:(NXTimer *)timer {
  (void)timer;
  [[NXApplication sharedApplication] terminateWithStatus:2];
}

- (void)applicationDidStart:(NXApplication *)application watchdogReset:(BOOL)reset {
  (void)reset;
  test_assert([listener isAttached]);
#if defined(SYSTEM_NAME_PICO)
  [application terminateWithStatus:0];
#else
  (void)application;
  // The connection to a name has had the resolver attached, for its lookup
  test_assert([client isAttached] && [refused isAttached]);
  test_assert([[NXNetworkResolver sharedResolver] isAttached]);
  test_assert([[NXTimer timerWithInterval:WAIT_MS * NXMillisecond
                                  repeats:NO
                                   target:self
                                 selector:@selector(timeout:)] schedule]);
#endif
}

@end

test_main(0) {
  // The hardware, which starts the radio, as NXApplicationMain() would
  hw_init();
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];

  // Arguments
  test_assert([NXNetworkConnection connectionToHost:nil port:80] == nil);
  test_assert([NXNetworkConnection connectionToHost:@"localhost" port:0] == nil);
  test_assert([NXNetworkListener listenerOnPort:0] == nil);

  Test *test = [[Test new] autorelease];
  test->refusedEvent = NXNetworkEventError;
  test->listener = [NXNetworkListener listenerOnPort:PORT];
  test->client = [NXNetworkConnection connectionToHost:@"localhost" port:PORT];
  test->refused = [NXNetworkConnection connectionToHost:@"127.0.0.1" port:REFUSED_PORT];
  test_assert(test->listener != nil && [test->listener port] == PORT);
  test_assert(test->client != nil && [test->client port] == PORT);
  test_assert(strcmp([[test->client host] cStr], "localhost") == 0);
  test_assert(![test->client isAttached] && ![test->client isConnected]);

  // A target needs a method which takes one object; nil is none
  test_assert(![test->client setTarget:test selector:@selector(event)]);
  test_assert(![test->listener setTarget:test selector:@selector(event)]);
  test_assert([test->client setTarget:nil selector:NULL]);
  test_assert([test->listener setTarget:test selector:@selector(accepted:)]);
  test_assert([test->client setTarget:test selector:@selector(clientChanged:)]);
  test_assert([test->refused setTarget:test selector:@selector(refusedChanged:)]);

  // Attached before it runs, so each starts as it does; a Pico's radio has to
  // be on
#if defined(SYSTEM_NAME_PICO)
  test_assert([NXNetworkInterface defaultInterface] != nil);
#endif
  NXApplication *application = [NXApplication sharedApplication];
  [application setDelegate:test];
  test_assert([application attachEventSource:test->listener]);
#if !defined(SYSTEM_NAME_PICO)
  test_assert([application attachEventSource:test->client]);
  test_assert([application attachEventSource:test->refused]);
#endif
  test_assert([application run] == 0);
  [application detachEventSource:test->listener];
  [application detachEventSource:test->refused];
  [application detachEventSource:[NXNetworkResolver sharedResolver]];
  test_assert(![test->listener isAttached] && ![test->refused isAttached]);
  [application setDelegate:nil];

#if !defined(SYSTEM_NAME_PICO)
  // The client: connected, then what was replied, then closed, last
  test_assert(test->count >= 3);
  test_assert(test->events[0] == NXNetworkEventConnected);
  for (int i = 1; i < test->count - 1; i++) {
    test_assert(test->events[i] == NXNetworkEventReadable);
  }
  test_assert(test->events[test->count - 1] == NXNetworkEventClosed);
  test_assert(test->replyLength == 4 && memcmp(test->reply, "pong", 4) == 0);
  test_assert(![test->client isAttached] && ![test->client isConnected]);

  // The one accepted, from the loopback address, and the one refused
  test_assert(test->server != nil);
  test_assert(strcmp([[test->server host] cStr], "127.0.0.1") == 0);
  test_assert(test->requestLength == 4);
  test_assert(test->refusedEvent == NXNetworkEventNotConnected);
  test_assert(![test->refused isConnected]);
#endif
  [test->server release];
  [pool release];
  hw_exit();
}
