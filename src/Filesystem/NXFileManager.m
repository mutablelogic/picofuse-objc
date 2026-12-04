#include "NXFilesystem+Private.h"
#include <string.h>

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
@end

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

- (void)dealloc {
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

// The volume a path in the tree is on, or nil for the root, or if there's none
- (NXVolume *)volumeForPath:(NXString *)path split:(split_t *)at {
  if (!split(path, at) || at->name[0] == '\0') {
    return nil;
  }
  return [self volumeNamed:[NXString stringWithCString:at->name]];
}

@end
