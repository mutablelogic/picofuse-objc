// Plays an 8-second MP3 which is built in, clip.mp3, through a Pimoroni Pico Audio Pack
// on a Pico, or the default sound output on a Mac or Linux, then quits. It prints each
// change, and where it is every second. Ctrl-C quits sooner.
#include <Devices/Devices.h>

#include "clip_mp3.h"

@interface Player : NXObject <NXApplicationDelegate> {
  NXAudioOutput *_output;
  NXAudioPlayer *_player;
}
@end

@implementation Player

static const char *names[] = {"stopped", "playing", "paused", "ended", "failed"};

// Each change, and once it's ended or failed, it quits
- (void)changed:(NXAudioPlayer *)player {
  NXAudioState state = [player state];
  NXLog(@"%s", names[state]);
  if (state == NXAudioEnded || state == NXAudioFailed) {
    [[NXApplication sharedApplication] terminateWithStatus:state == NXAudioEnded ? 0 : 1];
  }
}

- (void)tick:(NXTimer *)timer {
  (void)timer;
  NXLog(@"%u of %u ms", NXDurationMilliseconds([_player position]),
        NXDurationMilliseconds([_player duration]));
}

- (void)applicationDidStart:(NXApplication *)application {
#if defined(SYSTEM_NAME_PICO)
  _output = [[PimoroniAudioPack audioPack] retain];
#else
  _output = [[SDLAudio audio] retain];
#endif
  _player = [[NXAudioPlayer alloc] initWithOutput:_output];
  if (_player == nil) {
    NXLog(@"No sound output");
    [application terminateWithStatus:1];
    return;
  }
  [_player setTarget:self selector:@selector(changed:)];
  [_player playStream:[NXStream streamWithBytes:_clip_mp3 length:_clip_mp3_len]];
  [[NXTimer timerWithInterval:NXSecond repeats:YES target:self selector:@selector(tick:)]
      schedule];
}

// The player before its output, which goes once nothing plays through it
- (void)applicationWillTerminate:(NXApplication *)application signal:(int)signal {
  (void)application;
  (void)signal;
  [_player release];
  _player = nil;
  [_output release];
  _output = nil;
}

@end

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureSignals | NXApplicationFeatureStdioUSB,
                           [Player class]);
}
