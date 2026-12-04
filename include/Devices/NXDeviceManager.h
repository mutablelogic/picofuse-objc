/**
 * @file NXDeviceManager.h
 * @brief Defines NXDeviceManager, which makes the devices a program's built for, as
 * they're described in JSON, such as its display.
 */
#pragma once
#include <Application/Application.h>
#include <Graphics/Graphics.h>

/**
 * @brief A display which NXDeviceManager can make: it's decoded from its description,
 * with NXArchive, and says what to check when it can't be had.
 * @ingroup Devices
 */
@protocol NXDisplayDevice <NXArchiving>

/**
 * @brief Returns what to check when it can't be had, such as whether it's attached.
 */
+ (NXString *)displayHint;

@end

/**
 * @brief The devices a program's built for, such as its display, as they're described
 * in JSON, which NXApplicationMain makes with NXApplicationFeatureDevices, as
 * -[NXApplication deviceManager].
 * @ingroup Devices
 *
 * The description is JSON in layers, each merged over the one before: the shipped
 * description of the display PICO_DISPLAY names (see devices/), the program's own
 * devices.json, beside its sources, and a local file which PICO_DEVICES names, such as
 * for a panel's VCOM. They're embedded when it's built, by picofuse_objc_executable(),
 * which links the classes they name with "@class", and no others. On a host, --devices
 * names a file which is merged over them.
 *
 * A device is a JSON object whose "@class" is its class, and whose other keys are its
 * settings, which are decoded with NXArchive: a setting which a class doesn't have is
 * left out, so a program can have settings for every display it's built for. Where
 * there are several to choose from, as a window, or else the whole screen, on a host,
 * it's an array of them, and the first which can be had is used. Merged over another,
 * an object with a different "@class" replaces it, and one without is merged into it,
 * or into each of an array.
 *
 * \headerfile NXDeviceManager.h Devices/Devices.h
 */
@interface NXDeviceManager : NXObject {
@private
  NXMap *_devices;    ///< The layers merged
  NXDisplay *_display; ///< The display, or nil
}

/**
 * @brief Returns its flags: on a host, --devices, which names a file merged over the
 * description it's built with.
 */
+ (NXArray *)commandLineFlags;

/**
 * @brief Makes the devices, with the values of the flags.
 * @return The manager, which may have no display, or nil if it can't be made.
 */
- (id)initWithFlags:(NXMap *)flags;

/**
 * @brief Returns the description of the devices, with its layers merged.
 */
- (NXMap *)devices;

/**
 * @brief Returns the display, or nil if there's none, or it can't be had, which is
 * logged with what to check.
 */
- (NXDisplay *)display;

@end

/**
 * @brief Registers a layer of the description, before main(): picofuse_objc_executable()
 * generates the call, from a constructor, for each.
 * @ingroup Devices
 * @param name Where it's from, such as devices.json, for what's logged.
 * @param json The layer, which is kept, not copied.
 */
void NXDeviceManagerRegister(const char *name, const char *json);
