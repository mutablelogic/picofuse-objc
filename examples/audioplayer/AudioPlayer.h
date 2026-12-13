#include <Devices/Devices.h>

// The Application Delegate, which plays the clip over and over, prints each change and
// where it is every second, and quits if it fails
@interface AudioPlayer : NXObject <NXApplicationDelegate> {
  NXAudioOutput *_output;
  NXAudioPlayer *_player;
  unsigned _plays; // How many times it's been played
}
@end
