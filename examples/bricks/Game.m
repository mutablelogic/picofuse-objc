#include "Game.h"

#define TICK_MS 5       // how often the ball's moved, by the time since it last was
#define MAX_MS 100      // the most time a move is for
#define REST_MS 2000    // how long the ball stays where it's let go
#define BUILD_MS 2000   // how long the display stays empty before the wall's built again
#define CURSOR 6        // a mouse's pointer, where it hovers
#define SPEED 0.0006f   // the ball's speed: the display's height every 1.7 seconds
#define PAPER_SPEED 0.25f // and on e-paper, slower, as it changes three times a second
#define TONE_MS 40      // how long a brick's tone sounds for

// Each row's tone as one of its bricks breaks, from the top row down: A, G, E, D and C
static const uint32_t tones[] = {1760, 1568, 1319, 1175, 1047};

// A tune as the wall's built again: each note's frequency and how long it's held, in
// milliseconds, each with a short gap after it. C, E, G, C and G, and then C held.
#define NOTE_GAP_MS 20
static const struct {
  uint32_t frequency;
  uint32_t ms;
} tune[] = {{523, 90}, {659, 90}, {784, 90}, {1047, 140}, {784, 90}, {1047, 300}};
#define TUNE_NOTES (sizeof(tune) / sizeof(tune[0]))

@interface Game ()
- (void)setUpForSize:(NXSize)size;
- (void)hoverAt:(NXPoint)point;
- (void)dragTo:(NXPoint)point ended:(BOOL)ended;
- (void)nudgeAcross:(int)across down:(int)down;
@end

@implementation Game

- (void)dealloc {
  [_light release];
  [_buzzer release];
  [_display release];
  [_ball release];
  [_wall release];
  [_colors release];
  [_background release];
  [_foreground release];
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// STARTING

- (void)applicationDidStart:(NXApplication *)application {
  // The display it's built for (see host.json, presto.json...), and NXDeviceManager's logged what to
  // check if there isn't one
  _display = [[[application deviceManager] display] retain];
  if (_display == nil || ![application attachDisplay:_display]) {
    [application terminateWithStatus:1];
    return;
  }

  // The input of every device, such as the display's keyboard and mouse, touchscreen
  // or buttons, or a Linux input device, and the display's own LED and buzzer
  [[application deviceManager] setTarget:self selector:@selector(input:)];
  if ([_display respondsToSelector:@selector(light)]) {
    _light = [[(id)_display light] retain];
  }
  if ([_display respondsToSelector:@selector(buzzer)]) {
    _buzzer = [[(id)_display buzzer] retain];
  }
  [self setUpForSize:[_display size]];
  [_display setDelegate:self];
  _moved = sys_timestamp_ms();
  _note = TUNE_NOTES; // no tune until the wall's built again
  NXLog(@"Breaking bricks on %ux%u, until it's interrupted", [_display size].width,
        [_display size].height);
  [[NXTimer timerWithInterval:TICK_MS * NXMillisecond
                      repeats:YES
                       target:self
                     selector:@selector(tick:)] schedule];
}

// The wall, the ball and the colors, sized for the display: the ball's a twentieth
// of the display's shorter side, and the bricks are three balls wide, in five rows
// filling the top third
- (void)setUpForSize:(NXSize)size {
  uint16_t shorter = size.width < size.height ? size.width : size.height;
  uint16_t ball = shorter / 20 < 4 ? 4 : shorter / 20;
  uint16_t gap = ball / 6 < 1 ? 1 : ball / 6;
  NXRect frame = NXMakeRect((int16_t)ball, (int16_t)ball, (uint16_t)(size.width - 2 * ball),
                            (uint16_t)(size.height / 3));
  _wall = [[Wall alloc] initWithFrame:frame brickWidth:(uint16_t)(ball * 3) gap:gap];

  BOOL paper = [_display isEPaper];
  float speed = SPEED * size.height * (paper ? PAPER_SPEED : 1.0f);
  _ball = [[Ball alloc] initWithSize:ball speed:speed within:size];

  // Black on white on e-paper, which its fast partial refreshes draw as they are
  if (paper) {
    _background = [[NXColor whiteColor] retain];
    _foreground = [[NXColor blackColor] retain];
    _colors = [[NXArray arrayWithObjects:_foreground, nil] retain];
  } else {
    _background = [[NXColor colorWithHex:@"#102030"] retain];
    _foreground = [[NXColor whiteColor] retain];
    _colors = [[NXArray arrayWithObjects:[NXColor colorWithHex:@"#E04040"],
                                         [NXColor colorWithHex:@"#F08030"],
                                         [NXColor colorWithHex:@"#F0D040"],
                                         [NXColor colorWithHex:@"#40C060"],
                                         [NXColor colorWithHex:@"#4080F0"], nil] retain];
  }
}

///////////////////////////////////////////////////////////////////////////////
// PLAYING

// Moves the ball for the time since it last was, a pixel at most at a time, so it
// can't pass through a brick: across and then down, turning it back from the edges,
// and from a brick it hits, which breaks. Where the ball was and is, and the bricks
// which broke, are drawn again. It's moved, dragged and drawn on any of the workers,
// so the game's changed and read under its lock, and drawn again outside it.
- (void)tick:(NXTimer *)timer {
  (void)timer;
  NXSize size = [_display size];
  NXRect was, is, broken[4];
  size_t breaks = 0;
  uint8_t row = 0;
  BOOL rebuilt = NO;
  @synchronized(self) {
    uint64_t now = sys_timestamp_ms();
    float ms = (float)(now - _moved > MAX_MS ? MAX_MS : now - _moved);
    _moved = now;
    if (_build != 0 && now >= _build) {
      [_wall build];
      _build = 0;
      rebuilt = YES;
      _note = 0;
      _noteAt = now;
    }
    if (_note < TUNE_NOTES && now >= _noteAt) {
      [_buzzer toneWithFrequency:tune[_note].frequency
                        duration:tune[_note].ms * NXMillisecond];
      _noteAt = now + tune[_note].ms + NOTE_GAP_MS;
      _note++;
    }
    if (_held || now < _rest) {
      ms = 0; // it's being dragged, or resting where it was let go
    }
    was = [_ball frame];
    float pixels = [_ball pixelsPerMillisecond] * ms;
    int steps = (int)pixels + 1;
    for (int step = 0; step < steps && ms > 0; step++) {
      float part = ms / (float)steps;
      [_ball moveAcross:part];
      [_ball keepAcrossWithin:size];
      if (breaks < 4 && [_wall breakBrickIn:[_ball frame] frame:&broken[breaks] row:&row]) {
        breaks++;
        [_ball moveAcross:-part];
        [_ball turnAcross];
      }
      [_ball moveDown:part];
      [_ball keepDownWithin:size];
      if (breaks < 4 && [_wall breakBrickIn:[_ball frame] frame:&broken[breaks] row:&row]) {
        breaks++;
        [_ball moveDown:-part];
        [_ball turnDown];
      }
    }
    is = [_ball frame];
    if (breaks > 0 && [_wall count] == 0) {
      _build = now + BUILD_MS; // all gone, so it's built again in a while
    }
  }

  if (rebuilt) {
    [_display setNeedsDisplay];
  }
  for (size_t i = 0; i < breaks; i++) {
    [_display setNeedsDisplayInRect:broken[i]];
  }
  if (breaks > 0 && _light != nil) {
    [_light setColor:[[_colors objectAtIndex:row % [_colors count]] colorWithOpacity:0.25f]];
  }
  if (breaks > 0) {
    [_buzzer toneWithFrequency:tones[row % (sizeof(tones) / sizeof(tones[0]))]
                      duration:TONE_MS * NXMillisecond];
  }
  if (is.origin.x != was.origin.x || is.origin.y != was.origin.y) {
    [_display setNeedsDisplayInRect:was];
    [_display setNeedsDisplayInRect:is];
  }
}

///////////////////////////////////////////////////////////////////////////////
// DRAWING

- (void)display:(NXDisplay *)display drawRect:(NXRect)rect inContext:(NXGraphicsContext *)context {
  (void)display;
  @synchronized(self) {
    [context fillRect:rect withColor:_background];
    [_wall drawRect:rect inContext:context colors:_colors];
    FillRectIn(context, [_ball frame], rect, _foreground);
    if (_hovering) {
      FillRectIn(context, _cursor, rect, _foreground);
    }
  }
}

///////////////////////////////////////////////////////////////////////////////
// INPUT

// A click or drag puts the ball under the pointer, where it stays while the button's
// held, and for a while after. A mouse's pointer is shown where it hovers. The arrow
// keys nudge the ball a ball's width, from any device, and again as they repeat, as do
// a game's A and X up and B and Y down, such as a Display Pack's buttons, but not a
// keyboard's letters. Escape quits.
- (void)input:(NXInputEvent *)event {
  if ([event eventKind] == NXInputEventKindKey) {
    NXKeyEvent *key = (NXKeyEvent *)event;
    if (![key isPressed]) {
      return;
    }
    BOOL joystick = [event deviceKind] == NXInputDeviceKindJoystick;
    switch ([key keycode]) {
    case KEYCODE_ESC:
      [[NXApplication sharedApplication] terminateWithStatus:0];
      break;
    case KEYCODE_LEFT:
      [self nudgeAcross:-1 down:0];
      break;
    case KEYCODE_RIGHT:
      [self nudgeAcross:1 down:0];
      break;
    case KEYCODE_UP:
      [self nudgeAcross:0 down:-1];
      break;
    case KEYCODE_DOWN:
      [self nudgeAcross:0 down:1];
      break;
    case KEYCODE_A:
    case KEYCODE_X:
      if (joystick) {
        [self nudgeAcross:0 down:-1];
      }
      break;
    case KEYCODE_B:
    case KEYCODE_Y:
      if (joystick) {
        [self nudgeAcross:0 down:1];
      }
      break;
    }
    return;
  }
  if ([event eventKind] != NXInputEventKindMove) {
    return;
  }
  NXMoveEvent *move = (NXMoveEvent *)event;
  if ([move phase] == NXMovePhaseHover) {
    [self hoverAt:[move point]];
  } else if ([move slot] == 0) {
    // Dragged by the first finger, or a mouse, which is slot 0: a second finger's
    // ignored, so lifting it doesn't let go
    [self dragTo:[move point] ended:[move phase] == NXMovePhaseEnded];
  }
}

- (void)hoverAt:(NXPoint)point {
  NXRect was, is;
  BOOL hovered;
  @synchronized(self) {
    was = _cursor;
    hovered = _hovering;
    _cursor = NXMakeRect((int16_t)(point.x - CURSOR / 2), (int16_t)(point.y - CURSOR / 2),
                         CURSOR, CURSOR);
    _hovering = YES;
    is = _cursor;
  }
  if (hovered) {
    [_display setNeedsDisplayInRect:was];
  }
  [_display setNeedsDisplayInRect:is];
}

- (void)dragTo:(NXPoint)point ended:(BOOL)ended {
  NXRect was, is;
  @synchronized(self) {
    _held = !ended;
    if (ended) {
      _rest = sys_timestamp_ms() + REST_MS;
    }
    was = [_ball frame];
    [_ball centerAt:point within:[_display size]];
    is = [_ball frame];
  }
  [_display setNeedsDisplayInRect:was];
  [_display setNeedsDisplayInRect:is];
}

// Moves the ball a ball's width, as if it were dragged there and let go. Its middle's
// rounded up, as the ball centers itself on a half pixel.
- (void)nudgeAcross:(int)across down:(int)down {
  NXRect was, is;
  @synchronized(self) {
    was = [_ball frame];
    int16_t x = (int16_t)(was.origin.x + (was.size.width + 1) / 2 + across * was.size.width);
    int16_t y = (int16_t)(was.origin.y + (was.size.height + 1) / 2 + down * was.size.height);
    [_ball centerAt:NXMakePoint(x, y) within:[_display size]];
    _rest = sys_timestamp_ms() + REST_MS;
    is = [_ball frame];
  }
  [_display setNeedsDisplayInRect:was];
  [_display setNeedsDisplayInRect:is];
}

///////////////////////////////////////////////////////////////////////////////
// STOPPING

// Its LED off, rather than however it was
- (void)applicationWillTerminate:(NXApplication *)application signal:(int)signal {
  (void)application;
  (void)signal;
  [_light clear];
}

@end
