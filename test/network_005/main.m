// NXNetworkConnection and NXNetworkListener: arguments and targets; then, attached
// before the application runs, a listener, a connection to it by name, which attaches
// the resolver, and one to a port nothing listens on. The connection's Connected, then
// Readable for the reply, which it reads a byte at a time, partly from a timer, then
// Closed once the listener's end closes and it's read it all; the accepted one's
// Readable for the request; the other's NotConnected. Once it runs: one detached while
// it's looked up, and attached again, connects once; one closed while it's looked up
// is sent nothing; and one to a name which isn't there is NotConnected, whose target
// detaches the resolver from within the resolver's message. Each without the run loop
// waiting. A Pico's network has no loopback, so there only the arguments, and that the
// listener listens once the radio's on, are tested.
#include <Network/Network.h>
#include <picofuse/hw.h>
#include <string.h>
#include <test/test.h>

#define WAIT_MS 10000
#define PORT 18085
#define OTHER_PORT 18086
#define REFUSED_PORT 1
#define DRAIN_MS 20
#define EVENTS 16

@interface Test : NXObject <NXApplicationDelegate> {
@public
  NXNetworkListener *listener;
  NXNetworkConnection *client;
  NXNetworkConnection *refused;
  NXNetworkConnection *server;
  NXNetworkListener *other;       // accepts, and closes, restarted's
  NXNetworkConnection *restarted; // detached while it's looked up, then attached again
  NXNetworkConnection *closed;    // closed while it's looked up
  NXNetworkConnection *invalid;   // to a name which isn't there
  int restartedConnected;
  int closedEvents;
  NXNetworkEventType invalidEvent;
  BOOL clientClosed;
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
    done = clientClosed && refusedEvent == NXNetworkEventNotConnected &&
           restartedConnected > 0 && invalidEvent == NXNetworkEventNotConnected;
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
    // A byte, leaving the rest for the timer, so Closed waits for it
    @synchronized(self) {
      replyLength += [client readBytes:reply + replyLength length:1];
    }
    break;
  case NXNetworkEventClosed:
    @synchronized(self) {
      // Nothing's left: the read which took the last byte may not have returned
      test_assert([client peek] == NXStreamEnd && replyLength >= 3);
      clientClosed = YES;
    }
    [[NXApplication sharedApplication] detachEventSource:client];
    [client close];
    break;
  default:
    break;
  }
  [self finishIfDone];
}

// The rest of the reply, a byte at a time: the last read has Closed sent
- (void)drain:(NXTimer *)timer {
  (void)timer;
  @synchronized(self) {
    if (!clientClosed && replyLength < sizeof(reply) - 1) {
      replyLength += [client readBytes:reply + replyLength length:1];
    }
  }
}

- (void)acceptedOther:(NXNetworkEvent *)event {
  test_assert([event source] == other && [event connection] != nil);
  [[event connection] close];
}

- (void)restartedChanged:(NXNetworkEvent *)event {
  test_assert([event source] == restarted);
  sys_printf("[network_005] restarted %s\n", [[event description] cStr]);
  if ([event type] == NXNetworkEventConnected) {
    @synchronized(self) {
      restartedConnected++;
    }
    [[NXApplication sharedApplication] detachEventSource:restarted];
    [restarted close];
  }
  [self finishIfDone];
}

- (void)closedChanged:(NXNetworkEvent *)event {
  sys_printf("[network_005] closed %s\n", [[event description] cStr]);
  @synchronized(self) {
    closedEvents++;
  }
}

// The resolver's sending its result, which this is sent from: detaching it returns
- (void)invalidChanged:(NXNetworkEvent *)event {
  test_assert([event source] == invalid);
  sys_printf("[network_005] %s\n", [[event description] cStr]);
  [[NXApplication sharedApplication]
      detachEventSource:[NXNetworkResolver sharedResolver]];
  @synchronized(self) {
    invalidEvent = [event type];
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
  test_assert([[NXTimer timerWithInterval:DRAIN_MS * NXMillisecond
                                  repeats:YES
                                   target:self
                                 selector:@selector(drain:)] schedule]);

  // Detached while it's looked up, it starts again when it's attached again
  test_assert([application attachEventSource:other]);
  test_assert([application attachEventSource:restarted]);
  [application detachEventSource:restarted];
  test_assert([application attachEventSource:restarted]);

  // Closed while it's looked up, it's sent nothing, and can't start again
  test_assert([application attachEventSource:closed]);
  [closed close];
  [application detachEventSource:closed];
  test_assert(![application attachEventSource:closed]);

  // Not there, wherever there's a network or not
  test_assert([application attachEventSource:invalid]);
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
  test->invalidEvent = NXNetworkEventError;
  test->other = [NXNetworkListener listenerOnPort:OTHER_PORT];
  test->restarted = [NXNetworkConnection connectionToHost:@"localhost" port:OTHER_PORT];
  test->closed = [NXNetworkConnection connectionToHost:@"localhost" port:OTHER_PORT];
  test->invalid = [NXNetworkConnection connectionToHost:@"picofuse-test.invalid" port:80];
  test_assert([test->other setTarget:test selector:@selector(acceptedOther:)]);
  test_assert([test->restarted setTarget:test selector:@selector(restartedChanged:)]);
  test_assert([test->closed setTarget:test selector:@selector(closedChanged:)]);
  test_assert([test->invalid setTarget:test selector:@selector(invalidChanged:)]);

  // Attached before it runs, so each starts as it does; a Pico's radio has to be on,
  // and a board without one can't listen
#if defined(SYSTEM_NAME_PICO)
  if ([NXNetworkInterface defaultInterface] == nil) {
    sys_printf("[network_005] no radio\n");
    [pool release];
    hw_exit();
    return;
  }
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
  [application detachEventSource:test->other];
  [application detachEventSource:test->invalid];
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

  // Started again once, closed early with nothing sent, and a name not there
  test_assert(test->restartedConnected == 1);
  test_assert(test->closedEvents == 0);
  test_assert(test->invalidEvent == NXNetworkEventNotConnected);
#endif
  [test->server release];
  [pool release];
  hw_exit();
}
