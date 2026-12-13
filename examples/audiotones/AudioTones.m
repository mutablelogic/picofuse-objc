#include "AudioTones.h"
#include <math.h>

// An eighth: each chord lasts eight of them, two seconds
#define AUDIOTONES_EIGHTH (250 * NXMillisecond)
#define AUDIOTONES_BAR 8

// The progression, C, G, A minor and F, over and over: each chord's name, its bass, and
// its notes, as MIDI note numbers, where 60 is middle C
static const struct {
  const char *name;
  int bass;
  int notes[AUDIOTONES_CHORD];
} chords[] = {
    {"C", 36, {60, 64, 67}},
    {"G", 43, {59, 62, 67}},
    {"Am", 45, {60, 64, 69}},
    {"F", 41, {60, 65, 69}},
};
#define AUDIOTONES_CHORDS (sizeof(chords) / sizeof(chords[0]))

// The arpeggio, up and back down a chord an octave higher: its notes, by index, and 3
// is the first, another octave up
static const int pattern[AUDIOTONES_BAR] = {0, 1, 2, 3, 2, 1, 0, 1};

// A MIDI note's frequency
static float frequency(int note) {
  return 440.0f * powf(2.0f, (float)(note - 69) / 12.0f);
}

@implementation AudioTones

// The next eighth's notes: at the start of a bar, the next chord, its bass and its
// notes, and on every eighth, the arpeggio's next note
- (void)play {
  unsigned eighth = _tick % AUDIOTONES_BAR;
  unsigned chord = (_tick / AUDIOTONES_BAR) % AUDIOTONES_CHORDS;
  _tick++;
  if (eighth == 0) {
    NXLog(@"%s", chords[chord].name);
    [_bass setFrequency:frequency(chords[chord].bass)];
    [_bass start];
    for (int i = 0; i < AUDIOTONES_CHORD; i++) {
      [_chord[i] setFrequency:frequency(chords[chord].notes[i])];
      [_chord[i] start];
    }
  }
  int index = pattern[eighth];
  int note = index == AUDIOTONES_CHORD ? chords[chord].notes[0] + 24
                                       : chords[chord].notes[index] + 12;
  [_arpeggio setFrequency:frequency(note)];
  [_arpeggio setPan:(float)index / AUDIOTONES_CHORD * 1.2f - 0.6f];
  [_arpeggio start];
}

// The next eighth, one at a time, as a busy run loop can send a timer's firings on two
// workers at once
- (void)tick:(NXTimer *)timer {
  (void)timer;
  @synchronized(self) {
    [self play];
  }
}

// A voice of a wave at a gain, with an envelope, or nil
- (NXAudioVoice *)voiceWithWave:(NXAudioWave)wave
                           gain:(float)gain
                       envelope:(NXAudioEnvelope)envelope {
  NXAudioVoice *voice = [[NXAudioVoice alloc] initWithOutput:_output
                                                        wave:wave
                                                   frequency:frequency(60)];
  [voice setGain:gain];
  [voice setEnvelope:&envelope];
  return voice;
}

- (void)applicationDidStart:(NXApplication *)application {
  // The sound output the devices JSON describes, and the voices on it: the bass and the
  // chord swell and hold for the bar, and the arpeggio's plucked, dying away to nothing
  _output = [[[application deviceManager] audio] retain];
  NXAudioEnvelope swell = {80 * NXMillisecond, 400 * NXMillisecond, 0.7f, 300 * NXMillisecond};
  NXAudioEnvelope pluck = {5 * NXMillisecond, 350 * NXMillisecond, 0, 100 * NXMillisecond};
  _bass = [self voiceWithWave:NXAudioWaveTriangle gain:0.6f envelope:swell];
  for (int i = 0; i < AUDIOTONES_CHORD; i++) {
    _chord[i] = [self voiceWithWave:NXAudioWaveSquare gain:0.12f envelope:swell];
    [_chord[i] setDuty:0.3f];
    [_chord[i] setPan:(float)(i - 1) * 0.7f];
  }
  _arpeggio = [self voiceWithWave:NXAudioWaveSine gain:0.4f envelope:pluck];
  if (_bass == nil || _chord[0] == nil || _chord[1] == nil || _chord[2] == nil ||
      _arpeggio == nil) {
    NXLog(@"No sound output");
    [application terminateWithStatus:1];
    return;
  }
  [[NXTimer timerWithInterval:AUDIOTONES_EIGHTH
                      repeats:YES
                       target:self
                     selector:@selector(tick:)] schedule];
}

// The voices before their output, which goes once nothing plays through it
- (void)applicationWillTerminate:(NXApplication *)application signal:(int)signal {
  (void)application;
  (void)signal;
  [_arpeggio release];
  for (int i = 0; i < AUDIOTONES_CHORD; i++) {
    [_chord[i] release];
  }
  [_bass release];
  [_output release];
  _output = nil;
}

@end
