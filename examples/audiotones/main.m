// Plays a chord progression, C, G, A minor and F, over and over, on five voices at
// once, until it's interrupted with Ctrl-C: a triangle for the bass, three squares for
// the chord, spread from left to right, and a plucked sine playing an arpeggio over
// them. It prints each chord as it starts.
//
// It plays through the sound output, "audio", in the JSON file here which DEVICES names
// in CMake, or make: the default sound output on a Mac or Linux (host.json, the
// default), or a Pimoroni Pico Audio Pack on a Pimoroni Pico LiPo (picolipo.json) or
// Pico LiPo 2 XL W (picolipo2xl.json).
#include "AudioTones.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureMulticore | NXApplicationFeatureSignals |
                               NXApplicationFeatureStdioUSB | NXApplicationFeatureDevices,
                           [AudioTones class]);
}
