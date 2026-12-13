/**
 * @file SDLAudio.h
 * @brief Defines the SDLAudio class, a Mac's or Linux's default sound output.
 */
#pragma once
#include <Audio/NXAudioOutput.h>
#include <Devices/NXDeviceManager.h>

/**
 * @brief The default sound output on a Mac or Linux, through SDL.
 * @ingroup Devices
 *
 * There's none on a Pico, or where picofuse was built without SDL3. With the
 * environment variable SDL_AUDIO_DRIVER set to dummy, it plays at the right pace
 * without a sound card, silently.
 *
 * \headerfile SDLAudio.h Devices/Devices.h
 */
@interface SDLAudio : NXAudioOutput <NXAudioDevice>

/**
 * @brief Returns the output at 44.1 kHz, stereo, or nil if there's none.
 */
+ (SDLAudio *)audio;

/**
 * @brief Returns the output at a rate, in frames a second, with 1 or 2 channels, or
 * nil if there's none, or the rate or channels are wrong.
 */
+ (SDLAudio *)audioWithRate:(uint32_t)rate channels:(uint8_t)channels;

/**
 * @brief Initializes the output, as +audioWithRate:channels:.
 */
- (id)initWithRate:(uint32_t)rate channels:(uint8_t)channels;

@end
