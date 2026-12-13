// Plays a scale, up and down, on each of four waves in turn, sine, triangle, square and
// saw, plucked, and moving from left to right as it rises, until it's interrupted with
// Ctrl-C. It prints each wave as it starts.
//
// It plays through the sound output, "audio", in the JSON file here which DEVICES names
// in CMake, or make: the default sound output on a Mac or Linux (host.json, the
// default), or a Pimoroni Pico Audio Pack on a Pimoroni Pico LiPo (picolipo.json) or
// Pico LiPo 2 XL W (picolipo2xl.json).
#include "AudioTones.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureSignals | NXApplicationFeatureStdioUSB |
                               NXApplicationFeatureDevices,
                           [AudioTones class]);
}
