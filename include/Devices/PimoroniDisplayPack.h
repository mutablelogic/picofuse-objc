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
 * are sent to its target as keys, KEYCODE_A and so on, while it's attached (see
 * -setTarget:selector:), or can be read with NXDigitalInput, pulled up.
 *
 * \headerfile PimoroniDisplayPack.h Devices/Devices.h
 */
@interface PimoroniDisplayPack : NXDisplay <NXDisplayDevice, NXInputDevice> {
@private
  void *_pack; ///< picofuse's dev_picodisplay_t
  id _target;    ///< Retained, or nil
  SEL _selector; ///< Has an NXInputEvent as its argument
  void *_hid;    ///< The application's HID while it's attached, or NULL
  BOOL _buttons; ///< YES while its buttons are registered with HID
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

/**
 * @brief Sets what its buttons, A, B, X and Y, are sent to while it's attached, as
 * NXKeyEvents, or nil for nowhere.
 * @return YES, or NO if the selector isn't a method of the target which takes one
 * object, or the buttons can't be read.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

@end
