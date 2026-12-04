// The hardware which isn't the display, which NXDeviceManager makes (see host.json...):
// on Linux, an input device, with its flags.
#pragma once
#include <Devices/Devices.h>

@interface Hardware : NXObject

// The flags for the input on Linux: --input, --rotate and --pointer-speed
+ (NXArray *)commandLineFlags;

// The Linux input device --input names, such as a touchscreen or a mouse, which is
// attached, sending its events to the target as -input:, or nil if none's named
+ (id)inputWithFlags:(NXMap *)flags display:(NXDisplay *)display target:(id)target;

@end
