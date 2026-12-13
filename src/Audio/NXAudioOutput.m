#include "NXAudioOutput+Private.h"

@implementation NXAudioOutput

- (void)dealloc {
  // The output stops calling the mixer, and what played through it has gone, as it
  // retained this, so the mixer can be freed
  snd_output_deinit(_output);
  snd_mixer_deinit(_mixer);
  [super dealloc];
}

- (uint32_t)rate {
  return _rate;
}

- (uint8_t)channels {
  return _channels;
}

- (BOOL)setGain:(float)gain {
  return snd_mixer_set_gain(_mixer, gain) ? YES : NO;
}

@end

@implementation NXAudioOutput (Private)

- (id)initWithRate:(uint32_t)rate channels:(uint8_t)channels {
  self = [super init];
  if (self == nil) {
    return nil;
  }
  snd_config_t config = {.rate = rate, .channels = channels};
  _mixer = snd_mixer_init(&config);
  _output = _mixer == NULL ? NULL : [self openOutput:&config mixer:_mixer];
  if (_output == NULL) {
    [self release];
    return nil;
  }
  _rate = snd_output_rate(_output);
  _channels = snd_output_channels(_output);
  return self;
}

- (snd_output_t *)openOutput:(const snd_config_t *)config mixer:(snd_mixer_t *)mixer {
  (void)config;
  (void)mixer;
  return NULL;
}

- (snd_mixer_t *)mixer {
  return _mixer;
}

@end
