#include <Devices/Devices.h>

// How many waves it plays in turn
#define AUDIOTONES_WAVES 4

// The Application Delegate, which plays a note every so often, on a voice for each wave
@interface AudioTones : NXObject <NXApplicationDelegate> {
  NXAudioOutput *_output;
  NXAudioVoice *_voices[AUDIOTONES_WAVES];
  unsigned _note; // How many notes it's played
}
@end
