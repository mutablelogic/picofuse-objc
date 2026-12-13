// The devices JSON's "audio": NXApplicationMain, with NXApplicationFeatureDevices, makes
// the first sound output of a list which can be had, skipping one whose settings are
// wrong: a Pimoroni Pico Audio Pack on a Pico, at 44.1 kHz in stereo, or else SDLAudio
// on a host, at 48 kHz in mono, with SDL's dummy driver. "audio" isn't taken for an
// input device. Without SDL on a host, there's no output, and nothing more to test.
#include <Application/Application.h>
#include <Devices/Devices.h>
#include <test/test.h>
#if !defined(SYSTEM_NAME_PICO)
#include <stdlib.h>
#endif

static const char devices[] = "{ \"audio\": ["
                              "  { \"@class\": \"SDLAudio\", \"channels\": 3 },"
                              "  { \"@class\": \"PimoroniAudioPack\" },"
                              "  { \"@class\": \"SDLAudio\", \"rate\": 48000, \"channels\": 1 } ] }";

__attribute__((constructor)) static void register_devices(void) {
  NXDeviceManagerRegister("devices_004", devices);
}

@interface Controller : NXObject <NXApplicationDelegate>
@end

@implementation Controller
- (void)applicationDidStart:(NXApplication *)application watchdogReset:(BOOL)reset {
  test_stdio_wait();
  (void)reset;
  sys_printf("[TEST] [INIT] %s\n", sys_env_name());
  NXDeviceManager *manager = [application deviceManager];
  NXAudioOutput *audio = [manager audio];
  sys_printf("[devices_004] audio is %s\n", audio == nil ? "none" : object_getClassName(audio));
  int status = 1;
  if (manager != nil && [[manager inputs] count] == 0) {
#if defined(SYSTEM_NAME_PICO)
    if ([audio isKindOfClass:[PimoroniAudioPack class]] && [audio channels] == 2 &&
        [audio rate] > 44100 * 999 / 1000 && [audio rate] < 44100 * 1001 / 1000) {
      status = 2;
    }
#else
    if (audio == nil) {
      // Only where there's no SDL
      SDLAudio *sdl = [SDLAudio audio];
      sys_printf("[devices_004] no audio output, %s SDL\n", sdl == nil ? "without" : "with");
      status = sdl == nil ? 2 : 1;
    } else if ([audio isKindOfClass:[SDLAudio class]] && [audio channels] == 1 &&
               [audio rate] == 48000) {
      status = 2;
    }
#endif
  }
  [application terminateWithStatus:status];
}
@end

int main(int argc, char *argv[]) {
#if !defined(SYSTEM_NAME_PICO)
  setenv("SDL_AUDIO_DRIVER", "dummy", 1);
#endif
  (void)[SDLAudio class]; // linked, as picofuse_objc_executable() does
  (void)[PimoroniAudioPack class];
  int status = NXApplicationMain(argc, argv, NXApplicationFeatureDevices | TEST_FEATURE_STDIO,
                                 [Controller class]);
  if (status != 2) {
    sys_printf("[PANIC] status %d, not 2\n", status);
    return 1;
  }
  sys_printf("[TEST] [EXIT] %s\n", sys_env_name());
  return 0;
}
