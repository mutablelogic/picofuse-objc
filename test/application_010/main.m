// NXApplication's polls, as picofuse's run loop polls on every worker: a framework's
// poll function, added with NXApplicationAddPoll(), runs only on the main worker,
// however many workers there are, as HID and the hardware are polled on all of them.
#include "../../src/Application/NXApplication+Private.h"
#include <Application/Application.h>
#include <test/test.h>

#define POLLS 40 // on the main worker, every few ms, before it stops

static sys_atomic_t polls;     // on the main worker
static sys_atomic_t elsewhere; // off it

static void on_poll(void) {
  if (!sys_runloop_main()) {
    sys_atomic_inc(&elsewhere);
    return;
  }
  if (sys_atomic_inc(&polls) == POLLS) {
    [[NXApplication sharedApplication] terminateWithStatus:2];
  }
}

@interface Controller : NXObject <NXApplicationDelegate>
@end

@implementation Controller
- (void)applicationDidStart:(NXApplication *)application {
  (void)application;
}
@end

test_main(0) {
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  sys_atomic_init(&polls, 0);
  sys_atomic_init(&elsewhere, 0);
  test_assert(NXApplicationAddPoll(on_poll));
  test_assert(NXApplicationAddPoll(on_poll)); // once, however often it's added

  NXApplication *application = [NXApplication sharedApplication];
  Controller *controller = [[Controller alloc] init];
  [application setDelegate:controller];
  [application setWorkers:0]; // on every core
  test_assert([application run] == 2);
  sys_printf("[application_010] %u cores: %u polls on the main worker, %u elsewhere\n",
             (unsigned)sys_thread_numcores(), (unsigned)sys_atomic_get(&polls),
             (unsigned)sys_atomic_get(&elsewhere));
  test_assert(sys_atomic_get(&polls) >= POLLS);
  test_assert(sys_atomic_get(&elsewhere) == 0);

  [application setDelegate:nil];
  [controller release];
  [pool release];
}
