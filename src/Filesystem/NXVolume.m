#include "NXFilesystem+Private.h"
#include <picofuse/hw.h>
#include <string.h>

// A RAM disk's blocks
#define NXVOLUME_BLOCK_SIZE 512u

///////////////////////////////////////////////////////////////////////////////
// PRIVATE METHODS

// A label as picofuse takes it, where nil's none
static const char *label_of(NXString *label) {
  return label == nil ? NULL : [label cStr];
}

// What readdir finds, gathered into an array
typedef struct {
  NXArray *contents;
  const char *name; // the volume's name in a tree, or NULL
  bool failed;      // an info couldn't be made, or added
} list_t;

static bool list_file(fs_volume_t *volume, const fs_file_t *file, void *userdata) {
  (void)volume;
  list_t *list = (list_t *)userdata;
  NXFileInfo *info = [NXFileInfo infoWithFile:file volumeName:list->name];
  list->failed = info == nil || ![list->contents appendObject:info];
  return !list->failed;
}

@interface NXVolume (Made)
+ (NXVolume *)volumeWithBlock:(hw_block_t *)block type:(NXVolumeType)type label:(NXString *)label;
@end

@implementation NXVolume

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

+ (NXVolume *)volumeWithSize:(size_t)size type:(NXVolumeType)type label:(NXString *)label {
  hw_block_t *block = hw_block_arena_init(NULL, size / NXVOLUME_BLOCK_SIZE, NXVOLUME_BLOCK_SIZE);
  return [self volumeWithBlock:block type:type label:label];
}

+ (NXVolume *)volumeWithImage:(NXString *)path {
  hw_block_t *block = path == nil ? NULL : hw_block_init_device([path cStr], true);
  return [self volumeWithBlock:block type:NXVolumeTypeNone label:nil];
}

+ (NXVolume *)volumeWithImage:(NXString *)path type:(NXVolumeType)type label:(NXString *)label {
  if (type == NXVolumeTypeNone) {
    return nil;
  }
  hw_block_t *block = path == nil ? NULL : hw_block_init_device([path cStr], true);
  return [self volumeWithBlock:block type:type label:label];
}

- (void)dealloc {
  fs_volume_deinit(_volume);
  hw_block_deinit(_block);
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// PROPERTIES

// Each call to picofuse is locked, so a borrowed volume isn't invalidated during one,
// after which its slot in picofuse may be another volume's

- (NXVolumeType)type {
  NXVolumeType type;
  @synchronized(self) {
    type = (NXVolumeType)fs_volume_type(_volume);
  }
  return type;
}

- (NXString *)label {
  char label[FS_VOLUME_LABEL_SIZE];
  BOOL read;
  @synchronized(self) {
    read = fs_volume_label(_volume, label, sizeof(label));
  }
  return read ? [NXString stringWithCString:label] : nil;
}

- (BOOL)setLabel:(NXString *)label {
  BOOL set;
  @synchronized(self) {
    set = fs_volume_set_label(_volume, label_of(label));
  }
  return set;
}

- (uint64_t)size {
  uint64_t total = 0;
  BOOL read;
  @synchronized(self) {
    read = fs_volume_space(_volume, &total, NULL);
  }
  return read ? total : 0;
}

- (uint64_t)freeSize {
  uint64_t free = 0;
  BOOL read;
  @synchronized(self) {
    read = fs_volume_space(_volume, NULL, &free);
  }
  return read ? free : 0;
}

- (NXString *)description {
  static const char *const types[] = {"none", "FAT", "LittleFS"};
  NXVolumeType type = [self type];
  return [NXString stringWithFormat:@"<NXVolume %s %@>",
                                    (unsigned)type < 3 ? types[type] : "none", [self label]];
}

///////////////////////////////////////////////////////////////////////////////
// FILES

- (NXStream *)openFileAtPath:(NXString *)path mode:(NXFileMode)mode {
  sys_iostream_t *stream = NULL;
  if (path != nil) {
    @synchronized(self) {
      stream = fs_file_open(_volume, [path cStr], (sys_iostream_mode_t)mode);
    }
  }
  if (stream == NULL) {
    return nil;
  }
  NXStream *file = [[[NXStream alloc] initWithStream:stream] autorelease];
  if (file == nil) {
    sys_iostream_close(stream);
  }
  return file;
}

- (NXFileInfo *)infoForPath:(NXString *)path {
  return path == nil ? nil : [self infoForPath:[path cStr] volumeName:NULL];
}

- (NXArray *)contentsOfDirectoryAtPath:(NXString *)path {
  return path == nil ? nil : [self contentsOfDirectoryAtPath:[path cStr] volumeName:NULL];
}

- (BOOL)createDirectoryAtPath:(NXString *)path {
  BOOL made = NO;
  if (path != nil) {
    @synchronized(self) {
      made = fs_file_mkdir(_volume, [path cStr], NULL);
    }
  }
  return made;
}

- (BOOL)removeItemAtPath:(NXString *)path {
  BOOL removed = NO;
  if (path != nil) {
    @synchronized(self) {
      removed = fs_file_remove(_volume, [path cStr], NULL);
    }
  }
  return removed;
}

- (BOOL)moveItemAtPath:(NXString *)path toPath:(NXString *)newPath {
  BOOL moved = NO;
  if (path != nil && newPath != nil) {
    @synchronized(self) {
      moved = fs_file_move(_volume, [path cStr], [newPath cStr], NULL);
    }
  }
  return moved;
}

@end

@implementation NXVolume (Made)

// A volume on a block device it owns: mounted, or formatted with a type, or nil, and
// the device released, if it can't be
+ (NXVolume *)volumeWithBlock:(hw_block_t *)block type:(NXVolumeType)type label:(NXString *)label {
  if (block == NULL) {
    return nil;
  }
  fs_volume_t *mounted = type == NXVolumeTypeNone
                             ? fs_volume_init(block)
                             : fs_volume_format(block, (fs_volume_type_t)type, label_of(label));
  NXVolume *volume = mounted == NULL ? nil : [[[self alloc] init] autorelease];
  if (volume == nil) {
    fs_volume_deinit(mounted);
    hw_block_deinit(block);
    return nil;
  }
  volume->_volume = mounted;
  volume->_block = block;
  return volume;
}

@end

@implementation NXVolume (Borrowed)

+ (NXVolume *)volumeOnBlock:(hw_block_t *)block {
  fs_volume_t *mounted = block == NULL ? NULL : fs_volume_init(block);
  NXVolume *volume = mounted == NULL ? nil : [[[self alloc] init] autorelease];
  if (volume == nil) {
    fs_volume_deinit(mounted);
    return nil;
  }
  volume->_volume = mounted; // and no block, which is the caller's
  return volume;
}

- (void)invalidate {
  @synchronized(self) {
    fs_volume_deinit(_volume);
    _volume = NULL;
  }
}

@end

@implementation NXVolume (Tree)

- (NXArray *)contentsOfDirectoryAtPath:(const char *)path volumeName:(const char *)name {
  list_t list = {.contents = [NXArray array], .name = name};
  BOOL read = NO;
  if (list.contents != nil) {
    @synchronized(self) {
      read = fs_file_readdir(_volume, path, list_file, &list);
    }
  }
  return read && !list.failed ? list.contents : nil;
}

- (NXFileInfo *)infoForPath:(const char *)path volumeName:(const char *)name {
  fs_file_t file;
  BOOL read;
  @synchronized(self) {
    read = fs_file_stat(_volume, path, &file);
  }
  return read ? [NXFileInfo infoWithFile:&file volumeName:name] : nil;
}

@end
