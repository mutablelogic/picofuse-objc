/**
 * @file NXInputEvent.h
 * @brief Defines NXInputEvent, and NXKeyEvent, NXMoveEvent and NXSensorEvent, what an
 * input, such as a keyboard, a mouse, a touchscreen or a sensor, sends its target.
 */
#pragma once
#include <Foundation/Foundation.h>
#include <picofuse/hid/keycode.h>

/**
 * @brief The modifier keys held, and Caps Lock, of a key event, which can be combined.
 * @ingroup Application
 */
typedef enum {
  NXKeyModifierNone = 0,           ///< None
  NXKeyModifierShift = (1 << 0),   ///< Either Shift
  NXKeyModifierControl = (1 << 1), ///< Either Control
  NXKeyModifierAlt = (1 << 2),     ///< Either Alt, or Option on a Mac
  NXKeyModifierMeta = (1 << 3),    ///< Either Meta, Command on a Mac, or Windows
  NXKeyModifierCapsLock = (1 << 4), ///< Caps Lock is on
} NXKeyModifiers;

/**
 * @brief How a move went: a mouse button or a finger pressed, moved while it's
 * pressed, or released, or a mouse's pointer moved with nothing pressed.
 * @ingroup Application
 */
typedef enum {
  NXMovePhaseBegan = 0, ///< Pressed, at its point
  NXMovePhaseMoved,     ///< Moved, while it's pressed
  NXMovePhaseEnded,     ///< Released, at its point
  NXMovePhaseHover,     ///< A pointer moved, with nothing pressed
} NXMovePhase;

/**
 * @brief What kind an input event is, and so which class.
 * @ingroup Application
 */
typedef enum {
  NXInputEventKindKey = 0, ///< An NXKeyEvent
  NXInputEventKindMove,    ///< An NXMoveEvent
  NXInputEventKindSensor,  ///< An NXSensorEvent
} NXInputEventKind;

/**
 * @brief What kind of device sent an input event, as picofuse's HID classifies it.
 * @ingroup Application
 */
typedef enum {
  NXInputDeviceKindUnknown = 0, ///< Anything else, or it isn't known
  NXInputDeviceKindKeyboard,    ///< A keyboard
  NXInputDeviceKindMouse,       ///< A mouse
  NXInputDeviceKindJoystick,    ///< A game's buttons or pad, such as a Display Pack's
                                ///< buttons, or a Qw/ST Pad
  NXInputDeviceKindTouchscreen, ///< A touchscreen
  NXInputDeviceKindSensor,      ///< A sensor
} NXInputDeviceKind;

/**
 * @brief What an input sends its target, which is an NXKeyEvent, an NXMoveEvent or an
 * NXSensorEvent: one method can take any of them, and check which it is with
 * -eventKind, and what sent it with -deviceKind.
 * @ingroup Application
 *
 * \code
 * - (void)input:(NXInputEvent *)event {
 *   switch ([event eventKind]) {
 *   case NXInputEventKindKey:
 *     if ([(NXKeyEvent *)event isPressed]) {
 *       ...
 *     }
 *     break;
 *   case NXInputEventKindSensor:
 *     NXLog(@"%@ is %f", [(NXSensorEvent *)event name], [(NXSensorEvent *)event floatValue]);
 *     break;
 *   default:
 *     break;
 *   }
 * }
 * \endcode
 *
 * An event can't change, so any number of threads can use it at once.
 *
 * \headerfile NXInputEvent.h Application/Application.h
 */
@interface NXInputEvent : NXObject {
@private
  id _source;                    ///< What sent it, which is retained
  NXInputDeviceKind _deviceKind; ///< What kind of device sent it
}

/**
 * @brief Returns what kind it is, and so which class.
 */
- (NXInputEventKind)eventKind;

/**
 * @brief Returns what kind of device sent it, such as NXInputDeviceKindJoystick for a
 * game's buttons, so a program can take A from them, and not from a keyboard.
 */
- (NXInputDeviceKind)deviceKind;

/**
 * @brief Returns what sent it, such as an SDLWindow.
 */
- (id)source;

@end

/**
 * @brief A key pressed, held so it repeats, or released.
 * @ingroup Application
 *
 * \headerfile NXInputEvent.h Application/Application.h
 */
@interface NXKeyEvent : NXInputEvent {
@private
  uint16_t _keycode;        ///< picofuse's KEYCODE_ value
  NXKeyModifiers _modifiers; ///< Modifiers held as it happened
  uint8_t _kind;            ///< Pressed, repeated or released
}

/**
 * @brief Returns the key, as one of picofuse's keycodes, such as KEYCODE_A or
 * KEYCODE_ENTER, which name keys rather than the characters they type.
 */
- (uint16_t)keycode;

/**
 * @brief Returns the modifier keys held, and whether Caps Lock is on, as it happened.
 */
- (NXKeyModifiers)modifiers;

/**
 * @brief Returns YES if it was pressed, or is repeating as it's held.
 */
- (BOOL)isPressed;

/**
 * @brief Returns YES if it's held, and repeating.
 */
- (BOOL)isRepeat;

/**
 * @brief Returns YES if it was released.
 */
- (BOOL)isReleased;

@end

/**
 * @brief A mouse button or a finger pressed, moved while it's pressed, or released,
 * or a mouse's pointer moved with nothing pressed, which a touchscreen doesn't send.
 * @ingroup Application
 *
 * A mouse is slot 0. A touchscreen which follows more than one finger gives each a
 * slot of its own, from 0, for as long as it's pressed.
 *
 * \headerfile NXInputEvent.h Application/Application.h
 */
@interface NXMoveEvent : NXInputEvent {
@private
  NXPoint _point;     ///< Where, in pixels
  uint8_t _slot;      ///< Which finger, or 0
  NXMovePhase _phase; ///< Began, moved or ended
}

/**
 * @brief Returns where it is, in pixels from the top left of the display.
 */
- (NXPoint)point;

/**
 * @brief Returns which finger it is, from 0, or 0 for a mouse.
 */
- (uint8_t)slot;

/**
 * @brief Returns whether it began, moved or ended, or is a pointer hovering.
 */
- (NXMovePhase)phase;

@end

/**
 * @brief A sensor's reading of one quantity, such as a temperature, which it sends
 * each time it's read.
 * @ingroup Application
 *
 * A sensor which measures several quantities, such as a BME680, sends one for each.
 *
 * \headerfile NXInputEvent.h Application/Application.h
 */
@interface NXSensorEvent : NXInputEvent {
@private
  NXString *_name; ///< The quantity
  NXString *_unit; ///< Its unit
  float _value;    ///< The reading
}

/**
 * @brief Returns the quantity, such as \@"temp", \@"pressure", \@"humidity" or
 * \@"gas".
 */
- (NXString *)name;

/**
 * @brief Returns its unit, such as \@"C", \@"Pa", \@"%" or \@"ohm".
 */
- (NXString *)unit;

/**
 * @brief Returns the reading, in its unit.
 */
- (float)floatValue;

@end
