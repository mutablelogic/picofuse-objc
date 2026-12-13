#include "Slideshow.h"

#define CARD @"sd"     // the card's volume
#define FOLDER @"/sd" // where the JPEGs are: the top of the card
#define TICK_MS 1000  // how often the card's looked at
#define SHOW_MS 8000  // how long each JPEG's shown for
#define TONE_MS 80    // how long a card's tone sounds for, high as it goes in, low out
#define TONE_IN 1568  // G
#define TONE_OUT 784  // and an octave lower

@interface Slideshow ()
- (NXArray *)photos;
- (void)show:(NXString *)path;
- (void)step:(int)by;
@end

@implementation Slideshow

- (void)dealloc {
  [_display release];
  [_buzzer release];
  [_files release];
  [_card release];
  [_path release];
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// STARTING

- (void)applicationDidStart:(NXApplication *)application {
  // The display it's built for (see host.json and presto.json), and NXDeviceManager's
  // logged what to check if there isn't one
  _display = [[[application deviceManager] display] retain];
  _files = [[application fileManager] retain];
  if (_display == nil || _files == nil || ![application attachDisplay:_display]) {
    [application terminateWithStatus:1];
    return;
  }
  [[application deviceManager] setTarget:self selector:@selector(input:)];
  [_display setDelegate:self];
  if ([_display respondsToSelector:@selector(buzzer)]) {
    _buzzer = [[(id)_display buzzer] retain];
  }
  _card = [[_files volumeNamed:CARD] retain];
  [self step:0];
  [[NXTimer timerWithInterval:TICK_MS * NXMillisecond
                      repeats:YES
                       target:self
                     selector:@selector(tick:)] schedule];
}

///////////////////////////////////////////////////////////////////////////////
// THE JPEGS

// The paths of the JPEGs at the top of the card, in the order of their names, which is
// empty if there's no card. Names starting with a dot are skipped, such as the "._"
// files a Mac leaves.
- (NXArray *)photos {
  NXArray *photos = [NXArray array];
  for (NXFileInfo *info in [_files contentsOfDirectoryAtPath:FOLDER]) {
    NXString *name = [info name];
    if ([info isDirectory] || [name hasPrefix:@"."]) {
      continue;
    }
    if ([name hasSuffix:@".jpg"] || [name hasSuffix:@".JPG"] || [name hasSuffix:@".jpeg"] ||
        [name hasSuffix:@".JPEG"]) {
      [photos appendObject:[info path]];
    }
  }
  [photos sortUsingSelector:@selector(compare:)];
  return photos;
}

// Shows a JPEG, or nothing, if it isn't the one shown already
- (void)show:(NXString *)path {
  _shown = sys_timestamp_ms();
  if (path == _path || [path isEqual:_path]) {
    return;
  }
  [_path release];
  _path = [path retain];
  _drawn = NO; // its time starts once it's drawn
  if (path != nil) {
    NXLog(@"%@", path);
  } else {
    NXLog(@"No JPEGs in %@", FOLDER);
  }
  [_display setNeedsDisplay];
}

// Moves on, or back, from the JPEG shown, or shows the first if it's gone, as when the
// card's swapped. One at a time, as the timer and input can be on different workers.
- (void)step:(int)by {
  @synchronized(self) {
    NXArray *photos = [self photos];
    size_t count = [photos count];
    if (count == 0) {
      [self show:nil];
      return;
    }
    size_t index = _path == nil ? NXNotFound : [photos indexOfObject:_path];
    if (index == NXNotFound) {
      index = 0;
    } else {
      index = (index + (size_t)(by % (int)count + (int)count)) % count;
    }
    [self show:[photos objectAtIndex:index]];
  }
}

// Looks at the card, and moves on once a JPEG's been shown for long enough. Another
// card, even with the same names on it, starts again from its first, with a tone, high
// as it goes in, and low as it comes out, where the display has a buzzer. One at a
// time, as a busy run loop can send its firings on two workers at once.
- (void)tick:(NXTimer *)timer {
  (void)timer;
  @synchronized(self) {
    NXVolume *card = [_files volumeNamed:CARD];
    if (card != _card) {
      [_buzzer toneWithFrequency:card != nil ? TONE_IN : TONE_OUT
                        duration:TONE_MS * NXMillisecond];
      [_card release];
      _card = [card retain];
      [_path release];
      _path = nil;
      [self step:0];
      [_display setNeedsDisplay]; // even with no JPEGs, as there were before
    } else if (_drawn && sys_timestamp_ms() - _shown >= SHOW_MS) {
      [self step:1];
    } else if (_path == nil || ![[self photos] containsObject:_path]) {
      [self step:0];
    }
  }
}

///////////////////////////////////////////////////////////////////////////////
// INPUT

// A tap or a click on the right half moves on, and on the left half back, as do the
// arrow keys, and the space bar moves on. Escape quits.
- (void)input:(NXInputEvent *)event {
  if ([event eventKind] == NXInputEventKindKey) {
    NXKeyEvent *key = (NXKeyEvent *)event;
    if (![key isPressed]) {
      return;
    }
    switch ([key keycode]) {
    case KEYCODE_ESC:
      [[NXApplication sharedApplication] terminateWithStatus:0];
      break;
    case KEYCODE_RIGHT:
    case KEYCODE_SPACE:
      [self step:1];
      break;
    case KEYCODE_LEFT:
      [self step:-1];
      break;
    }
    return;
  }
  if ([event eventKind] == NXInputEventKindMove) {
    NXMoveEvent *move = (NXMoveEvent *)event;
    if ([move phase] == NXMovePhaseEnded && [move slot] == 0) {
      [self step:[move point].x < [_display size].width / 2 ? -1 : 1];
    }
  }
}

///////////////////////////////////////////////////////////////////////////////
// DRAWING

// The JPEG, fitted and centered on black, or dark gray if there isn't one, or it can't
// be read
- (void)display:(NXDisplay *)display
       drawRect:(NXRect)rect
      inContext:(NXGraphicsContext *)context {
  (void)rect;
  NXSize size = [display size];

  // The path, kept while it's drawn, as the timer or input can move on meanwhile
  NXString *path;
  @synchronized(self) {
    path = [[_path retain] autorelease];
  }
  NXStream *stream = path == nil ? nil : [_files openFileAtPath:path mode:NXFileModeRead];
  BOOL drawn = stream != nil && [context drawJPEGFromStream:stream
                                                    inRect:NXMakeRect(0, 0, size.width,
                                                                      size.height)
                                                background:[NXColor blackColor]];
  [stream close];
  if (!drawn) {
    if (path != nil) {
      NXLog(@"%@ can't be read: it may be progressive, or not a JPEG", path);
    }
    [context fillWithColor:[NXColor colorWithHex:@"#202020"]];
  }

  // It's shown for long enough from when it's drawn, however long that took, unless
  // another's been chosen meanwhile, whose own drawing starts its time
  @synchronized(self) {
    if (path == _path) {
      _shown = sys_timestamp_ms();
      _drawn = YES;
    }
  }
}

@end
