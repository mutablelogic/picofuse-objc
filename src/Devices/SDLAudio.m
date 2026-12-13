#include "../Audio/NXAudioOutput+Private.h"
#include <Devices/SDLAudio.h>

@implementation SDLAudio

+ (SDLAudio *)audio {
  return [self audioWithRate:44100 channels:2];
}

+ (SDLAudio *)audioWithRate:(uint32_t)rate channels:(uint8_t)channels {
  return [[[self alloc] initWithRate:rate channels:channels] autorelease];
}

- (id)initWithRate:(uint32_t)rate channels:(uint8_t)channels {
  return [super initWithRate:rate channels:channels];
}

- (snd_output_t *)openOutput:(const snd_config_t *)config mixer:(snd_mixer_t *)mixer {
  return snd_output_init(config, snd_mixer_fill, mixer);
}

@end
