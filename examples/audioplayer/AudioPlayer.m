#include "AudioPlayer.h"
#include "clip_mp3.h"

@implementation AudioPlayer

static const char *names[] = {"stopped", "playing", "paused", "ended", "failed"};

// The clip, from its start
- (BOOL)play {
  _plays++;
  NXLog(@"Play %u", _plays);
  return [_player playStream:[NXStream streamWithBytes:_clip_mp3 length:_clip_mp3_len]];
}

// Each change: once it's ended, it's played again, and if it fails, it quits
- (void)changed:(NXAudioPlayer *)player {
  NXAudioState state = [player state];
  NXLog(@"%s", names[state]);
  if (state == NXAudioEnded && ![self play]) {
    state = NXAudioFailed;
  }
  if (state == NXAudioFailed) {
    [[NXApplication sharedApplication] terminateWithStatus:1];
  }
}

- (void)tick:(NXTimer *)timer {
  (void)timer;
  NXLog(@"%u of %u ms", NXDurationMilliseconds([_player position]),
        NXDurationMilliseconds([_player duration]));
}

- (void)applicationDidStart:(NXApplication *)application {
  // The sound output the devices JSON describes
  _output = [[[application deviceManager] audio] retain];
  _player = [[NXAudioPlayer alloc] initWithOutput:_output];
  if (_player == nil) {
    NXLog(@"No sound output");
    [application terminateWithStatus:1];
    return;
  }
  [_player setTarget:self selector:@selector(changed:)];
  if (![self play]) {
    [application terminateWithStatus:1];
    return;
  }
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
