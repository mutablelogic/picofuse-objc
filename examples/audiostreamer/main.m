// Plays an internet radio station's MP3 stream until it's interrupted: FIP, from Radio
// France, or the http:// URL given on the command line, such as
//
//   audiostreamer http://icecast.radiofrance.fr/fip-midfi.mp3
//
// It's plain HTTP only, without redirects. It plays through a Pimoroni Pico Audio Pack
// on a Pico W, after joining the Wi-Fi network named by WIFI_SSID, with WIFI_PASSWORD,
// from the build's environment, and STREAMER_URL, if that's set, is the station. On a
// Mac or Linux it plays through the default sound output. It prints each change, and
// how long it's played every ten seconds. Ctrl-C quits.
#include "AudioStreamer.h"

int main(int argc, char *argv[]) {
  return NXApplicationMain(argc, argv,
                           NXApplicationFeatureSignals | NXApplicationFeatureStdioUSB,
                           [AudioStreamer class]);
}
