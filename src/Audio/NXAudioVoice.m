#include "NXAudioOutput+Private.h"
#include <Audio/NXAudioVoice.h>

// The longest a stage of an envelope can be
#define NXAUDIOVOICE_STAGE_MAX ((NXDuration)SND_ENVELOPE_MAX_MS * NXMillisecond)

@implementation NXAudioVoice

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

+ (NXAudioVoice *)voiceWithOutput:(NXAudioOutput *)output
                             wave:(NXAudioWave)wave
                        frequency:(float)frequency {
  return [[[self alloc] initWithOutput:output wave:wave frequency:frequency] autorelease];
}

+ (NXAudioVoice *)voiceWithOutput:(NXAudioOutput *)output
                           sample:(NXData *)data
                             rate:(uint32_t)rate {
  return [[[self alloc] initWithOutput:output
                                sample:data
                                  rate:rate
                                  root:0
                             loopStart:NXAudioNoLoop] autorelease];
}

- (id)initWithOutput:(NXAudioOutput *)output
                wave:(NXAudioWave)wave
           frequency:(float)frequency {
  self = [super init];
  if (self == nil) {
    return nil;
  }
  if (output == nil || wave < NXAudioWaveSine || wave > NXAudioWaveNoise) {
    [self release];
    return nil;
  }
  _voice = snd_voice_init_wave([output mixer], (snd_wave_t)wave, frequency, 1.0f);
  if (_voice == NULL) {
    [self release];
    return nil;
  }
  _output = [output retain];
  return self;
}

- (id)initWithOutput:(NXAudioOutput *)output
              sample:(NXData *)data
                rate:(uint32_t)rate
                root:(float)root
           loopStart:(size_t)loopStart {
  // A copy, as data can grow, and move what it has
  NXData *copy = [data copy];
  self = [self initWithOutput:output
                      samples:[copy bytes]
                        count:[copy length] / sizeof(int16_t)
                         rate:rate
                         root:root
                    loopStart:loopStart];
  if (self == nil) {
    [copy release];
    return nil;
  }
  _data = copy;
  return self;
}

- (id)initWithOutput:(NXAudioOutput *)output
             samples:(const int16_t *)samples
               count:(size_t)count
                rate:(uint32_t)rate
                root:(float)root
           loopStart:(size_t)loopStart {
  self = [super init];
  if (self == nil) {
    return nil;
  }
  if (output == nil || samples == NULL || count == 0 ||
      (loopStart != NXAudioNoLoop && loopStart >= count)) {
    [self release];
    return nil;
  }
  snd_sample_t sample = {
      .samples = samples,
      .length = count,
      .rate = rate,
      .root = root,
      .loop = loopStart != NXAudioNoLoop,
      .loop_start = loopStart == NXAudioNoLoop ? 0 : loopStart,
  };
  _voice = snd_voice_init_sample([output mixer], &sample, 1.0f);
  if (_voice == NULL) {
    [self release];
    return nil;
  }
  _output = [output retain];
  return self;
}

// Once it's silent, the mixer reads none of its samples, so they can go: until then,
// it's stopped, and waited for over its release
- (void)dealloc {
  if (_voice != NULL) {
    snd_voice_stop(_voice);
    while (snd_voice_playing(_voice)) {
      sys_sleep_ms(1);
    }
    snd_voice_deinit(_voice);
  }
  [_data release];
  [_output release];
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// PLAYING

- (NXAudioOutput *)output {
  return _output;
}

- (void)start {
  @synchronized(self) {
    snd_voice_start(_voice);
  }
}

- (void)stop {
  @synchronized(self) {
    snd_voice_stop(_voice);
  }
}

- (BOOL)isPlaying {
  return snd_voice_playing(_voice) ? YES : NO;
}

///////////////////////////////////////////////////////////////////////////////
// CONTROL

- (BOOL)setFrequency:(float)frequency {
  @synchronized(self) {
    return snd_voice_set_frequency(_voice, frequency) ? YES : NO;
  }
}

- (BOOL)setGain:(float)gain {
  @synchronized(self) {
    return snd_voice_set_gain(_voice, gain) ? YES : NO;
  }
}

- (BOOL)setPan:(float)pan {
  @synchronized(self) {
    return snd_voice_set_pan(_voice, pan) ? YES : NO;
  }
}

- (BOOL)setDuty:(float)duty {
  @synchronized(self) {
    return snd_voice_set_duty(_voice, duty) ? YES : NO;
  }
}

- (BOOL)setEnvelope:(const NXAudioEnvelope *)envelope {
  if (envelope != NULL &&
      (envelope->attack < 0 || envelope->attack > NXAUDIOVOICE_STAGE_MAX ||
       envelope->decay < 0 || envelope->decay > NXAUDIOVOICE_STAGE_MAX ||
       envelope->release < 0 || envelope->release > NXAUDIOVOICE_STAGE_MAX)) {
    return NO;
  }
  snd_envelope_t stages;
  if (envelope != NULL) {
    stages = (snd_envelope_t){
        .attack_ms = NXDurationMilliseconds(envelope->attack),
        .decay_ms = NXDurationMilliseconds(envelope->decay),
        .sustain = envelope->sustain,
        .release_ms = NXDurationMilliseconds(envelope->release),
    };
  }
  @synchronized(self) {
    return snd_voice_set_envelope(_voice, envelope == NULL ? NULL : &stages) ? YES : NO;
  }
}

@end
