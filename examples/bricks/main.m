// Breaks bricks on a display, until it's interrupted: a ball bounces around, breaking
// the bricks it hits, until they're all gone, and then the wall's built again.
// Dragging, with a mouse or a finger, moves the ball, which stays where it's let go
// for two seconds. The arrow keys nudge it, and Escape, or closing a window, quits.
//
// The display is the one it's built for, which NXDeviceManager makes, as a JSON file
// here describes it, with its board and settings, which DEVICES names in CMake, or
// make: a window, or else the whole screen without a window system, on a Mac or Linux
// (host.json, the default), a Pimoroni Presto at 480x480 and 200 MHz, whose
// touchscreen drags the ball (presto.json), a Pimoroni Pico Display Pack, 1.14"
// (picodisplay114.json) or 2.8" (picodisplay280.json), whose LED shows the color of
// each brick broken, a Pimoroni Inky Pack (inkypack.json), or one of Waveshare's
// e-paper HATs on a Raspberry Pi (waveshare750.json or waveshare970.json, with the
// VCOM from its cable). On e-paper, it's black on white, and slower, as it's only
// redrawn a few times a second. On a host, --devices names a file of settings for this
// hardware, which is merged over it, such as { "display": { "vcom": -1.71 } }.
//
// On Linux, a LinuxInput in the file, such as a touchscreen or a mouse, drags the ball
// too: { "mouse": { "@class": "LinuxInput", "path": "/dev/input/event0" } }. A mouse's
// pointer is shown where it hovers. waveshare970-keyboard.json adds a keyboard and a
// mouse to the 9.7" HAT: set their paths for yours (see /proc/bus/input/devices).
//
// A Pimoroni Qw/ST Pad on the board's I2C connector nudges the ball with its D-pad,
// A and X up, and B and Y down, as a Display Pack's buttons do:
// { "pad": { "@class": "QwSTPad" } }. picolipo-pad.json has a Pimoroni Pico LiPo with
// a 1.14" Display Pack and a pad.
//
// It's in classes of its own: Game plays it, with a Ball and a Wall. It runs a worker on every core, so the ball's moved, dragged and
// drawn at once, and the watchdog, where there's one, resets it if the run loop stops.
#include "Game.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureMulticore | NXApplicationFeatureWatchdog |
                               NXApplicationFeatureSignals | NXApplicationFeatureStdioUSB |
                               NXApplicationFeatureDevices,
                           [Game class]);
}
