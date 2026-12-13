// Plays an 8-second MP3 which is built in, clip.mp3, through a Pimoroni Pico Audio Pack
// on a Pico, or the default sound output on a Mac or Linux, then quits. It prints each
// change, and where it is every second. Ctrl-C quits sooner.
#include "AudioPlayer.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureSignals | NXApplicationFeatureStdioUSB,
                           [AudioPlayer class]);
}
