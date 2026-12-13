#include <Devices/Devices.h>

// The Application Delegate, which plays the clip, prints each change and where it is
// every second, and quits once it's ended or failed
@interface AudioPlayer : NXObject <NXApplicationDelegate> {
  NXAudioOutput *_output;
  NXAudioPlayer *_player;
}
@end
