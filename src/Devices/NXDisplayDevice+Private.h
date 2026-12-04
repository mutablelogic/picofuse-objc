// What display devices share, to decode their settings
#pragma once
#include <Devices/Devices.h>

// An unsigned setting, or a default if it isn't there. One more than the most it can be
// fails the archive, so the display isn't made with the wrong value.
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
