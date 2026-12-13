/**
 * @file NXAudioOutput.h
 * @brief Defines the NXAudioOutput class, what every audio output shares.
 */
#pragma once
#include <Application/Application.h>

/**
 * @brief An audio output, and the mixer which adds up what's playing through it, such
 * as an NXAudioPlayer's MP3. Each kind of output is a subclass of its own, such as
 * SDLAudio, so this isn't made itself.
 * @ingroup Audio
 *
 * It plays from when it's made until it's deallocated, silent when nothing's playing.
 * What plays through it retains it. Loud peaks, of several sounds at once, are bent
 * towards full scale, rather than clipped, and can be turned down together with
 * -setGain:.
 *
 * \headerfile NXAudioOutput.h Audio/Audio.h
 */
@interface NXAudioOutput : NXObject {
@private
  void *_output;     ///< picofuse's snd_output_t
  void *_mixer;      ///< picofuse's snd_mixer_t
  uint32_t _rate;    ///< Frames a second
  uint8_t _channels; ///< 1 or 2
}

/**
 * @brief Returns how many frames a second it plays, which can be a little off what
 * was asked for, as close as an I2S clock can be.
 */
- (uint32_t)rate;

/**
 * @brief Returns its channels: 1, mono, or 2, stereo.
 */
- (uint8_t)channels;

/**
 * @brief Changes the gain of everything playing through it, ramping to it.
 * @param gain From 0, silent, to 2. It's 1 when it's made.
 * @return NO if the gain's out of range.
 */
- (BOOL)setGain:(float)gain;

@end
