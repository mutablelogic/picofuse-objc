/**
 * @file NXDeviceManager.h
 * @brief Defines NXDeviceManager, which makes the devices a program's built for, as
 * they're described in JSON, such as its display.
 */
#pragma once
#include <Application/Application.h>
#include <Audio/NXAudioOutput.h>
#include <Graphics/Graphics.h>

/**
 * @brief A device which NXDeviceManager can make: it's decoded from its description,
 * with NXArchive, and says what to check when it can't be had.
 * @ingroup Devices
 */
@protocol NXDevice <NXArchiving>

/**
 * @brief Returns what to check when it can't be had, such as whether it's attached.
 */
+ (NXString *)deviceHint;

@end

/**
 * @brief A display which NXDeviceManager can make, as "display" in its description.
 * @ingroup Devices
 */
@protocol NXDisplayDevice <NXDevice>
@end

/**
 * @brief A sound output which NXDeviceManager can make, as "audio" in its description,
 * such as an SDLAudio or a PimoroniAudioPack, whose settings are its "rate", in frames
 * a second, 44100 without it, and "channels", 1 or 2, 2 without it.
 * @ingroup Devices
 */
@protocol NXAudioDevice <NXDevice>
@end

/**
 * @brief A device which sends input, such as keys, moves or touches, as NXInputEvents
 * whose source it is, to a target, while it's attached to the application. A display
 * can be one too, for its own keyboard and mouse, touchscreen or buttons.
 * @ingroup Devices
 */
@protocol NXInputDevice <NXDevice>

/**
 * @brief Sets what its input's sent to, or nil for nowhere.
 * @param target What the message is sent to, which is retained, or nil.
 * @param selector A method of the target which has an NXInputEvent as its one
 * argument, such as -input:.
 * @return YES, or NO if the selector isn't a method of the target which takes one
 * object, or a device didn't answer.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

@optional

/**
 * @brief Sets the size of the display a mouse's pointer moves over, which is kept
 * within it.
 */
- (void)setPointerSize:(NXSize)size;

@end

/**
 * @brief A sensor, which sends its readings as NXSensorEvents, such as a BME680Sensor,
 * which -[NXDeviceManager sensorNamed:] finds by its key.
 * @ingroup Devices
 */
@protocol NXSensorDevice <NXInputDevice>
@end

/**
 * @brief The devices a program's built for, such as its display, as they're described
 * in JSON, which NXApplicationMain makes with NXApplicationFeatureDevices, as
 * -[NXApplication deviceManager].
 * @ingroup Devices
 *
 * The description is the JSON file beside the program's sources which DEVICES names
 * in CMake, such as presto.json, or host.json, which is embedded when it's built, by
 * picofuse_objc_executable(), which links the classes it names with "@class", and no
 * others. On a host, --devices names a file which is merged over it.
 *
 * "display" is the display, an NXDisplayDevice, "audio" the sound output, an
 * NXAudioDevice, "board" the board, and "volumes" the volumes the Filesystem framework's
 * NXFileManager mounts. Every other key
 * is a device which sends input, an NXInputDevice, such as
 * "mouse": { "@class": "LinuxInput", "path": "/dev/input/event0" }, or a sensor, such as
 * "indoor": { "@class": "BME680Sensor" }, which the manager attaches to the application, and whose input, with the display's own, goes to the
 * target -setTarget:selector: sets.
 *
 * A device is a JSON object whose "@class" is its class, and whose other keys are its
 * settings, which are decoded with NXArchive: a setting which a class doesn't have is
 * left out. Where
 * there are several to choose from, as a window, or else the whole screen, on a host,
 * it's an array of them, and the first which can be had is used. Merged over another,
 * an object with a different "@class" replaces it, and one without is merged into it,
 * or into each of an array.
 *
 * \headerfile NXDeviceManager.h Devices/Devices.h
 */
@interface NXDeviceManager : NXObject {
@private
  NXMap *_devices;     ///< The layers merged
  NXDisplay *_display; ///< The display, or nil
  NXAudioOutput *_audio; ///< The sound output, or nil
  NXArray *_inputs;    ///< The other devices, which send input
  NXMap *_named;       ///< The same, by their keys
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

/**
 * @brief Returns the sound output, such as for an NXAudioPlayer, or nil if there's
 * none, or it can't be had, which is logged with what to check. It's released after
 * -[NXApplicationDelegate applicationWillTerminate:signal:], where a player of it can
 * be released first.
 */
- (NXAudioOutput *)audio;

/**
 * @brief Returns the devices other than the display and sound output, which send input, such as a
 * LinuxInput, which are attached to the application, so they're read while it runs.
 */
- (NXArray *)inputs;

/**
 * @brief Returns the sensor with a key, such as \@"indoor", or nil if there's none,
 * or it isn't a sensor, or it can't be had.
 */
- (id<NXSensorDevice>)sensorNamed:(NXString *)name;

/**
 * @brief Sets what every device's input is sent to, the display's own, such as its
 * keyboard and mouse, touchscreen or buttons, and the others', as NXInputEvents whose
 * source is the device, or nil for nowhere. Set it when the application's started,
 * before the display's attached.
 * @return YES, or NO if the selector isn't a method of the target which takes one
 * object, or a device's input can't be read.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

@end

/**
 * @brief Registers a layer of the description, before main(): picofuse_objc_executable()
 * generates the call, from a constructor, for each.
 * @ingroup Devices
 * @param name Where it's from, such as presto.json, for what's logged.
 * @param json The layer, which is kept, not copied.
 */
void NXDeviceManagerRegister(const char *name, const char *json);
