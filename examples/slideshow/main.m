// Shows the JPEGs on an SD card, one after another, until it's interrupted: each is
// fitted to the display, at its size or 1/2, 1/4 or 1/8 of it, and centered on black.
// It moves on every eight seconds, and a tap or a click on the display's right half
// moves on at once, and on its left half goes back, as do the arrow keys. Escape, or
// closing a window, quits.
//
// The JPEGs are the files ending .jpg or .jpeg at the top of the card, in the order of
// their names. Progressive JPEGs can't be read: they're skipped, with a message. The
// card can be swapped while it runs, and what's on it is shown within a second, with
// a tone, high as it goes in and low as it comes out, on a Presto.
//
// Photos are best made the display's size first, as all of each is read however small
// it's shown, and saved once, with full-resolution color (4:4:4), as the decoder repeats
// each color sample of 4:2:0 across its pixels, which shows at edges: from a PPM, say,
// with libjpeg's `cjpeg -quality 92 -sample 1x1 photo.ppm > photo.jpg`.
//
// The display is the one it's built for, which NXDeviceManager makes, as a JSON file
// here describes it, which DEVICES names in CMake, or make: a Pimoroni Presto
// (presto.json), whose SD card slot is the card, or a window on a Mac or Linux
// (host.json, the default), where the card is a FAT disk image, sd.img, in the
// directory it's run from, such as a copy of a card made with dd.
#include "Slideshow.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureMulticore | NXApplicationFeatureSignals |
                               NXApplicationFeatureStdioUSB | NXApplicationFeatureDevices |
                               NXApplicationFeatureFiles,
                           [Slideshow class]);
}
