// SDLWindow, hidden, where there's SDL: keys, with Shift, and the left mouse button
// pressed, dragged and released, pushed onto SDL's queue, are NXKeyEvents and
// NXMoveEvents for its target, with a hover after, and quitting terminates the
// application with status 0. Then its target changed on its first key, while its next
// key and a quit are queued: the next key goes to the new target, and the quit still
// quits. Where there's no SDL, as on a Pico, it's only a window which can't be made.
#include <Devices/Devices.h>
#include <test/test.h>
#if !defined(SYSTEM_NAME_PICO)
#include <SDL3/SDL.h>
#endif

@interface Listener : NXObject <NXApplicationDelegate> {
@public
  NXArray *events;
  SDLWindow *window;
}
@end

@implementation Listener

- (id)init {
  self = [super init];
  events = [NXArray new];
  return self;
}

- (void)dealloc {
  [events release];
  [super dealloc];
}

- (void)event {
}

- (void)input:(NXInputEvent *)event {
  test_assert([event source] == window);
  @synchronized(self) {
    [events appendObject:event];
  }
}

#if !defined(SYSTEM_NAME_PICO)
static void push(SDL_Event event) {
  test_assert(SDL_PushEvent(&event));
}

static void key(Uint32 type, SDL_Scancode scancode) {
  SDL_Event event = {.type = type};
  event.key.scancode = scancode;
  event.key.down = type == SDL_EVENT_KEY_DOWN;
  push(event);
}

static void button(Uint32 type, float x, float y) {
  SDL_Event event = {.type = type};
  event.button.button = SDL_BUTTON_LEFT;
  event.button.down = type == SDL_EVENT_MOUSE_BUTTON_DOWN;
  event.button.x = x;
  event.button.y = y;
  push(event);
}

- (void)applicationDidStart:(NXApplication *)application watchdogReset:(BOOL)reset {
  (void)application;
  (void)reset;
  SDL_PumpEvents();
  SDL_FlushEvents(SDL_EVENT_FIRST, SDL_EVENT_LAST); // the window's own
  key(SDL_EVENT_KEY_DOWN, SDL_SCANCODE_LSHIFT);
  key(SDL_EVENT_KEY_DOWN, SDL_SCANCODE_A);
  key(SDL_EVENT_KEY_UP, SDL_SCANCODE_A);
  key(SDL_EVENT_KEY_UP, SDL_SCANCODE_LSHIFT);
  button(SDL_EVENT_MOUSE_BUTTON_DOWN, 3, 4);
  SDL_Event motion = {.type = SDL_EVENT_MOUSE_MOTION};
  motion.motion.state = SDL_BUTTON_LMASK;
  motion.motion.x = 5;
  motion.motion.y = 6;
  push(motion);
  button(SDL_EVENT_MOUSE_BUTTON_UP, 5, 6);
  SDL_Event hover = {.type = SDL_EVENT_MOUSE_MOTION};
  hover.motion.x = 7;
  hover.motion.y = 8;
  push(hover); // with nothing pressed
  SDL_Event quit = {.type = SDL_EVENT_QUIT};
  push(quit);
}
#endif

@end

// Changes the window's target to another on the first key, while more are queued
@interface Changer : NXObject <NXApplicationDelegate> {
@public
  SDLWindow *window;
  Changer *other;
  int keys;
}
@end

@implementation Changer

- (void)input:(NXInputEvent *)event {
  test_assert([event source] == window);
  if ([event isKindOfClass:[NXKeyEvent class]] && [(NXKeyEvent *)event isPressed] &&
      keys++ == 0 && other != nil) {
    test_assert([window setTarget:other selector:@selector(input:)]);
  }
}

#if !defined(SYSTEM_NAME_PICO)
- (void)applicationDidStart:(NXApplication *)application watchdogReset:(BOOL)reset {
  (void)application;
  (void)reset;
  SDL_PumpEvents();
  SDL_FlushEvents(SDL_EVENT_FIRST, SDL_EVENT_LAST);
  key(SDL_EVENT_KEY_DOWN, SDL_SCANCODE_A);
  key(SDL_EVENT_KEY_DOWN, SDL_SCANCODE_B);
  SDL_Event quit = {.type = SDL_EVENT_QUIT};
  push(quit);
}
#endif

@end

test_main(0) {
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  SDLWindow *window = [[[SDLWindow alloc] initWithTitle:@"devices_002"
                                                   size:NXMakeSize(32, 32)
                                                 hidden:YES] autorelease];
  sys_printf("[devices_002] %s SDL\n", window != nil ? "with" : "without");
  if (window == nil) {
    test_assert([SDLWindow windowWithTitle:nil size:NXMakeSize(32, 32)] == nil);
    [pool release];
    return;
  }
  // There's one window at a time, and one with no size isn't made
  test_assert([SDLWindow windowWithTitle:nil size:NXMakeSize(32, 32)] == nil);

  // A target needs a method which takes one object; nil is none
  Listener *listener = [[Listener new] autorelease];
  listener->window = window;
  test_assert(![window setTarget:listener selector:@selector(event)]);
  test_assert(![window setTarget:listener selector:NULL]);
  test_assert([window setTarget:nil selector:NULL]);
  test_assert([window setTarget:listener selector:@selector(input:)]);

  NXApplication *application = [NXApplication sharedApplication];
  test_assert([application attachDisplay:window]);
  [application setDelegate:listener];
  test_assert([application run] == 0); // quitting

  // Shift and A, with A shifted, then the mouse
  NXArray *events = listener->events;
  sys_printf("[devices_002] %u events\n", (unsigned)[events count]);
  for (NXInputEvent *event in events) {
    sys_printf("[devices_002]   %s\n", [[event description] cStr]);
  }
  test_assert([events count] == 8);
  NXKeyEvent *shift = [events objectAtIndex:0];
  NXKeyEvent *a = [events objectAtIndex:1];
  NXKeyEvent *up = [events objectAtIndex:2];
  test_assert([shift isKindOfClass:[NXKeyEvent class]] && [shift keycode] == KEYCODE_LEFTSHIFT);
  test_assert([a keycode] == KEYCODE_A && [a isPressed] && ![a isRepeat]);
  test_assert([a eventKind] == NXInputEventKindKey && [a deviceKind] == NXInputDeviceKindKeyboard);
  test_assert(([a modifiers] & NXKeyModifierShift) != 0);
  test_assert([up keycode] == KEYCODE_A && [up isReleased] && ![up isPressed]);
  test_assert([[events objectAtIndex:3] isReleased]);
  test_assert(([[events objectAtIndex:3] modifiers] & NXKeyModifierShift) == 0);
  NXMoveEvent *began = [events objectAtIndex:4];
  NXMoveEvent *moved = [events objectAtIndex:5];
  NXMoveEvent *ended = [events objectAtIndex:6];
  NXMoveEvent *hovered = [events objectAtIndex:7];
  test_assert([hovered phase] == NXMovePhaseHover);
  test_assert([hovered point].x == 7 && [hovered point].y == 8);
  test_assert([began isKindOfClass:[NXMoveEvent class]] && [began phase] == NXMovePhaseBegan);
  test_assert([began eventKind] == NXInputEventKindMove);
  test_assert([began point].x == 3 && [began point].y == 4 && [began slot] == 0);
  test_assert([moved phase] == NXMovePhaseMoved && [moved point].x == 5 && [moved point].y == 6);
  test_assert([ended phase] == NXMovePhaseEnded);
  [application detachDisplay:window];

  // Its target changed on its first key: the second goes to the new one, and quitting
  // still quits
  Changer *first = [[Changer new] autorelease];
  Changer *second = [[Changer new] autorelease];
  first->window = second->window = window;
  first->other = second;
  test_assert([window setTarget:first selector:@selector(input:)]);
  test_assert([application attachDisplay:window]);
  [application setDelegate:first];
  test_assert([application run] == 0);
  sys_printf("[devices_002] %d keys for the first, %d for the second\n", first->keys,
             second->keys);
  test_assert(first->keys == 1 && second->keys == 1);
  [application detachDisplay:window];
  test_assert([window setTarget:nil selector:NULL]);
  [application setDelegate:nil];
  [pool release];
}
