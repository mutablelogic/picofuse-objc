#include "../Audio/NXAudioOutput+Private.h"
#include <Devices/PimoroniAudioPack.h>
#include <picofuse/hw.h>

// The pack's pins: data, then the bit clock, then the word clock
#define PIMORONIAUDIOPACK_DATA 9
#define PIMORONIAUDIOPACK_BCLK 10
#define PIMORONIAUDIOPACK_LRCLK 11

@implementation PimoroniAudioPack

+ (PimoroniAudioPack *)audioPack {
  return [self audioPackWithRate:44100 channels:2];
}

+ (PimoroniAudioPack *)audioPackWithRate:(uint32_t)rate channels:(uint8_t)channels {
  return [[[self alloc] initWithRate:rate channels:channels] autorelease];
}

- (id)initWithRate:(uint32_t)rate channels:(uint8_t)channels {
  return [super initWithRate:rate channels:channels];
}

// The output has the pins from here, and releases them; without one, they're released
- (snd_output_t *)openOutput:(const snd_config_t *)config mixer:(snd_mixer_t *)mixer {
  hw_gpio_t *data = hw_gpio_init(0, PIMORONIAUDIOPACK_DATA, hw_gpio_none);
  hw_gpio_t *bclk = hw_gpio_init(0, PIMORONIAUDIOPACK_BCLK, hw_gpio_none);
  hw_gpio_t *lrclk = hw_gpio_init(0, PIMORONIAUDIOPACK_LRCLK, hw_gpio_none);
  snd_output_t *output = data == NULL || bclk == NULL || lrclk == NULL
                             ? NULL
                             : snd_output_init_i2s(data, bclk, lrclk, config,
                                                   snd_mixer_fill, mixer);
  if (output == NULL) {
    hw_gpio_deinit(data);
    hw_gpio_deinit(bclk);
    hw_gpio_deinit(lrclk);
  }
  return output;
}

@end
