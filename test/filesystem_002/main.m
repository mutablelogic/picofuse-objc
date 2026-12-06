// NXApplicationFeatureFiles: NXApplicationMain makes NXFileManager, found by name, before
// the delegate, which has it as -[NXApplication fileManager], and mounts a volume in
// memory on it, writes a file, and reads it back by its path in the tree.
#include <Application/Application.h>
#include <Filesystem/Filesystem.h>
#include <test/test.h>

// Both, as picofuse_objc_executable() links only those a board needs
FS_VOLUME_LINK_FAT();
FS_VOLUME_LINK_LITTLEFS();

@interface Controller : NXObject <NXApplicationDelegate> {
  BOOL _before; // the file manager was there as it was made
}
@end

@implementation Controller
- (id)init {
  self = [super init];
  _before = [[NXApplication sharedApplication] fileManager] != nil;
  return self;
}

- (void)applicationDidStart:(NXApplication *)application watchdogReset:(BOOL)reset {
  test_stdio_wait();
  (void)reset;
  sys_printf("[TEST] [INIT] %s\n", sys_env_name());
  NXFileManager *files = [application fileManager];
  NXLog(@"[filesystem_002] the board's volumes: %@", [files volumeNames]);
  int status = 1;
  NXVolume *volume = [NXVolume volumeWithSize:64 * 1024 type:NXVolumeTypeLittleFS label:nil];
  if (_before && [files isKindOfClass:[NXFileManager class]] && volume != nil &&
      [files mountVolume:volume named:@"ram"]) {
    NXStream *file = [files openFileAtPath:@"/ram/hello.txt"
                                      mode:NXFileModeWrite | NXFileModeCreate];
    [file writeString:@"hello\n"];
    [file close];
    file = [files openFileAtPath:@"/ram/hello.txt" mode:NXFileModeRead];
    if ([[file readStringWithLength:255] isEqual:@"hello\n"]) {
      status = 2;
    }
    [file close];
  }
  [application terminateWithStatus:status];
}
@end

int main(int argc, char *argv[]) {
  int status =
      NXApplicationMain(argc, argv, NXApplicationFeatureFiles | TEST_FEATURE_STDIO,
                        [Controller class]);
  if (status != 2) {
    sys_printf("[PANIC] status %d, not 2\n", status);
    return 1;
  }
  sys_printf("[TEST] [EXIT] %s\n", sys_env_name());
  return 0;
}
