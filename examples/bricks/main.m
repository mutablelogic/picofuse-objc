// Breaks bricks on a display, until it's interrupted: a ball bounces around, breaking
// the bricks it hits, until they're all gone, and then the wall's built again.
// Dragging, with a mouse or a finger, moves the ball, which stays where it's let go
// for two seconds, and Escape, or closing a window, quits.
//
// The display is the one it's built for (PICO_DISPLAY in CMake, or make), which
// NXDeviceManager makes: a window on a Mac or Linux (sdl), the whole screen on Linux
// without a window system (drm), a Pimoroni Presto, whose touchscreen drags the ball
// (presto), a Pimoroni Pico Display Pack, 1.14" (picodisplay114) or 2.8"
// (picodisplay280), whose LED shows the color of each brick broken, a Pimoroni Inky
// Pack (inkypack), or one of Waveshare's e-paper HATs on a Raspberry Pi
// (waveshare750-mono, or waveshare970-gray4 or waveshare970-mono). On a host without
// one, it's a window, or else the whole screen. devices.json has its settings: a
// Presto at 480x480 and 200 MHz, an Inky Pack's fastest refreshes, and on e-paper, 20
// partial refreshes between full ones. On e-paper, it's black on white, and slower, as
// it's only redrawn a few times a second. A file of settings for this hardware, such as
// { "display": { "vcom": -1.71 } } for the 9.7" HAT, from its cable, is merged over
// them, from PICO_DEVICES in CMake, or on a host, --devices.
//
// On Linux, --input names an input device, such as a touchscreen or a mouse, which
// drags the ball too, and which it has to itself. A mouse's pointer is shown where it
// hovers, and moves at --pointer-speed, over a screen turned as --rotate says, which is
// as the display's "rotate" turns it.
//
// It's in classes of its own: Game plays it, with a Ball and a Wall, and Hardware has
// the input on Linux. It runs a worker on every core, so the ball's moved, dragged and
// drawn at once, and the watchdog, where there's one, resets it if the run loop stops.
#include "Game.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureMulticore | NXApplicationFeatureWatchdog |
                               NXApplicationFeatureSignals | NXApplicationFeatureStdioUSB |
                               NXApplicationFeatureDevices,
                           [Game class]);
}
