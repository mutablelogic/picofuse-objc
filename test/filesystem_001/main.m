// NXVolume and NXFileManager: volumes in memory, LittleFS and FAT, with their types,
// labels and space; a file written and read back, described, listed, moved and removed;
// directories; the tree, with the volumes as its root's directories, paths on each,
// and moving between them refused; the board's volumes, which a file manager releases
// with it; volumes from JSON, in memory, and those which can't be refused; on a Pico,
// flash, formatted when there's nothing on it, then mounted again with what was written,
// also from JSON, and kept when FAT's asked for, and elsewhere refused; and, on a host, a
// disk image formatted, written, and mounted again with what was written, and mounted
// from JSON.
#include <Filesystem/Filesystem.h>
#include <string.h>
#include <picofuse/hw.h>
#include <test/test.h>
#if !defined(SYSTEM_NAME_PICO)
#include <stdio.h>
#include <stdlib.h> // mkstemp, which glibc only declares here
#include <unistd.h>
#endif

// Both, as picofuse_objc_executable() links only those a board needs
FS_VOLUME_LINK_FAT();
FS_VOLUME_LINK_LITTLEFS();

// RAM disks, small enough for an RP2040's heap, of about 180 KB: FAT's at least 96 KB,
// with its partition table, and a LittleFS held with one is smaller. FAT's is made
// first, before what's kept, such as the runtime's caches, breaks up the heap.
#define DISK_SIZE (96u * 1024u)
#define SMALL_SIZE (32u * 1024u)
#define FLASH_SIZE (64u * 1024u)

// Writes a string to a file, and returns whether it was all written
static BOOL write_file(id files, NXString *path, NXString *contents) {
  NXStream *file = [files openFileAtPath:path
                                    mode:NXFileModeWrite | NXFileModeCreate | NXFileModeTruncate];
  if (file == nil) {
    return NO;
  }
  BOOL written = [file writeString:contents] == [contents length];
  [file close];
  return written;
}

// Reads a file, up to 255 bytes
static NXString *read_file(id files, NXString *path) {
  NXStream *file = [files openFileAtPath:path mode:NXFileModeRead];
  NXString *contents = [file readStringWithLength:255];
  [file close];
  return contents;
}

// A volume from JSON, or nil. Its stream's closed, as only a few can be open.
static NXVolume *decode(const char *json) {
  NXStream *stream = [NXStream streamWithBytes:json length:strlen(json)];
  NXArchive *archive = [NXArchive JSONDecoderWithStream:stream];
  NXVolume *volume = [archive decodeObjectOfClass:[NXVolume class] forKey:nil];
  [stream close];
  return [archive failed] ? nil : volume;
}

// Volumes from JSON: in memory, formatted with a type and a label, and those which
// can't be
static void check_json(void) {
#if SIZE_MAX < UINT64_MAX
  // 2^41 + 64 KiB, whose blocks would wrap to 128 where a size_t is 32 bits, and be
  // formatted, first, while there's room for it
  test_assert(decode("{\"size\": 2199023321088, \"type\": \"littlefs\"}") == nil);
#endif
  NXVolume *volume = decode("{\"size\": 98304, \"type\": \"fat\", \"label\": \"JSON\"}");
  test_assert(volume != nil && [volume type] == NXVolumeTypeFAT);
  test_assert_strequal([[volume label] cStr], "JSON");
  volume = decode("{\"size\": 32768, \"type\": \"littlefs\"}");
  test_assert(volume != nil && [volume type] == NXVolumeTypeLittleFS);
  volume = nil; // released with the pool, as only a few can be mounted
  test_assert(decode("{}") == nil);
  test_assert(decode("{\"size\": 65536}") == nil);
  test_assert(decode("{\"type\": \"fat\"}") == nil);
  test_assert(decode("{\"size\": 65536, \"type\": \"ntfs\"}") == nil);
  test_assert(decode("{\"size\": 65536, \"type\": \"fat\", \"image\": \"x.img\"}") == nil);
  test_assert(decode("{\"image\": \"x.img\", \"label\": \"X\"}") == nil);
  test_assert(decode("{\"image\": \"/nonexistent/x.img\"}") == nil);
}

// A volume's files: a file and a directory, at its root
static void check_volume(NXVolume *volume, NXVolumeType type) {
  test_assert(volume != nil);
  test_assert([volume type] == type);
  test_assert_strequal([[volume label] cStr], "SCRATCH");
  test_assert([volume setLabel:@"OTHER"]);
  test_assert_strequal([[volume label] cStr], "OTHER");
  test_assert([volume size] > 0 && [volume size] <= DISK_SIZE);
  uint64_t free = [volume freeSize];
  test_assert(free > 0 && free <= [volume size]);

  // A file, written, read, described and listed
  test_assert(write_file(volume, @"/hello.txt", @"hello\n"));
  test_assert_strequal([read_file(volume, @"/hello.txt") cStr], "hello\n");
  NXFileInfo *info = [volume infoForPath:@"/hello.txt"];
  test_assert(info != nil && ![info isDirectory] && [info size] == 6);
  test_assert_strequal([[info path] cStr], "/hello.txt");
  test_assert_strequal([[info name] cStr], "hello.txt");
  test_assert([volume infoForPath:@"/missing"] == nil);
  test_assert([volume openFileAtPath:@"/missing" mode:NXFileModeRead] == nil);
  test_assert([[volume infoForPath:@"/"] isDirectory]);

  // A directory, with the file moved into it
  test_assert([volume createDirectoryAtPath:@"/notes"]);
  test_assert(![volume createDirectoryAtPath:@"/notes"]);
  test_assert([volume moveItemAtPath:@"/hello.txt" toPath:@"/notes/hello.txt"]);
  test_assert([volume infoForPath:@"/hello.txt"] == nil);
  NXArray *contents = [volume contentsOfDirectoryAtPath:@"/notes"];
  test_assert([contents count] == 1);
  test_assert_strequal([[[contents firstObject] path] cStr], "/notes/hello.txt");
  test_assert([volume contentsOfDirectoryAtPath:@"/notes/hello.txt"] == nil);

  // A directory which isn't empty isn't removed, then is
  test_assert(![volume removeItemAtPath:@"/notes"]);
  test_assert([volume removeItemAtPath:@"/notes/hello.txt"]);
  test_assert([volume removeItemAtPath:@"/notes"]);
  test_assert([[volume contentsOfDirectoryAtPath:@"/"] count] == 0);
  test_assert(![volume removeItemAtPath:@"/"]);
}

// The volumes in a tree
static void check_tree(void) {
  NXFileManager *files = [[[NXFileManager alloc] init] autorelease];
  NXVolume *a = [NXVolume volumeWithSize:SMALL_SIZE type:NXVolumeTypeLittleFS label:nil];
  NXVolume *b = [NXVolume volumeWithSize:DISK_SIZE type:NXVolumeTypeFAT label:nil];
  test_assert(a != nil && b != nil);
  test_assert([files mountVolume:a named:@"a"]);
  test_assert([files mountVolume:b named:@"b"]);
  test_assert(![files mountVolume:b named:@"a"]);
  test_assert(![files mountVolume:b named:@""]);
  test_assert(![files mountVolume:b named:@"x/y"]);
  test_assert(![files mountVolume:b named:@".."]);
  test_assert(![files mountVolume:nil named:@"c"]);
  test_assert([files volumeNamed:@"a"] == a);
  test_assert([[files volumeNames] count] == 2);

  // The root's the volumes, as directories
  NXArray *root = [files contentsOfDirectoryAtPath:@"/"];
  test_assert([root count] == 2);
  test_assert_strequal([[[root objectAtIndex:0] path] cStr], "/a");
  test_assert_strequal([[[root objectAtIndex:1] path] cStr], "/b");
  test_assert([[files infoForPath:@"/"] isDirectory]);
  NXFileInfo *info = [files infoForPath:@"/b"];
  test_assert(info != nil && [info isDirectory]);
  test_assert_strequal([[info path] cStr], "/b");
  test_assert([files infoForPath:@"/c"] == nil);
  test_assert([files infoForPath:@"relative"] == nil);
  test_assert([files infoForPath:nil] == nil);
  test_assert([files infoForPath:@"//b"] == nil);
  test_assert([files contentsOfDirectoryAtPath:@"//"] == nil);
  test_assert([files contentsOfDirectoryAtPath:nil] == nil);

  // Paths on each, in the tree
  test_assert([files createDirectoryAtPath:@"/a/logs"]);
  test_assert(write_file(files, @"/a/logs/today.txt", @"one\n"));
  test_assert(write_file(files, @"/b/today.txt", @"two\n"));
  test_assert_strequal([read_file(files, @"/a/logs/today.txt") cStr], "one\n");
  test_assert_strequal([read_file(a, @"/logs/today.txt") cStr], "one\n");
  NXArray *logs = [files contentsOfDirectoryAtPath:@"/a/logs"];
  test_assert([logs count] == 1);
  test_assert_strequal([[[logs firstObject] path] cStr], "/a/logs/today.txt");
  info = [files infoForPath:@"/b/today.txt"];
  test_assert(info != nil && [info size] == 4);
  test_assert_strequal([[info path] cStr], "/b/today.txt");

  // Moved on a volume, but not between them, and roots aren't removed or opened
  test_assert([files moveItemAtPath:@"/b/today.txt" toPath:@"/b/yesterday.txt"]);
  test_assert(![files moveItemAtPath:@"/b/yesterday.txt" toPath:@"/a/yesterday.txt"]);
  test_assert(![files removeItemAtPath:@"/b"]);
  test_assert(![files removeItemAtPath:@"/"]);
  test_assert([files openFileAtPath:@"/a" mode:NXFileModeRead] == nil);
  test_assert([files removeItemAtPath:@"/b/yesterday.txt"]);

  // Unmounted, it's gone from the tree
  test_assert([files unmountVolumeNamed:@"b"]);
  test_assert(![files unmountVolumeNamed:@"b"]);
  test_assert([files infoForPath:@"/b"] == nil);
  test_assert([[files contentsOfDirectoryAtPath:@"/"] count] == 1);
}

// The board's volumes: on a Presto with a card, its volume, kept after the file manager
// which mounted it is released, is unmounted with it, and its calls fail, and the card's
// mounted again by another. Elsewhere, or without a card, there are none.
static void check_board(void) {
  NXFileManager *files = [[NXFileManager alloc] initWithBoard];
  test_assert(files != nil);
  NXVolume *sd = [[files volumeNamed:@"sd"] retain];
  sys_printf("[filesystem_001] the board's volumes: %s\n", [[[files volumeNames] description] cStr]);
  [files release];
  if (sd != nil) {
    test_assert([sd label] == nil && [sd size] == 0);
    test_assert([sd contentsOfDirectoryAtPath:@"/"] == nil);
    files = [[NXFileManager alloc] initWithBoard];
    test_assert([files volumeNamed:@"sd"] != nil && [files volumeNamed:@"sd"] != sd);
    test_assert([[files volumeNamed:@"sd"] label] != nil);
    [files release];
    [sd release];
  }
}

#if defined(SYSTEM_NAME_PICO)
// Erases the flash a volume of FLASH_SIZE has, so there's nothing on it
static void erase_flash(void) {
  hw_block_t *block = hw_block_init_flash(FLASH_SIZE);
  test_assert(block != NULL);
  size_t step = hw_block_erase_size(block) / hw_block_size(block);
  for (size_t i = 0; i < hw_block_count(block); i += step) {
    test_assert(hw_block_erase(block, i));
  }
  hw_block_deinit(block);
}

// Flash: LittleFS formatted when there's nothing on it, and mounted again, with its
// label and what was written, from JSON too, and kept when FAT's asked for, which
// flash refuses
static void check_flash(void) {
  erase_flash();
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  NXVolume *volume = [NXVolume volumeWithFlash:FLASH_SIZE label:@"FLASH"];
  test_assert(volume != nil && [volume type] == NXVolumeTypeLittleFS);
  test_assert_strequal([[volume label] cStr], "FLASH");
  test_assert([volume size] == FLASH_SIZE);
  test_assert(write_file(volume, @"/kept.txt", @"kept\n"));
  [pool release];

  pool = [[NXAutoreleasePool alloc] init];
  volume = [NXVolume volumeWithFlash:FLASH_SIZE label:@"OTHER"];
  test_assert(volume != nil && [volume type] == NXVolumeTypeLittleFS);
  test_assert_strequal([[volume label] cStr], "FLASH");
  test_assert_strequal([read_file(volume, @"/kept.txt") cStr], "kept\n");
  [pool release];

  pool = [[NXAutoreleasePool alloc] init];
  test_assert(decode("{\"flash\": 65536, \"type\": \"fat\"}") == nil);
  test_assert(decode("{\"flash\": 65536, \"size\": 65536, \"type\": \"littlefs\"}") == nil);
  volume = decode("{\"flash\": 65536}");
  test_assert(volume != nil && [volume type] == NXVolumeTypeLittleFS);
  test_assert_strequal([read_file(volume, @"/kept.txt") cStr], "kept\n");
  [pool release];
}
#else
// Flash is a Pico's
static void check_flash(void) {
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  test_assert([NXVolume volumeWithFlash:FLASH_SIZE label:nil] == nil);
  test_assert(decode("{\"flash\": 65536}") == nil);
  [pool release];
}

// A disk image, formatted, and mounted again with what was written
static void check_image(void) {
  char path[] = "/tmp/filesystem_001_XXXXXX";
  int fd = mkstemp(path);
  test_assert(fd >= 0);
  test_assert(ftruncate(fd, DISK_SIZE) == 0);
  close(fd);

  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  NXString *image = [NXString stringWithCString:path];
  test_assert([NXVolume volumeWithImage:image] == nil); // nothing on it yet
  NXVolume *volume = [NXVolume volumeWithImage:image type:NXVolumeTypeFAT label:@"IMAGE"];
  test_assert(volume != nil);
  test_assert(write_file(volume, @"/kept.txt", @"kept\n"));
  [pool release];

  pool = [[NXAutoreleasePool alloc] init];
  image = [NXString stringWithCString:path];
  volume = [NXVolume volumeWithImage:image];
  test_assert(volume != nil && [volume type] == NXVolumeTypeFAT);
  test_assert_strequal([[volume label] cStr], "IMAGE");
  test_assert_strequal([read_file(volume, @"/kept.txt") cStr], "kept\n");
  [pool release];

  // From JSON
  pool = [[NXAutoreleasePool alloc] init];
  char json[64];
  snprintf(json, sizeof(json), "{\"image\": \"%s\"}", path);
  volume = decode(json);
  test_assert(volume != nil && [volume type] == NXVolumeTypeFAT);
  test_assert_strequal([read_file(volume, @"/kept.txt") cStr], "kept\n");
  [pool release];
  unlink(path);
}
#endif

// Each in a pool of its own, so its volumes are unmounted after it, as only a few can
// be mounted at once
test_main(0) {
  hw_init(); // as NXApplicationMain does, for flash
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  check_volume([NXVolume volumeWithSize:DISK_SIZE type:NXVolumeTypeFAT label:@"SCRATCH"],
               NXVolumeTypeFAT);
  test_assert([NXVolume volumeWithSize:0 type:NXVolumeTypeFAT label:nil] == nil);
  test_assert([NXVolume volumeWithSize:SMALL_SIZE type:NXVolumeTypeNone label:nil] == nil);
  [pool release];
  pool = [[NXAutoreleasePool alloc] init];
  check_volume([NXVolume volumeWithSize:SMALL_SIZE type:NXVolumeTypeLittleFS label:@"SCRATCH"],
               NXVolumeTypeLittleFS);
  [pool release];
  pool = [[NXAutoreleasePool alloc] init];
  check_tree();
  [pool release];
  pool = [[NXAutoreleasePool alloc] init];
  check_board();
  [pool release];
  pool = [[NXAutoreleasePool alloc] init];
  check_json();
  [pool release];
  check_flash();
#if !defined(SYSTEM_NAME_PICO)
  check_image();
#endif
}
