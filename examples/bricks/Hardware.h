// The hardware it's built for: the display PICO_DISPLAY names (see definitions.cmake),
// which is the only one linked, its flags, and on Linux, an input device.
#pragma once
#include <Devices/Devices.h>

@interface Hardware : NXObject

// The flags for the display and input: --display with both a window and the whole
// screen, --vcom for Waveshare's 9.7inch HAT, and on Linux, --input, --rotate and
// --pointer-speed
+ (NXArray *)commandLineFlags;

// The display, with its own keyboard and mouse, or touchscreen, if it has them, sent
// to the target as -input:, or nil, with what to check logged
+ (NXDisplay *)displayWithFlags:(NXMap *)flags target:(id)target;

// YES for e-paper, which is slow to change, and draws black on white
+ (BOOL)isPaper;

// The display's own LED, if it has one
+ (NXLight *)lightOfDisplay:(NXDisplay *)display;

// The Linux input device --input names, such as a touchscreen or a mouse, which is
// attached, sending its events to the target as -input:, or nil if none's named
+ (id)inputWithFlags:(NXMap *)flags display:(NXDisplay *)display target:(id)target;

@end
