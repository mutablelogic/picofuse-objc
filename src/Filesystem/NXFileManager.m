#include "../Application/NXApplication+Private.h"
#include "NXFilesystem+Private.h"
#include <string.h>
#if defined(NXFILEMANAGER_PRESTO_SD)
#include <picofuse/dev/pimoroni/presto.h>
#endif

// The name the board's SD card slot's volume is mounted at
#define SLOT_NAME @"sd"

// The devices JSON's key for its volumes
#define VOLUMES_KEY @"volumes"

// What's happened in the slot since it was last polled, as bits
#define SLOT_INSERTED (1u << 0)
#define SLOT_REMOVED (1u << 1)

// How long a card's tried for, each poll, before it's given up on, in ms, as its first
// reads can fail as it's inserted
#define SLOT_TRY_MS 1000u

///////////////////////////////////////////////////////////////////////////////
// PRIVATE METHODS

// A path in the tree, split into its volume's name and its path on the volume, which
// is "/" for the volume's root
typedef struct {
  char name[FS_PATH_MAX + 1];
  const char *path; // in the path split, or "/"
} split_t;

// NO if it isn't absolute, or starts with "//"; the root's name is empty
static BOOL split(NXString *path, split_t *out) {
  const char *s = path == nil ? NULL : [path cStr];
  if (s == NULL || s[0] != '/') {
    return NO;
  }
  const char *name = s + 1;
  const char *slash = strchr(name, '/');
  size_t length = slash == NULL ? strlen(name) : (size_t)(slash - name);
  if (length > FS_PATH_MAX || (length == 0 && slash != NULL)) {
    return NO;
  }
  memcpy(out->name, name, length);
  out->name[length] = '\0';
  out->path = slash == NULL || slash[1] == '\0' ? "/" : slash;
  return YES;
}

// A name a volume can be mounted at
static BOOL valid_name(NXString *name) {
  const char *s = name == nil ? NULL : [name cStr];
  return s != NULL && s[0] != '\0' && strchr(s, '/') == NULL && strcmp(s, ".") != 0 &&
         strcmp(s, "..") != 0 && strlen(s) <= FS_PATH_MAX;
}

@interface NXFileManager (Volumes)
- (NXVolume *)volumeForPath:(NXString *)path split:(split_t *)at;
- (BOOL)mountSlot;
- (void)unmountSlot;
- (void)mountDevicesVolumes;
@end

#if defined(NXFILEMANAGER_PRESTO_SD)
// The file manager with the board's slot, which isn't retained, and what's happened
// in it, from picofuse's callback, which can be from a read or write of a volume on it,
// which isn't to be unmounted then: so it's polled by the run loop, which remounts it
static NXFileManager *slot_files = nil;
static sys_atomic_t slot_events = {0};
static uint64_t slot_since = 0; // when it first couldn't be, or 0; on worker 0

static void slot_changed(hw_block_t *slot, hw_sdcard_status_t status, const void *userdata) {
  (void)slot;
  (void)userdata;
  if (status & hw_sdcard_inserted) {
    sys_atomic_set_bits(&slot_events, SLOT_INSERTED);
  }
  if (status & hw_sdcard_removed) {
    sys_atomic_set_bits(&slot_events, SLOT_REMOVED);
  }
}

static void poll_slot(void) {
  uint32_t events = sys_atomic_get(&slot_events);
  if (events == 0 || !sys_atomic_compare_swap(&slot_events, &events, 0)) {
    return;
  }
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  BOOL mounted;
  @synchronized([NXFileManager class]) {
    mounted = slot_files == nil || [slot_files mountSlot];
  }
  uint64_t now = sys_timestamp_ms();
  if (mounted) {
    slot_since = 0;
  } else if (slot_since == 0 || now - slot_since < SLOT_TRY_MS) {
    slot_since = slot_since == 0 ? now : slot_since;
    sys_atomic_set_bits(&slot_events, SLOT_INSERTED); // tried again next poll
  } else {
    slot_since = 0;
    NXLog(@"NXFileManager: the card in the SD card slot can't be mounted");
  }
  [pool release];
}
#endif

@implementation NXFileManager

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

- (id)init {
  self = [super init];
  if (self != nil) {
    _volumes = [[NXMap alloc] init];
    if (_volumes == nil) {
      [self release];
      return nil;
    }
  }
  return self;
}

- (id)initWithBoard {
  self = [self init];
  [self mountDevicesVolumes];
#if defined(NXFILEMANAGER_PRESTO_SD)
  if (self != nil) {
    @synchronized(NXApplicationHardwareLock()) {
      _slot = dev_presto_sdcard_init();
    }
  }
  if (self != nil && _slot != NULL) {
    @synchronized([NXFileManager class]) {
      slot_files = self;
    }
    hw_sdcard_set_callback(_slot, slot_changed, NULL);
    if (!NXApplicationAddPoll(poll_slot)) {
      NXLog(@"NXFileManager: cards swapped in the SD card slot won't be mounted");
    }
    if (![self mountSlot]) {
      sys_atomic_set_bits(&slot_events, SLOT_INSERTED); // tried again as it runs
    }
  }
#endif
  return self;
}

- (void)dealloc {
#if defined(NXFILEMANAGER_PRESTO_SD)
  // The slot's volume's unmounted, whatever else has it, then the slot's released
  // while the hardware isn't polled, as picofuse polls it
  if (_slot != NULL) {
    @synchronized([NXFileManager class]) {
      slot_files = nil;
      [self unmountSlot];
    }
    @synchronized(NXApplicationHardwareLock()) {
      hw_sdcard_set_callback(_slot, NULL, NULL);
      dev_presto_sdcard_deinit(_slot);
    }
  }
#endif
  [_volumes release];
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// VOLUMES

- (BOOL)mountVolume:(NXVolume *)volume named:(NXString *)name {
  if (volume == nil || !valid_name(name)) {
    return NO;
  }
  BOOL mounted = NO;
  @synchronized(self) {
    if ([_volumes objectForKey:name] == nil) {
      mounted = [_volumes setObject:volume forKey:name];
    }
  }
  return mounted;
}

- (BOOL)unmountVolumeNamed:(NXString *)name {
  NXVolume *volume;
  @synchronized(self) {
    volume = name == nil ? nil : [[_volumes objectForKey:name] retain];
    if (volume != nil) {
      [_volumes removeObjectForKey:name];
    }
  }
  [volume release]; // outside the lock, as it's unmounted if this was the last
  return volume != nil;
}

- (NXVolume *)volumeNamed:(NXString *)name {
  NXVolume *volume;
  @synchronized(self) {
    volume = name == nil ? nil : [[_volumes objectForKey:name] retain];
  }
  return [volume autorelease];
}

- (NXArray *)volumeNames {
  NXArray *names;
  @synchronized(self) {
    names = [_volumes allKeys];
  }
  [names sortUsingSelector:@selector(compare:)];
  return names;
}

///////////////////////////////////////////////////////////////////////////////
// FILES

- (NXStream *)openFileAtPath:(NXString *)path mode:(NXFileMode)mode {
  split_t at;
  NXVolume *volume = [self volumeForPath:path split:&at];
  if (volume == nil || strcmp(at.path, "/") == 0) {
    return nil;
  }
  return [volume openFileAtPath:[NXString stringWithCString:at.path] mode:mode];
}

- (NXFileInfo *)infoForPath:(NXString *)path {
  split_t at;
  if (split(path, &at) && at.name[0] == '\0') {
    return [NXFileInfo directoryWithPath:@"/"];
  }
  NXVolume *volume = [self volumeForPath:path split:&at];
  return volume == nil ? nil : [volume infoForPath:at.path volumeName:at.name];
}

- (NXArray *)contentsOfDirectoryAtPath:(NXString *)path {
  split_t at;
  if (split(path, &at) && at.name[0] == '\0') {
    NXArray *contents = [NXArray array];
    for (NXString *name in [self volumeNames]) {
      [contents appendObject:[NXFileInfo
                                 directoryWithPath:[NXString stringWithFormat:@"/%@", name]]];
    }
    return contents;
  }
  NXVolume *volume = [self volumeForPath:path split:&at];
  return volume == nil ? nil : [volume contentsOfDirectoryAtPath:at.path volumeName:at.name];
}

- (BOOL)createDirectoryAtPath:(NXString *)path {
  split_t at;
  NXVolume *volume = [self volumeForPath:path split:&at];
  return volume != nil && [volume createDirectoryAtPath:[NXString stringWithCString:at.path]];
}

- (BOOL)removeItemAtPath:(NXString *)path {
  split_t at;
  NXVolume *volume = [self volumeForPath:path split:&at];
  return volume != nil && strcmp(at.path, "/") != 0 &&
         [volume removeItemAtPath:[NXString stringWithCString:at.path]];
}

- (BOOL)moveItemAtPath:(NXString *)path toPath:(NXString *)newPath {
  split_t from, to;
  NXVolume *volume = [self volumeForPath:path split:&from];
  if (volume == nil || !split(newPath, &to) || strcmp(from.name, to.name) != 0) {
    return NO;
  }
  return [volume moveItemAtPath:[NXString stringWithCString:from.path]
                         toPath:[NXString stringWithCString:to.path]];
}

@end

@implementation NXFileManager (Volumes)

// The devices JSON's volumes, from the application's device manager, which is found
// by -devices, as Filesystem doesn't link Devices: each is mounted at its key, or
// logged. They're made in a pool of their own, so they're only the file manager's.
- (void)mountDevicesVolumes {
  id devices = [[NXApplication sharedApplication] deviceManager];
  SEL selector = @selector(devices);
  if (devices == nil || ![devices respondsToSelector:selector]) {
    return;
  }
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  void (*imp)(void) = (void (*)(void))objc_msg_lookup(devices, selector);
  NXMap *all = ((NXMap * (*)(id, SEL)) imp)(devices, selector);
  id volumes = [all objectForKey:VOLUMES_KEY];
  if (volumes != nil && ![volumes isKindOfClass:[NXMap class]]) {
    NXLog(@"NXFileManager: the devices' %@ isn't a JSON object", VOLUMES_KEY);
    volumes = nil;
  }
  // Each in a pool of its own, so one which isn't mounted is released before the next,
  // as only a few can be mounted at once
  for (NXString *name in [volumes allKeys]) {
#if defined(NXFILEMANAGER_PRESTO_SD)
    if ([name isEqual:SLOT_NAME]) {
      NXLog(@"NXFileManager: volume %@ isn't mounted: it's the SD card slot's", name);
      continue;
    }
#endif
    NXAutoreleasePool *each = [[NXAutoreleasePool alloc] init];
    NXArchive *archive = [NXArchive JSONDecoderWithObject:[volumes objectForKey:name]];
    NXVolume *volume = [archive decodeObjectOfClass:[NXVolume class] forKey:nil];
    if (volume == nil || [archive failed]) {
      NXLog(@"NXFileManager: volume %@ can't be mounted: %@", name,
            [archive failure] ?: @"it isn't a JSON object");
    } else if (![self mountVolume:volume named:name]) {
      NXLog(@"NXFileManager: volume %@ can't be mounted at its name", name);
    }
    [each release];
  }
  [pool release];
}

// The slot's volume, unmounted, if its card's changed, and mounted, if there's a card
// in it which is ready: NO if there's one which can't be, such as one without a
// filesystem. Its volume's made in a pool of its own, so it's only the file manager's.
- (BOOL)mountSlot {
  uint32_t generation = hw_block_generation(_slot);
  BOOL ready = (hw_sdcard_status(_slot) & hw_sdcard_ready) != 0;
  if (ready && _slotVolume != nil && generation == _slotGeneration) {
    return YES; // the card that's mounted
  }
  [self unmountSlot];
  if (!ready) {
    return YES;
  }
  BOOL mounted = NO;
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  NXVolume *volume = [NXVolume volumeOnBlock:_slot];
  if (volume != nil && [self mountVolume:volume named:SLOT_NAME]) {
    _slotVolume = [volume retain];
    _slotGeneration = generation;
    mounted = YES;
  } else {
    [volume invalidate];
  }
  [pool release];
  return mounted;
}

// The slot's volume, unmounted from its card, whatever else has it, as a block has one
// volume at a time, and removed from the tree, if it's still there
- (void)unmountSlot {
  if (_slotVolume == nil) {
    return;
  }
  [_slotVolume invalidate];
  @synchronized(self) {
    if ([_volumes objectForKey:SLOT_NAME] == _slotVolume) {
      [_volumes removeObjectForKey:SLOT_NAME];
    }
  }
  [_slotVolume release];
  _slotVolume = nil;
}

// The volume a path in the tree is on, or nil for the root, or if there's none
- (NXVolume *)volumeForPath:(NXString *)path split:(split_t *)at {
  if (!split(path, at) || at->name[0] == '\0') {
    return nil;
  }
  return [self volumeNamed:[NXString stringWithCString:at->name]];
}

@end
