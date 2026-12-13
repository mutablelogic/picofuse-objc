// A real connection, over Wi-Fi on a Pico: it joins the network named by WIFI_SSID,
// with WIFI_PASSWORD, from the build's environment, then connects to Cloudflare's
// web server by its name, which DHCP's DNS servers look up, asks it for a page's
// headers, and reads its reply, as it's Readable, until it's Closed. It skips on a
// Pico without WIFI_SSID or a radio, and elsewhere, without a route to the server.
#include "../../src/Application/NXApplication+Private.h"
#include <Network/Network.h>
#include <picofuse/hw.h>
#include <string.h>
#include <test/test.h>

#define HOST @"one.one.one.one"
#define PORT 80
#define REQUEST @"HEAD / HTTP/1.0\r\nHost: one.one.one.one\r\n\r\n"
#define CONNECT_TIMEOUT (5 * NXSecond)
#define WAIT (45 * NXSecond) // joining, looking up, connecting and the reply

@interface Test : NXObject <NXApplicationDelegate> {
@public
  NXNetworkConnection *connection;
  char reply[256];
  size_t length;
  BOOL joined, connected, closed, skipped;
}
@end

@implementation Test

- (void)skip:(const char *)why {
  sys_printf("[network_007] %s, skipping\n", why);
  @synchronized(self) {
    skipped = YES;
  }
  [[NXApplication sharedApplication] terminateWithStatus:0];
}

- (void)connect {
  test_assert([connection setTimeout:CONNECT_TIMEOUT]);
  test_assert([connection setTarget:self selector:@selector(changed:)]);
  test_assert([[NXApplication sharedApplication] attachEventSource:connection]);
}

// The Wi-Fi network's joined, or couldn't be
- (void)network:(NXNetworkEvent *)event {
  switch ([event type]) {
  case NXNetworkEventConnected:
    sys_printf("[network_007] joined the network\n");
    @synchronized(self) {
      joined = YES;
    }
    [self connect];
    break;
  case NXNetworkEventBadPassword:
  case NXNetworkEventNotFound:
  case NXNetworkEventError:
    sys_printf("[network_007] couldn't join the network\n");
    test_assert(NO); // the network's named, so it's there
    break;
  default:
    break;
  }
}

- (void)changed:(NXNetworkEvent *)event {
  test_assert([event source] == connection);
  sys_printf("[network_007] %s\n", [[event description] cStr]);
  switch ([event type]) {
  case NXNetworkEventConnected:
    @synchronized(self) {
      connected = YES;
    }
    test_assert([connection writeString:REQUEST] == [REQUEST length]);
    break;
  case NXNetworkEventNotConnected:
#if defined(SYSTEM_NAME_PICO)
    test_assert(NO); // it's joined a network
#else
    [self skip:"no route to the server"];
#endif
    break;
  case NXNetworkEventReadable:
    // Its start's kept, and the rest read too, as Closed comes once all of it is
    @synchronized(self) {
      char scratch[64];
      size_t n;
      do {
        n = length < sizeof(reply) - 1
                ? [connection readBytes:reply + length length:sizeof(reply) - 1 - length]
                : [connection readBytes:scratch length:sizeof(scratch)];
        length += n;
      } while (n > 0);
    }
    break;
  case NXNetworkEventClosed:
    @synchronized(self) {
      closed = YES;
    }
    [[NXApplication sharedApplication] detachEventSource:connection];
    [connection close];
    [[NXApplication sharedApplication] terminateWithStatus:0];
    break;
  default:
    break;
  }
}

- (void)timeout:(NXTimer *)timer {
  (void)timer;
  [[NXApplication sharedApplication] terminateWithStatus:2];
}

- (void)applicationDidStart:(NXApplication *)application watchdogReset:(BOOL)reset {
  (void)reset;
  test_assert([[NXTimer timerWithInterval:WAIT
                                  repeats:NO
                                   target:self
                                 selector:@selector(timeout:)] schedule]);
#if defined(SYSTEM_NAME_PICO)
#if defined(WIFI_SSID)
  NXNetworkInterface *wifi = [NXNetworkInterface defaultInterface];
  if (wifi == nil) {
    [self skip:"no radio"];
    return;
  }
  NXString *password = nil;
#if defined(WIFI_PASSWORD)
  password = @WIFI_PASSWORD;
#endif
  test_assert([wifi setTarget:self selector:@selector(network:)]);
  test_assert([application attachEventSource:wifi]);
  test_assert([wifi joinNetwork:[NXWirelessNetwork networkWithName:@WIFI_SSID]
                       password:password]);
#else
  [self skip:"no WIFI_SSID in the build's environment"];
#endif
#else
  (void)application;
  [self connect];
#endif
}

@end

test_main(0) {
  // The hardware, which starts the radio, as NXApplicationMain() would
  hw_init();
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];

  Test *test = [[Test new] autorelease];
  test->connection = [NXNetworkConnection connectionToHost:HOST port:PORT];
  test_assert(test->connection != nil);

  NXApplication *application = [NXApplication sharedApplication];
  [application setDelegate:test];
  [application setHardware:YES]; // polled, for Wi-Fi, as NXApplicationMain() would
  test_assert([application run] == 0);
  [application setHardware:NO];
  [application detachEventSource:test->connection];
  [application detachEventSource:[NXNetworkResolver sharedResolver]];
#if defined(SYSTEM_NAME_PICO)
  if ([NXNetworkInterface defaultInterface] != nil) {
    [application detachEventSource:[NXNetworkInterface defaultInterface]];
  }
#endif
  [application setDelegate:nil];

  // Connected, and the server's headers, all of them, before it closed
  if (!test->skipped) {
    test_assert(test->connected && test->closed);
    test->reply[test->length < sizeof(test->reply) ? test->length : sizeof(test->reply) - 1] =
        '\0';
    test_assert(strncmp(test->reply, "HTTP/1.", 7) == 0);
    char *end = strchr(test->reply, '\r');
    if (end != NULL) {
      *end = '\0';
    }
    sys_printf("[network_007] %s, %u bytes\n", test->reply, (unsigned)test->length);
  }
  [pool release];
  hw_exit();
}
