/**
 * @file SDLWindow.h
 * @brief Defines the SDLWindow class, a window on a Mac or Linux with SDL 2.
 */
#pragma once
#include <Graphics/NXDisplay.h>
#include "NXDeviceManager.h"

/**
 * @brief A window on a Mac or Linux with SDL 2: a display, and its keyboard and mouse.
 * @ingroup Devices
 *
 * While it's attached with -[NXApplication attachDisplay:], it's drawn, and with a
 * target, set with -setTarget:selector:, each key pressed, repeating or released while
 * it has the focus is an NXKeyEvent, and the left mouse button pressed, moved while
 * it's pressed, or released is an NXMoveEvent, in slot 0. Moving without it pressed is
 * an NXMoveEvent too, of NXMovePhaseHover. The message is sent on any of the run loop's
 * workers, with the event as its argument.
 *
 * Closing it, or Cmd-Q on a Mac, terminates the application, with status 0.
 *
 * \code
 * SDLWindow *window = [SDLWindow windowWithTitle:@"demo" size:NXMakeSize(320, 240)];
 * [window setTarget:self selector:@selector(input:)];
 * [[NXApplication sharedApplication] attachDisplay:window];
 * \endcode
 *
 * There's one SDL window at a time.
 *
 * \headerfile SDLWindow.h Devices/Devices.h
 */
@interface SDLWindow : NXDisplay <NXDisplayDevice, NXInputDevice> {
@private
  id _target;    ///< Retained, or nil
  SEL _selector; ///< Has an NXInputEvent as its argument
  void *_hid;    ///< The application's HID while it's attached, or NULL
  void *_device; ///< picofuse's SDL HID device while it's attached, or NULL
}

/**
 * @brief Returns a window, centered, or nil if there's no SDL, as on a Pico, or there's
 * a window already.
 */
+ (SDLWindow *)windowWithTitle:(NXString *)title size:(NXSize)size;

/**
 * @brief Initializes a window, as +windowWithTitle:size:, which is hidden if it's to
 * be, as for a test.
 */
- (id)initWithTitle:(NXString *)title size:(NXSize)size hidden:(BOOL)hidden;

/**
 * @brief Sets what's sent each key and move, or nil for none, and returns NO, changing
 * nothing, if the selector isn't a method of the target which takes one object.
 * @param target What the message is sent to, which is retained, or nil.
 * @param selector A method of the target which has an NXInputEvent as its one argument.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

@end
