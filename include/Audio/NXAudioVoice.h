/**
 * @file NXAudioVoice.h
 * @brief Defines the NXAudioVoice class, a wave or a sample played through an output.
 */
#pragma once
#include <Application/Application.h>
#include "NXAudioOutput.h"

/**
 * @brief A voice's wave.
 * @ingroup Audio
 *
 * A square's, saw's or triangle's edges and corners are smoothed, so they're clean up
 * to high notes, a little duller than their sharp-edged shapes.
 */
typedef enum {
  NXAudioWaveSine = 0,  ///< Pure
  NXAudioWaveSquare,    ///< Hollow: odd harmonics. See -[NXAudioVoice setDuty:]
  NXAudioWaveSaw,       ///< Bright and buzzy: every harmonic
  NXAudioWaveTriangle,  ///< Soft: odd harmonics, falling away fast
  NXAudioWaveNoise,     ///< A random level, held for each turn of the frequency
} NXAudioWave;

/**
 * @brief How a voice's level rises and falls.
 * @ingroup Audio
 *
 * Started, a voice rises to full over its attack, then falls over its decay to its
 * sustain level, which it holds until it's stopped, then falls to silence over its
 * release. Each is at most a minute, and 0 is at once.
 */
typedef struct {
  NXDuration attack;  ///< From where it is to full, once it's started
  NXDuration decay;   ///< From full to the sustain level
  float sustain;      ///< The level it holds while it plays, from 0 to 1
  NXDuration release; ///< From the sustain level to silence, once it's stopped
} NXAudioEnvelope;

/**
 * @brief A sample which plays once, rather than looping.
 * @ingroup Audio
 */
#define NXAudioNoLoop SIZE_MAX

/**
 * @brief A sound played through an output: a wave, at a frequency, or a sample, 16-bit
 * mono audio in memory, such as a sound effect.
 * @ingroup Audio
 *
 * It's silent until it's started, and plays until it's stopped, or a sample which
 * doesn't loop has played through. Starting and stopping it, and changing it while it
 * plays, take effect within a few milliseconds, shaped by its envelope, or without one,
 * fading in and out over a few milliseconds, so it doesn't click. Started again while
 * it's playing, its attack starts again, and a sample plays from its start.
 *
 * An output mixes up to eight voices, including an NXAudioPlayer's. A voice doesn't
 * need the application to be running, and can be changed from any thread.
 *
 * \code
 * NXAudioVoice *note = [NXAudioVoice voiceWithOutput:output
 *                                               wave:NXAudioWaveTriangle
 *                                          frequency:440];
 * NXAudioEnvelope pluck = {5 * NXMillisecond, 300 * NXMillisecond, 0.3f,
 *                          400 * NXMillisecond};
 * [note setEnvelope:&pluck];
 * [note start];
 * \endcode
 *
 * \headerfile NXAudioVoice.h Audio/Audio.h
 */
@interface NXAudioVoice : NXObject {
@private
  NXAudioOutput *_output; ///< Retained
  void *_voice;           ///< picofuse's snd_voice_t
  NXData *_data;          ///< A sample's copy, or nil
}

/**
 * @brief Returns a wave, stopped, at full gain.
 * @param output Where it's played.
 * @param wave The wave.
 * @param frequency Its frequency in Hz, above 0 and below half the output's rate; for
 * noise, how often its level changes, below the rate.
 * @return The voice, or nil if an argument's wrong, or the output has eight voices.
 */
+ (NXAudioVoice *)voiceWithOutput:(NXAudioOutput *)output
                             wave:(NXAudioWave)wave
                        frequency:(float)frequency;

/**
 * @brief Returns a sample, stopped, at full gain, which plays once, as recorded.
 * @param output Where it's played.
 * @param data Its 16-bit mono samples, in the machine's byte order, which are copied.
 * @param rate Frames a second, as it was recorded.
 * @return The voice, or nil as for
 * -initWithOutput:samples:count:rate:root:loopStart:.
 */
+ (NXAudioVoice *)voiceWithOutput:(NXAudioOutput *)output
                           sample:(NXData *)data
                             rate:(uint32_t)rate;

/**
 * @brief Initializes a wave, as +voiceWithOutput:wave:frequency:.
 */
- (id)initWithOutput:(NXAudioOutput *)output
                wave:(NXAudioWave)wave
           frequency:(float)frequency;

/**
 * @brief Initializes a sample, from data, which is copied, as
 * -initWithOutput:samples:count:rate:root:loopStart: does from memory.
 */
- (id)initWithOutput:(NXAudioOutput *)output
              sample:(NXData *)data
                rate:(uint32_t)rate
                root:(float)root
           loopStart:(size_t)loopStart;

/**
 * @brief Initializes a sample, stopped, at full gain, from memory which isn't copied,
 * such as an array built into the program.
 * @param output Where it's played.
 * @param samples Its 16-bit mono samples, which stay put, unchanged, until the voice is
 * deallocated.
 * @param count How many there are.
 * @param rate Frames a second, as it was recorded.
 * @param root The frequency it plays at as recorded, in Hz, so -setFrequency: plays it
 * faster or slower, or 0 for none.
 * @param loopStart Where it plays on from once it's played through, before count, or
 * NXAudioNoLoop to play once.
 * @return The voice, or nil if an argument's wrong, it would play more than 65535
 * times faster than recorded, or the output has eight voices.
 */
- (id)initWithOutput:(NXAudioOutput *)output
             samples:(const int16_t *)samples
               count:(size_t)count
                rate:(uint32_t)rate
                root:(float)root
           loopStart:(size_t)loopStart;

/**
 * @brief Returns the output it's played through.
 */
- (NXAudioOutput *)output;

/**
 * @brief Starts it, or its attack again, and a sample from its start, if it's playing.
 */
- (void)start;

/**
 * @brief Stops it, over its release.
 */
- (void)stop;

/**
 * @brief Returns whether it's playing, or still releasing once it's been stopped.
 */
- (BOOL)isPlaying;

/**
 * @brief Changes its frequency, keeping a wave's phase.
 * @param frequency For a wave, as for +voiceWithOutput:wave:frequency:; for a sample,
 * the frequency to play it at as if its root were, at most 65535 times faster than it
 * was recorded.
 * @return NO if it's out of range, or it's a sample without a root.
 */
- (BOOL)setFrequency:(float)frequency;

/**
 * @brief Changes its gain, from 0 to 1, ramping to it.
 * @return NO if it's out of range.
 */
- (BOOL)setGain:(float)gain;

/**
 * @brief Changes where it is, from -1, left, through 0, both, to 1, right, ramping to
 * it. It's as loud wherever it is. A mono output ignores it.
 * @return NO if it's out of range.
 */
- (BOOL)setPan:(float)pan;

/**
 * @brief Changes a square's duty, the part of each turn it's high for, above 0 and
 * below 1: at 0.5 it's square, and nearer 0 or 1 a narrow pulse, thinner and more
 * nasal.
 * @return NO if it isn't a square, or the duty's out of range.
 */
- (BOOL)setDuty:(float)duty;

/**
 * @brief Changes its envelope, or with NULL, takes it away, to fade in and out over a
 * few milliseconds. A stage that's under way carries on at its new rate.
 * @return NO if a time is negative or more than a minute, or the sustain level isn't
 * from 0 to 1.
 */
- (BOOL)setEnvelope:(const NXAudioEnvelope *)envelope;

@end
