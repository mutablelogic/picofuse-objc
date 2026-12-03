// Breaks bricks on a display, until it's interrupted: a ball bounces around, breaking
// the bricks it hits, until they're all gone, and then the wall's built again.
// Dragging, with a mouse or a finger, moves the ball, which stays where it's let go
// for two seconds, and Escape, or closing a window, quits.
//
// The display is the one it's built for (PICO_DISPLAY in CMake, or make): a window on
// a Mac or Linux (sdl), the whole screen on Linux without a window system (drm), a
// Pimoroni Presto at 480x480 and 200 MHz, whose touchscreen drags the ball (presto), a
// Pimoroni Pico Display Pack, 1.14" (picodisplay114) or 2.8" (picodisplay280), whose
// LED shows the color of each brick broken, a Pimoroni Inky Pack (inkypack), or one of
// Waveshare's e-paper HATs on a Raspberry Pi (waveshare750-mono, or waveshare970-gray4
// or waveshare970-mono, with --vcom from its cable). On a host without one, it's a window, or else the whole
// screen, or the one --display names, sdl or drm. On e-paper, it's black on white, and
// slower, as it's only redrawn a few times a second.
//
// On Linux, --input names an input device, such as a touchscreen or a mouse, which
// drags the ball too, and which it has to itself, and --rotate turns the screen, for
// one which is mounted turned, which a mouse's pointer moves over the way it's seen,
// at --pointer-speed. A mouse's pointer is shown where it hovers.
//
// It's in classes of its own: Game plays it, with a Ball and a Wall, and Hardware
// has the display it's built for. It runs a worker on every core, so the ball's moved,
// dragged and drawn at once, and the watchdog, where there's one, resets it if the run
// loop stops.
#include "Game.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureMulticore | NXApplicationFeatureWatchdog |
                               NXApplicationFeatureSignals | NXApplicationFeatureStdioUSB,
                           [Game class]);
}
