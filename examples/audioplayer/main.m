// Plays an 8-second MP3 which is built in, clip.mp3, then quits. It prints each change,
// and where it is every second. Ctrl-C quits sooner.
//
// It plays through the sound output, "audio", in the JSON file here which DEVICES names
// in CMake, or make: the default sound output on a Mac or Linux (host.json, the
// default), or a Pimoroni Pico Audio Pack on a Pimoroni Pico LiPo (picolipo.json) or
// Pico LiPo 2 XL W (picolipo2xl.json).
#include "AudioPlayer.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureSignals | NXApplicationFeatureStdioUSB |
                               NXApplicationFeatureDevices,
                           [AudioPlayer class]);
}
