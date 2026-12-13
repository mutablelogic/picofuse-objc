#pragma once
#include <Audio/Audio.h>
#include <picofuse/snd.h>

@interface NXAudioOutput (Private)

// Makes the mixer, then the output with -openOutput:, for a rate and channels: the
// designated initializer for a subclass, which returns nil if either can't be made
- (id)initWithRate:(uint32_t)rate channels:(uint8_t)channels;

// A subclass's output, which calls snd_mixer_fill() with the mixer, or NULL if it
// can't be had
- (snd_output_t *)openOutput:(const snd_config_t *)config mixer:(snd_mixer_t *)mixer;

// Its mixer
- (snd_mixer_t *)mixer;

@end
