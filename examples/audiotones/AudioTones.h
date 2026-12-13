#include <Devices/Devices.h>

// How many notes a chord has
#define AUDIOTONES_CHORD 3

// The Application Delegate, which plays a chord progression on five voices at once: a
// bass, a chord of three, and an arpeggio over them
@interface AudioTones : NXObject <NXApplicationDelegate> {
  NXAudioOutput *_output;
  NXAudioVoice *_bass;                     // A triangle, low
  NXAudioVoice *_chord[AUDIOTONES_CHORD];  // Squares, left to right
  NXAudioVoice *_arpeggio;                 // A sine, plucked
  unsigned _tick;                          // How many eighths it's played
}
@end
