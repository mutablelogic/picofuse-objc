#include "../Audio/NXAudioOutput+Private.h"
#include "NXDisplayDevice+Private.h"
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

///////////////////////////////////////////////////////////////////////////////
// AUDIO DEVICE

// Its settings are rate, 44100 without it, and channels, 1 or 2, 2 without it
- (id)initWithArchive:(NXArchive *)archive {
  uint32_t rate = NXDisplaySetting(archive, @"rate", 44100, 192000);
  uint8_t channels = (uint8_t)NXDisplaySetting(archive, @"channels", 2, 2);
  if (![archive failed] && (rate == 0 || channels == 0)) {
    [archive failWithReason:rate == 0 ? @"rate is 0" : @"channels is 0, not 1 or 2"];
  }
  if ([archive failed]) {
    [self release];
    return nil;
  }
  return [self initWithRate:rate channels:channels];
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  return [archive encodeUnsignedInt32:[self rate] forKey:@"rate"] &&
         [archive encodeUnsignedInt32:[self channels] forKey:@"channels"];
}

+ (NXString *)deviceHint {
  return @"Is there a sound output, and was picofuse built with SDL3?";
}

@end
