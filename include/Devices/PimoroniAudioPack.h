/**
 * @file PimoroniAudioPack.h
 * @brief Defines the PimoroniAudioPack class, Pimoroni's Pico Audio Pack.
 */
#pragma once
#include <Audio/NXAudioOutput.h>
#include <Devices/NXDeviceManager.h>

/**
 * @brief Pimoroni's Pico Audio Pack, on a Pico: an I2S DAC with a line out and a
 * headphone amplifier.
 * @ingroup Devices
 *
 * It's on GP9 (data), GP10 (bit clock) and GP11 (word clock), which it has from when
 * it's made until it's deallocated.
 *
 * \headerfile PimoroniAudioPack.h Devices/Devices.h
 */
@interface PimoroniAudioPack : NXAudioOutput <NXAudioDevice>

/**
 * @brief Returns the pack at 44.1 kHz, stereo, or nil if it isn't a Pico, or its pins
 * are in use.
 */
+ (PimoroniAudioPack *)audioPack;

/**
 * @brief Returns the pack at a rate, in frames a second, with 1 or 2 channels, or nil
 * as for +audioPack, or if the rate or channels are wrong.
 */
+ (PimoroniAudioPack *)audioPackWithRate:(uint32_t)rate channels:(uint8_t)channels;

/**
 * @brief Initializes the pack, as +audioPackWithRate:channels:.
 */
- (id)initWithRate:(uint32_t)rate channels:(uint8_t)channels;

@end
