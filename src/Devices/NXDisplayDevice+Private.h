// What display devices share, to decode their settings
#pragma once
#include <Devices/Devices.h>

// An unsigned setting, or a default if it isn't there
static inline uint32_t NXDisplaySetting(NXArchive *archive, NXString *key, uint32_t fallback) {
  return [archive containsKey:key] ? [archive decodeUnsignedInt32ForKey:key] : fallback;
}
