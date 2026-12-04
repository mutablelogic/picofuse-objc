#include "NXFilesystem+Private.h"
#include <string.h>

@implementation NXFileInfo

- (void)dealloc {
  [_path release];
  [_modified release];
  [super dealloc];
}

- (NXString *)path {
  return _path;
}

- (NXString *)name {
  const char *path = [_path cStr];
  const char *slash = strrchr(path, '/');
  if (slash == NULL || slash[1] == '\0') {
    return slash == path ? @"/" : _path;
  }
  return [NXString stringWithCString:slash + 1];
}

- (BOOL)isDirectory {
  return _directory;
}

- (uint32_t)size {
  return _size;
}

- (NXDate *)modified {
  return _modified;
}

- (NXString *)description {
  return [NXString stringWithFormat:@"<NXFileInfo %@%s>", _path, _directory ? "/" : ""];
}

@end

@implementation NXFileInfo (Private)

+ (NXFileInfo *)infoWithFile:(const fs_file_t *)file volumeName:(const char *)name {
  NXFileInfo *info = [[[self alloc] init] autorelease];
  if (info == nil) {
    return nil;
  }
  // A volume's root is the volume, as /name, not /name/
  if (name == NULL) {
    info->_path = [[NXString alloc] initWithCString:file->path];
  } else if (strcmp(file->path, "/") == 0) {
    info->_path = [[NXString alloc] initWithFormat:@"/%s", name];
  } else {
    info->_path = [[NXString alloc] initWithFormat:@"/%s%s", name, file->path];
  }
  if (file->modified.seconds != 0 || file->modified.nanoseconds != 0) {
    info->_modified = [[NXDate dateWithSeconds:file->modified.seconds
                                   nanoseconds:file->modified.nanoseconds] retain];
  }
  info->_size = file->dir ? 0 : file->size;
  info->_directory = file->dir;
  return info->_path == nil ? nil : info;
}

+ (NXFileInfo *)directoryWithPath:(NXString *)path {
  NXFileInfo *info = [[[self alloc] init] autorelease];
  if (info != nil) {
    info->_path = [path copy];
    info->_directory = YES;
  }
  return info;
}

@end
