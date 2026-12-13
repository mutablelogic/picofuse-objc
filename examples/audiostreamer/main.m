// Plays an internet radio station's MP3 stream until it's interrupted: FIP, from Radio
// France, or the http:// URL given on the command line, such as
//
//   audiostreamer http://icecast.radiofrance.fr/fip-midfi.mp3
//
// It's plain HTTP only, without redirects. It prints each change, and how long it's
// played every ten seconds. Ctrl-C quits.
//
// It plays through the sound output, "audio", in the JSON file here which DEVICES names
// in CMake, or make: the default sound output on a Mac or Linux (host.json, the
// default), or a Pimoroni Pico Audio Pack on a Pimoroni Pico LiPo 2 XL W
// (picolipo2xl.json). On a Pico W, it joins the Wi-Fi network named by WIFI_SSID, with
// WIFI_PASSWORD, from the build's environment, first, and STREAMER_URL, if that's set,
// is the station.
#include "AudioStreamer.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureMulticore | NXApplicationFeatureSignals |
                               NXApplicationFeatureStdioUSB | NXApplicationFeatureDevices,
                           [AudioStreamer class]);
}
