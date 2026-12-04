// What devices share: decoding their settings, and sending their input to a target
#pragma once
#include "../Application/NXEventSource+Private.h"
#include "../Application/NXInputEvent+Private.h"
#include "NXMethod+Private.h"
#include <Devices/Devices.h>
#include <picofuse/hid.h>
#include <runtime/gcc/runtime.h>

// An unsigned setting, or a default if it isn't there. One more than the most it can be
// fails the archive, so the device isn't made with the wrong value.
static inline uint32_t NXDisplaySetting(NXArchive *archive, NXString *key, uint32_t fallback,
                                        uint32_t most) {
  if (![archive containsKey:key]) {
    return fallback;
  }
  uint32_t value = [archive decodeUnsignedInt32ForKey:key];
  if (value > most) {
    [archive failWithReason:[NXString stringWithFormat:@"%@ is %u, more than %u", key,
                                                       (unsigned)value, (unsigned)most]];
    return fallback;
  }
  return value;
}

// YES if a target can be sent input with a selector, which has one object as its
// argument, or the target is nil
static inline BOOL NXDeviceTargetIsValid(id target, SEL selector) {
  if (target == nil) {
    return YES;
  }
  if (selector == NULL || NXMethodArguments(selector) != 1) {
    return NO;
  }
  const char *types = object_getMethodTypes(target, selector);
  return types != NULL && NXMethodReturnsScalar(types) && NXMethodTakesObject(types);
}

// Sends a HID event to a target as an NXInputEvent from a source, if it's one
static inline void NXDeviceSendInput(id target, SEL selector, hid_event_t *event, id source) {
  NXInputEvent *input = target == nil ? nil : [NXInputEvent eventWithHIDEvent:event source:source];
  if (input != nil) {
    void (*imp)(void) = (void (*)(void))objc_msg_lookup(target, selector);
    ((void (*)(id, SEL, id))imp)(target, selector, input);
  }
}

// Deregisters the HID devices registered with an owner as their userdata, such as a
// pack's buttons
static inline void NXDeviceDeregister(hid_t *hid, id owner) {
  hid_device_t *device = hid_device_next(NULL);
  while (device != NULL) {
    hid_device_t *next = hid_device_next(device);
    if (hid_device_userdata(device) == (void *)owner) {
      hid_deregister(hid, device);
    }
    device = next;
  }
}
