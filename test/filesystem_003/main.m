// The devices JSON's volumes: NXApplicationMain, with NXApplicationFeatureDevices and
// NXApplicationFeatureFiles, makes the file manager with the volumes the JSON describes,
// in memory, mounted at their keys, which aren't taken for devices, and skips one which
// can't be made, and one whose name can't be mounted, which is released before the
// next, as only two can be mounted at once. On a Presto, "sd" is the slot's, not the
// JSON's.
#include <Application/Application.h>
#include <Devices/Devices.h>
#include <Filesystem/Filesystem.h>
#include <test/test.h>

// Both, as picofuse_objc_executable() links only those a board needs
FS_VOLUME_LINK_FAT();
FS_VOLUME_LINK_LITTLEFS();

static const char devices[] = "{ \"volumes\": {"
                              "  \"scratch\": { \"size\": 32768, \"type\": \"littlefs\" },"
                              "  \"bad\": { \"type\": \"ntfs\" },"
                              "  \"a/b\": { \"size\": 32768, \"type\": \"littlefs\" },"
                              "  \"sd\": { \"size\": 32768, \"type\": \"littlefs\" } } }";

__attribute__((constructor)) static void register_devices(void) {
  NXDeviceManagerRegister("filesystem_003", devices);
}

@interface Controller : NXObject <NXApplicationDelegate>
@end

@implementation Controller
- (void)applicationDidStart:(NXApplication *)application watchdogReset:(BOOL)reset {
  test_stdio_wait();
  (void)reset;
  sys_printf("[TEST] [INIT] %s\n", sys_env_name());
  NXFileManager *files = [application fileManager];
  NXLog(@"[filesystem_003] volumes: %@", [files volumeNames]);
  int status = 1;
  NXVolume *scratch = [files volumeNamed:@"scratch"];
  NXVolume *sd = [files volumeNamed:@"sd"];
#if defined(PRESTO_SD)
  BOOL sdOK = sd == nil || [sd type] != NXVolumeTypeLittleFS; // the slot's card, if it has one
#else
  BOOL sdOK = sd != nil && [sd type] == NXVolumeTypeLittleFS; // the JSON's
#endif
  if (sdOK && scratch != nil && [scratch type] == NXVolumeTypeLittleFS &&
      [files volumeNamed:@"bad"] == nil && [files volumeNamed:@"a/b"] == nil &&
      [[files volumeNames] count] <= 2 && [[application deviceManager] inputs] != nil &&
      [[[application deviceManager] inputs] count] == 0) {
    NXStream *file = [files openFileAtPath:@"/scratch/hello.txt"
                                      mode:NXFileModeWrite | NXFileModeCreate];
    [file writeString:@"hello\n"];
    [file close];
    if ([[files infoForPath:@"/scratch/hello.txt"] size] == 6) {
      status = 2;
    }
  }
  [application terminateWithStatus:status];
}
@end

int main(int argc, char *argv[]) {
  (void)[NXFileManager class]; // linked, as picofuse_objc_executable() does
  int status = NXApplicationMain(argc, argv,
                                 NXApplicationFeatureDevices | NXApplicationFeatureFiles |
                                     TEST_FEATURE_STDIO,
                                 [Controller class]);
  if (status != 2) {
    sys_printf("[PANIC] status %d, not 2\n", status);
    return 1;
  }
  sys_printf("[TEST] [EXIT] %s\n", sys_env_name());
  return 0;
}
