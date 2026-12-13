#include <Devices/Devices.h>
#include <Network/Network.h>

// The Application Delegate, which joins Wi-Fi on a Pico W, looks up the station, asks
// it for its stream, and plays it
@interface AudioStreamer : NXObject <NXApplicationDelegate> {
  NXString *_host;         // The station's host name
  NXString *_path;         // Its stream's path
  uint16_t _port;          // Its port
  BOOL _looking;           // Whether it's being looked up, which is once
  NXAudioOutput *_output;  // The sound output
  NXAudioPlayer *_player;  // Its player
}
@end
