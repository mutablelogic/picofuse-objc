/**
 * @file PimoroniInkyPack.h
 * @brief Defines the PimoroniInkyPack class, Pimoroni's Pico Inky Pack.
 */
#pragma once
#include <Graphics/NXDisplay.h>
#include "NXDeviceManager.h"

/**
 * @brief How fast an Inky Pack refreshes: faster leaves a little more of what was there.
 * @ingroup Devices
 */
typedef enum {
  PimoroniInkyPackSpeedDefault = 0, ///< The controller's own, about 4.5 seconds
  PimoroniInkyPackSpeedMedium,      ///< About two seconds
  PimoroniInkyPackSpeedFast,        ///< About a second
  PimoroniInkyPackSpeedTurbo,       ///< About a quarter of a second
} PimoroniInkyPackSpeed;

/**
 * @brief Pimoroni's Pico Inky Pack, on a Pico: a 296x128 black and white e-ink display.
 * @ingroup Devices
 *
 * Each redraw refreshes all of it, which takes about four and a half seconds, unless
 * it's faster (see +inkyPackWithRotation:speed:partial:), or only what was redrawn, with
 * partial refreshes. It isn't redrawn again until a refresh is done. Colors are black or
 * white, whichever is nearer. It keeps its picture without power. Its buttons
 * A, B and C, on GP12 to GP14, pressed low, are sent to its target as keys, KEYCODE_A
 * and so on, while it's attached (see -setTarget:selector:), or can be read with
 * NXDigitalInput, pulled up.
 *
 * \headerfile PimoroniInkyPack.h Devices/Devices.h
 */
@interface PimoroniInkyPack : NXDisplay <NXDisplayDevice, NXInputDevice> {
@private
  void *_pack; ///< picofuse's dev_inkypack_t
  id _target;    ///< Retained, or nil
  SEL _selector; ///< Has an NXInputEvent as its argument
  void *_hid;    ///< The application's HID while it's attached, or NULL
  BOOL _buttons; ///< YES while its buttons are registered with HID
}

/**
 * @brief Returns the pack, or nil if it isn't a Pico, or its pins are in use.
 */
+ (PimoroniInkyPack *)inkyPack;

/**
 * @brief Returns the pack, upside down if the rotation is 180.
 * @param rotation 0 or 180 degrees.
 */
+ (PimoroniInkyPack *)inkyPackWithRotation:(uint16_t)rotation;

/**
 * @brief Returns the pack, upside down if the rotation is 180, refreshing at a speed,
 * with partial refreshes.
 * @param rotation 0 or 180 degrees.
 * @param speed How fast it refreshes.
 * @param partial Partial refreshes between full ones, or 0 for every one to be full.
 * The first is always full.
 * @return The pack, or nil, including for another rotation or speed.
 */
+ (PimoroniInkyPack *)inkyPackWithRotation:(uint16_t)rotation
                                     speed:(PimoroniInkyPackSpeed)speed
                                   partial:(uint8_t)partial;

/**
 * @brief Initializes the pack, as +inkyPackWithRotation:.
 */
- (id)initWithRotation:(uint16_t)rotation;

/**
 * @brief Initializes the pack, as +inkyPackWithRotation:speed:partial:.
 */
- (id)initWithRotation:(uint16_t)rotation
                 speed:(PimoroniInkyPackSpeed)speed
               partial:(uint8_t)partial;

/**
 * @brief Sets what its buttons, A, B and C, are sent to while it's attached, as
 * NXKeyEvents, or nil for nowhere.
 * @return YES, or NO if the selector isn't a method of the target which takes one
 * object, or the buttons can't be read.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

@end
