#include "AudioTones.h"
#include <math.h>

// How long each note is
#define AUDIOTONES_NOTE (250 * NXMillisecond)

// The scale, C major from middle C, in semitones, up and then down again
static const int steps[] = {0, 2, 4, 5, 7, 9, 11, 12, 11, 9, 7, 5, 4, 2};
#define AUDIOTONES_STEPS (sizeof(steps) / sizeof(steps[0]))

static const NXAudioWave waves[AUDIOTONES_WAVES] = {NXAudioWaveSine, NXAudioWaveTriangle,
                                                    NXAudioWaveSquare, NXAudioWaveSaw};
static const char *names[AUDIOTONES_WAVES] = {"sine", "triangle", "square", "saw"};

@implementation AudioTones

// The next note, on the next wave once the scale's done: it's the voice's frequency,
// and where it is, from left to right as it rises, and its attack starts again
- (void)tick:(NXTimer *)timer {
  (void)timer;
  unsigned step = _note % AUDIOTONES_STEPS;
  unsigned wave = (_note / AUDIOTONES_STEPS) % AUDIOTONES_WAVES;
  _note++;
  if (step == 0) {
    NXLog(@"%s", names[wave]);
  }
  NXAudioVoice *voice = _voices[wave];
  [voice setFrequency:261.63f * powf(2.0f, (float)steps[step] / 12.0f)];
  [voice setPan:(float)steps[step] / 6.0f - 1.0f];
  [voice start];
}

- (void)applicationDidStart:(NXApplication *)application {
  // The sound output the devices JSON describes, and a voice on it for each wave, quieter
  // for the brighter ones, plucked: quick to sound, then dying away to nothing
  _output = [[[application deviceManager] audio] retain];
  NXAudioEnvelope pluck = {5 * NXMillisecond, 400 * NXMillisecond, 0, 100 * NXMillisecond};
  for (int i = 0; i < AUDIOTONES_WAVES; i++) {
    _voices[i] = [[NXAudioVoice alloc] initWithOutput:_output wave:waves[i] frequency:261.63f];
    if (_voices[i] == nil) {
      NXLog(@"No sound output");
      [application terminateWithStatus:1];
      return;
    }
    [_voices[i] setGain:waves[i] == NXAudioWaveSquare || waves[i] == NXAudioWaveSaw ? 0.3f
                                                                                    : 0.6f];
    [_voices[i] setEnvelope:&pluck];
  }
  [[NXTimer timerWithInterval:AUDIOTONES_NOTE repeats:YES target:self selector:@selector(tick:)]
      schedule];
}

// The voices before their output, which goes once nothing plays through it
- (void)applicationWillTerminate:(NXApplication *)application signal:(int)signal {
  (void)application;
  (void)signal;
  for (int i = 0; i < AUDIOTONES_WAVES; i++) {
    [_voices[i] release];
    _voices[i] = nil;
  }
  [_output release];
  _output = nil;
}

@end
