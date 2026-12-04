/**
 * @file LinuxInput.h
 * @brief Defines the LinuxInput class, a Linux input device, such as a keyboard or a
 * touchscreen.
 */
#pragma once
#include "NXDeviceManager.h"

/**
 * @brief A Linux input device, such as a keyboard or a touchscreen, as an event source
 * of the application, which sends a message to a target for each key and touch.
 * @ingroup Devices
 *
 * While it's attached with -[NXApplication attachEventSource:], each key pressed,
 * repeating or released is an NXKeyEvent, and each finger pressed, moved or released
 * is an NXMoveEvent, in a slot of its own, and a mouse is one in slot 0, which hovers
 * when it's moved with its left button up, at the device's own coordinates, which for
 * a Raspberry Pi's DSI touchscreen are its display's pixels, even when the display's
 * turned with DRMDisplay's rotation. The device's read when
 * it's ready, not polled, and the message is sent on any of the run loop's workers,
 * with the event as its argument.
 *
 * \code
 * LinuxInput *touch = [LinuxInput inputWithPath:@"/dev/input/event6"
 *                                        target:self
 *                                      selector:@selector(input:)];
 * [[NXApplication sharedApplication] attachEventSource:touch];
 * \endcode
 *
 * Reading a device needs root, or membership of the input group. Its event number can
 * change between boots, so a name in /dev/input/by-id/ or /dev/input/by-path/ is
 * steadier. Anywhere but Linux, it can't attach.
 *
 * NXDeviceManager makes one from its description, such as { "@class": "LinuxInput",
 * "path": "/dev/input/event0", "rotate": 90, "speed": 0.5 }, with "exclusive" true
 * unless it's false, and a mouse's pointer kept within the display.
 *
 * \headerfile LinuxInput.h Devices/Devices.h
 */
@interface LinuxInput : NXObject <NXEventSource, NXInputDevice> {
@private
  NXString *_path; ///< The device
  id _target;      ///< Retained
  SEL _selector;   ///< Has an NXInputEvent as its argument
  void *_device;   ///< picofuse's evdev HID device while it's attached, or NULL
  NXSize _size;    ///< A mouse's pointer's bounds, or zero
  uint16_t _pointerRotation; ///< How the picture a mouse's pointer's over is turned
  float _pointerSpeed;       ///< How far it moves for each unit, or 0 for 1
  BOOL _exclusive; ///< YES to have its events to itself
}

/**
 * @brief Returns an input for a device, which isn't attached, or nil if there's no
 * path, or the selector isn't a method of the target which takes one object.
 * @param path The device, such as \@"/dev/input/event0", which is opened when it's
 * attached, and closed when it's detached.
 * @param target What the message is sent to, which is retained.
 * @param selector A method of the target which has an NXInputEvent as its one argument,
 * such as -input:.
 */
+ (LinuxInput *)inputWithPath:(NXString *)path target:(id)target selector:(SEL)selector;

/**
 * @brief Sets what its input's sent to, or nil for nowhere.
 * @return YES, or NO if the selector isn't a method of the target which takes one
 * object.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

/**
 * @brief Sets the size of the picture a mouse's pointer moves over, turned as it was
 * (see -setPointerSize:rotation:).
 */
- (void)setPointerSize:(NXSize)size;

/**
 * @brief Returns the device's path.
 */
- (NXString *)path;

/**
 * @brief Sets the picture a mouse's pointer moves over, such as its display's: its size,
 * which the pointer's kept within, starting in the middle, and how it's turned, as
 * DRMDisplay takes it, so the pointer moves the way it's seen. It takes effect when
 * it's next attached. Without it, the pointer starts at the top left, with no right or
 * bottom edge. A touchscreen's points aren't turned by it.
 */
- (void)setPointerSize:(NXSize)size rotation:(uint16_t)rotation;

/**
 * @brief Sets how far a mouse's pointer moves for each unit the mouse reports, such
 * as 0.5 for half as far, or 0 for 1, which takes effect when it's next attached.
 */
- (void)setPointerSpeed:(float)speed;

/**
 * @brief Sets whether it has its device's events to itself while it's attached, so
 * nothing else, such as the console or a window system, gets them, which takes effect
 * when it's next attached. It doesn't attach if something else already has it so.
 */
- (void)setExclusive:(BOOL)exclusive;

/**
 * @brief Returns YES while it's attached, which is while its device is open.
 */
- (BOOL)isAttached;

@end
