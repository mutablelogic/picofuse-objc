/**
 * @file PimoroniDisplayPack.h
 * @brief Defines the PimoroniDisplayPack class, Pimoroni's Pico Display Pack.
 */
#pragma once
#include <Graphics/NXDisplay.h>
#include "NXDeviceManager.h"

/**
 * @brief The sizes of Pico Display Pack.
 * @ingroup Devices
 */
typedef enum {
  PimoroniDisplayPack114 = 0, ///< The 1.14", 135x240
  PimoroniDisplayPack28,      ///< The 2.8", 240x320
} PimoroniDisplayPackSize;

/**
 * @brief Pimoroni's Pico Display Pack, 1.14" or 2.8", on a Pico: a 135x240 or 240x320
 * color display.
 * @ingroup Devices
 *
 * Its backlight is on, and its RGB LED off, when it's made, and both can be changed
 * with -backlight and -light. Its buttons A, B, X and Y, on GP12 to GP15, pressed low,
 * can be read with NXDigitalInput, pulled up.
 *
 * \headerfile PimoroniDisplayPack.h Devices/Devices.h
 */
@interface PimoroniDisplayPack : NXDisplay <NXDisplayDevice> {
@private
  void *_pack; ///< picofuse's dev_picodisplay_t
}

/**
 * @brief Returns the 1.14" pack, in landscape, 240x135, or nil if it isn't a Pico, or its
 * pins are in use.
 */
+ (PimoroniDisplayPack *)displayPack;

/**
 * @brief Returns the 1.14" pack at a rotation, in degrees clockwise from portrait: 0,
 * 90, 180 or 270. 90 and 270 are landscape.
 */
+ (PimoroniDisplayPack *)displayPackWithRotation:(uint16_t)rotation;

/**
 * @brief Returns a pack of a size at a rotation, in degrees clockwise from portrait: 0,
 * 90, 180 or 270. 90 and 270 are landscape: 240x135 for the 1.14", and 320x240 for the
 * 2.8".
 */
+ (PimoroniDisplayPack *)displayPackWithSize:(PimoroniDisplayPackSize)size
                                    rotation:(uint16_t)rotation;

/**
 * @brief Initializes the 1.14" pack at a rotation, as +displayPackWithRotation:.
 */
- (id)initWithRotation:(uint16_t)rotation;

/**
 * @brief Initializes a pack of a size at a rotation, as +displayPackWithSize:rotation:.
 */
- (id)initWithSize:(PimoroniDisplayPackSize)size rotation:(uint16_t)rotation;

/**
 * @brief Returns its RGB LED, which can be colored and dimmed. The light retains the
 * pack, so it's there while the light is.
 */
- (NXLight *)light;

/**
 * @brief Returns its backlight, which can be dimmed, or turned off. The light retains
 * the pack, so it's there while the light is.
 */
- (NXLight *)backlight;

@end
