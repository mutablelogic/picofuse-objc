#include "NXInputEvent+Private.h"
#include <Application/Application.h>
#include <picofuse/hid.h>

// A key event's kind
enum { KEY_PRESSED, KEY_REPEAT, KEY_RELEASED };

// A HID state's modifiers, either side of each
static NXKeyModifiers modifiers(hid_state_t state) {
  NXKeyModifiers m = NXKeyModifierNone;
  if (state & hid_state_shift) {
    m |= NXKeyModifierShift;
  }
  if (state & (hid_state_left_control | hid_state_right_control)) {
    m |= NXKeyModifierControl;
  }
  if (state & (hid_state_left_alt | hid_state_right_alt)) {
    m |= NXKeyModifierAlt;
  }
  if (state & (hid_state_left_meta | hid_state_right_meta | hid_state_left_windows |
               hid_state_right_windows)) {
    m |= NXKeyModifierMeta;
  }
  if (state & hid_state_caps_lock) {
    m |= NXKeyModifierCapsLock;
  }
  return m;
}

@implementation NXInputEvent

- (void)dealloc {
  [_source release];
  [super dealloc];
}

- (NXInputEventKind)eventKind {
  return NXInputEventKindKey;
}

- (id)source {
  return _source;
}

- (NXInputDeviceKind)deviceKind {
  return _deviceKind;
}

@end

@interface NXKeyEvent (Made)
+ (NXInputEvent *)eventWithKeycode:(const hid_keycode_t *)keycode;
@end

@interface NXMoveEvent (Made)
+ (NXInputEvent *)eventWithTouch:(const hid_touch_t *)touch;
@end

@interface NXSensorEvent (Made)
+ (NXInputEvent *)eventWithMetric:(const hid_metric_t *)metric;
@end

// The kind of device which sent an event, from its HID class
static NXInputDeviceKind device_kind(const hid_device_t *device) {
  hid_class_t hid_class = hid_class_unknown;
  hid_device_info(device, NULL, NULL, NULL, &hid_class);
  switch (hid_class) {
  case hid_class_keyboard:
    return NXInputDeviceKindKeyboard;
  case hid_class_mouse:
    return NXInputDeviceKindMouse;
  case hid_class_joystick:
    return NXInputDeviceKindJoystick;
  case hid_class_touchscreen:
    return NXInputDeviceKindTouchscreen;
  case hid_class_sensor:
    return NXInputDeviceKindSensor;
  default:
    return NXInputDeviceKindUnknown;
  }
}

@implementation NXInputEvent (Private)

+ (NXInputEvent *)eventWithHIDEvent:(const hid_event_t *)event source:(id)source {
  NXInputEvent *input = nil;
  if (event->type == hid_event_type_keycode) {
    input = [NXKeyEvent eventWithKeycode:&event->data.keycode];
  } else if (event->type == hid_event_type_touch) {
    input = [NXMoveEvent eventWithTouch:&event->data.touch];
  } else if (event->type == hid_event_type_metric) {
    input = [NXSensorEvent eventWithMetric:&event->data.metric];
  }
  if (input != nil) {
    input->_source = [source retain];
    input->_deviceKind = device_kind(event->device);
  }
  return input;
}

@end

@implementation NXKeyEvent (Made)

+ (NXInputEvent *)eventWithKeycode:(const hid_keycode_t *)keycode {
  NXKeyEvent *key = [[[NXKeyEvent alloc] init] autorelease];
  if (key != nil) {
    key->_keycode = keycode->keycode;
    key->_modifiers = modifiers(keycode->state);
    key->_kind = (keycode->state & hid_state_off)      ? KEY_RELEASED
                 : (keycode->state & hid_state_repeat) ? KEY_REPEAT
                                                       : KEY_PRESSED;
  }
  return key;
}

@end

@implementation NXMoveEvent (Made)

+ (NXInputEvent *)eventWithTouch:(const hid_touch_t *)touch {
  NXMoveEvent *move = [[[NXMoveEvent alloc] init] autorelease];
  if (move != nil) {
    move->_point = NXMakePoint(touch->point.x, touch->point.y);
    move->_slot = touch->slot;
    // A move can be marked pressed too, so it's repeat which says it moved
    move->_phase = (touch->state & hid_state_hover)    ? NXMovePhaseHover
                   : (touch->state & hid_state_off)    ? NXMovePhaseEnded
                   : (touch->state & hid_state_repeat) ? NXMovePhaseMoved
                                                       : NXMovePhaseBegan;
  }
  return move;
}

@end

@implementation NXSensorEvent (Made)

+ (NXInputEvent *)eventWithMetric:(const hid_metric_t *)metric {
  NXSensorEvent *sensor = [[[NXSensorEvent alloc] init] autorelease];
  if (sensor != nil) {
    sensor->_name = [[NXString alloc] initWithCString:metric->name ?: ""];
    sensor->_unit = [[NXString alloc] initWithCString:metric->unit ?: ""];
    sensor->_value = metric->value;
  }
  return sensor;
}

@end

@implementation NXKeyEvent

- (NXInputEventKind)eventKind {
  return NXInputEventKindKey;
}

- (uint16_t)keycode {
  return _keycode;
}

- (NXKeyModifiers)modifiers {
  return _modifiers;
}

- (BOOL)isPressed {
  return _kind != KEY_RELEASED;
}

- (BOOL)isRepeat {
  return _kind == KEY_REPEAT;
}

- (BOOL)isReleased {
  return _kind == KEY_RELEASED;
}

- (NXString *)description {
  return [NXString stringWithFormat:@"<NXKeyEvent %u %s>", (unsigned)_keycode,
                                    _kind == KEY_RELEASED ? "released"
                                    : _kind == KEY_REPEAT ? "repeat"
                                                          : "pressed"];
}

@end

@implementation NXMoveEvent

- (NXInputEventKind)eventKind {
  return NXInputEventKindMove;
}

- (NXPoint)point {
  return _point;
}

- (uint8_t)slot {
  return _slot;
}

- (NXMovePhase)phase {
  return _phase;
}

- (NXString *)description {
  return [NXString stringWithFormat:@"<NXMoveEvent %d,%d %s>", _point.x, _point.y,
                                    _phase == NXMovePhaseBegan   ? "began"
                                    : _phase == NXMovePhaseMoved ? "moved"
                                    : _phase == NXMovePhaseHover ? "hover"
                                                                 : "ended"];
}

@end

@implementation NXSensorEvent

- (void)dealloc {
  [_name release];
  [_unit release];
  [super dealloc];
}

- (NXInputEventKind)eventKind {
  return NXInputEventKindSensor;
}

- (NXString *)name {
  return _name;
}

- (NXString *)unit {
  return _unit;
}

- (float)floatValue {
  return _value;
}

- (NXString *)description {
  return [NXString stringWithFormat:@"<NXSensorEvent %@=%f%@>", _name, (double)_value, _unit];
}

@end
