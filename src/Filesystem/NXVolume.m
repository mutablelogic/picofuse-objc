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
- (id)initWithBlock:(hw_block_t *)block type:(NXVolumeType)type label:(NXString *)label;
- (id)initWithBlock:(hw_block_t *)block
               type:(NXVolumeType)type
              label:(NXString *)label
               keep:(BOOL)keep;
+ (NXVolume *)volumeWithBlock:(hw_block_t *)block type:(NXVolumeType)type label:(NXString *)label;
@end

@implementation NXVolume

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

+ (NXVolume *)volumeWithSize:(size_t)size type:(NXVolumeType)type label:(NXString *)label {
  hw_block_t *block = hw_block_init_arena(NULL, size / NXVOLUME_BLOCK_SIZE, NXVOLUME_BLOCK_SIZE);
  return [self volumeWithBlock:block type:type label:label];
}

// Allocated before its flash is reserved, which another reservation would move
+ (NXVolume *)volumeWithFlash:(size_t)size label:(NXString *)label {
  NXVolume *volume = [self alloc];
  if (volume == nil) {
    return nil;
  }
  volume = [volume initWithBlock:hw_block_init_flash(size)
                            type:NXVolumeTypeLittleFS
                           label:label
                            keep:YES];
  return [volume autorelease];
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

// From JSON: an image, by its path, which is mounted, a size and a type, which is
// formatted, in memory, or flash, by its size, which is kept if it's the type, LittleFS
// if there's none; with a label, if there's one
- (id)initWithArchive:(NXArchive *)archive {
  NXString *image = [archive decodeObjectOfClass:[NXString class] forKey:@"image"];
  uint64_t size = [archive decodeUnsignedInt64ForKey:@"size"];
  uint64_t flash = [archive decodeUnsignedInt64ForKey:@"flash"];
  NXString *name = [archive decodeObjectOfClass:[NXString class] forKey:@"type"];
  NXString *label = [archive decodeObjectOfClass:[NXString class] forKey:@"label"];
  NXVolumeType type = NXVolumeTypeNone;
  if ([name isEqual:@"fat"]) {
    type = NXVolumeTypeFAT;
  } else if ([name isEqual:@"littlefs"]) {
    type = NXVolumeTypeLittleFS;
  } else if (name != nil) {
    [archive failWithReason:[NXString stringWithFormat:@"type is %@, not fat or littlefs", name]];
  }
  BOOL isImage = image != nil && size == 0 && flash == 0 && name == nil && label == nil;
  BOOL isFlash = flash != 0 && image == nil && size == 0;
  if (![archive failed] && !isImage && !isFlash &&
      (image != nil || flash != 0 || size == 0 || name == nil)) {
    [archive failWithReason:@"it's an image, a size and a type, or flash"];
  }
  if (![archive failed] && (size / NXVOLUME_BLOCK_SIZE > SIZE_MAX || flash > SIZE_MAX)) {
    [archive failWithReason:[NXString stringWithFormat:@"size is %llu, too large",
                                                       (unsigned long long)(size | flash)]];
  }
  if ([archive failed]) {
    [self release];
    return nil;
  }
  if (isFlash) {
    self = [self initWithBlock:hw_block_init_flash((size_t)flash)
                          type:name == nil ? NXVolumeTypeLittleFS : type
                         label:label
                          keep:YES];
    if (self == nil) {
      [archive failWithReason:@"there's no flash for it, or it can't be formatted"];
    }
    return self;
  }

  // Released with the volume, or if it can't be mounted
  hw_block_t *block =
      isImage ? hw_block_init_device([image cStr], true)
              : hw_block_init_arena(NULL, (size_t)(size / NXVOLUME_BLOCK_SIZE), NXVOLUME_BLOCK_SIZE);
  if (block == NULL) {
    [archive failWithReason:isImage ? @"its image can't be opened" : @"there isn't the memory"];
    [self release];
    return nil;
  }
  self = [self initWithBlock:block type:type label:label];
  if (self == nil) {
    [archive failWithReason:isImage ? @"its image has no filesystem it reads"
                                    : @"it can't be formatted"];
  }
  return self;
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  [archive failWithReason:@"a volume can't be written"];
  return NO;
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
- (id)initWithBlock:(hw_block_t *)block type:(NXVolumeType)type label:(NXString *)label {
  return [self initWithBlock:block type:type label:label keep:NO];
}

// Mounted, with no type; formatted, with one; or, to keep it, mounted if it's that
// type, and formatted if it isn't, which is logged, as what was there is lost
- (id)initWithBlock:(hw_block_t *)block
               type:(NXVolumeType)type
              label:(NXString *)label
               keep:(BOOL)keep {
  self = [super init];
  fs_volume_t *mounted = NULL;
  if (self != nil && block != NULL) {
    if (type == NXVolumeTypeNone || keep) {
      mounted = fs_volume_init(block);
    }
    if (mounted != NULL && type != NXVolumeTypeNone &&
        fs_volume_type(mounted) != (fs_volume_type_t)type) {
      NXLog(@"NXVolume: %@ is formatted again, as it's another filesystem",
            label != nil ? label : @"a volume");
      fs_volume_deinit(mounted);
      mounted = NULL;
    } else if (mounted == NULL && keep) {
      NXLog(@"NXVolume: %@ is formatted, as there's no filesystem on it to mount",
            label != nil ? label : @"a volume");
    }
    if (mounted == NULL && type != NXVolumeTypeNone) {
      mounted = fs_volume_format(block, (fs_volume_type_t)type, label_of(label));
    }
  }
  if (mounted == NULL) {
    hw_block_deinit(block);
    [self release];
    return nil;
  }
  _volume = mounted;
  _block = block;
  return self;
}

+ (NXVolume *)volumeWithBlock:(hw_block_t *)block type:(NXVolumeType)type label:(NXString *)label {
  NXVolume *volume = [self alloc];
  if (volume == nil) {
    hw_block_deinit(block);
    return nil;
  }
  return [[volume initWithBlock:block type:type label:label] autorelease];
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
