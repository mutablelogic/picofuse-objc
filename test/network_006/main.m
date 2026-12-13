// NXNetworkConnection's timeout: 0, picofuse's default, until it's set, and never
// negative; then a connection to a documentation address, which doesn't answer, with
// 300 ms, is NotConnected well before picofuse's default 30 seconds. Where there's no
// route to it, as on a Pico which hasn't joined a network, it can't start, and
// attaching it fails instead.
#include <Network/Network.h>
#include <picofuse/hw.h>
#include <test/test.h>

#define TIMEOUT (300 * NXMillisecond)
#define WAIT (5 * NXSecond) // well under picofuse's default
// TEST-NET-1 (RFC 5737), for documentation, which no network serves, so it's
// dropped, not refused, as it usually is: if it's refused, it ends before the
// timeout, which is then shown but not tested
#define BLACKHOLE @"192.0.2.1"

@interface Test : NXObject <NXApplicationDelegate> {
@public
  NXNetworkConnection *connection;
  NXDuration started;
  NXDuration elapsed;
  NXNetworkEventType type;
  BOOL attached;
}
@end

@implementation Test

- (void)changed:(NXNetworkEvent *)event {
  @synchronized(self) {
    elapsed = NXDurationTimestamp() - started;
    type = [event type];
  }
  sys_printf("[network_006] %s after %u ms\n", [[event description] cStr],
             NXDurationMilliseconds(elapsed));
  [[NXApplication sharedApplication] terminateWithStatus:0];
}

- (void)timeout:(NXTimer *)timer {
  (void)timer;
  [[NXApplication sharedApplication] terminateWithStatus:2];
}

- (void)applicationDidStart:(NXApplication *)application watchdogReset:(BOOL)reset {
  (void)reset;
  @synchronized(self) {
    started = NXDurationTimestamp();
  }
  attached = [application attachEventSource:connection];
  if (!attached) {
    sys_printf("[network_006] no route to %s\n", [BLACKHOLE cStr]);
    [application terminateWithStatus:0];
    return;
  }
  test_assert([[NXTimer timerWithInterval:WAIT
                                  repeats:NO
                                   target:self
                                 selector:@selector(timeout:)] schedule]);
}

@end

test_main(0) {
  // The hardware, which starts the radio, as NXApplicationMain() would
  hw_init();
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];

  Test *test = [[Test new] autorelease];
  test->connection = [NXNetworkConnection connectionToHost:BLACKHOLE port:80];
  test->type = NXNetworkEventError;
  test_assert(test->connection != nil);

  // 0 until it's set, and never negative
  test_assert([test->connection timeout] == 0);
  test_assert(![test->connection setTimeout:-1]);
  test_assert([test->connection timeout] == 0);
  test_assert([test->connection setTimeout:TIMEOUT]);
  test_assert([test->connection timeout] == TIMEOUT);
  test_assert([test->connection setTarget:test selector:@selector(changed:)]);

  NXApplication *application = [NXApplication sharedApplication];
  [application setDelegate:test];
  test_assert([application run] == 0);
  [application detachEventSource:test->connection];
  [application setDelegate:nil];

  // Not connected, well before picofuse's default
  if (test->attached) {
    test_assert(test->type == NXNetworkEventNotConnected);
    test_assert(test->elapsed < WAIT);
  }
  [pool release];
  hw_exit();
}
