#pragma once
#include <Filesystem/Filesystem.h>
#include <picofuse/fs/file.h>
#include <picofuse/hw.h>

@interface NXFileInfo (Private)
// What's known of a file, from picofuse, with its path in the tree: its volume's name,
// such as "sd", before its path on the volume, or NULL for the volume's own path
+ (NXFileInfo *)infoWithFile:(const fs_file_t *)file volumeName:(const char *)name;

// A directory, such as the tree's root, or a volume's, at a path
+ (NXFileInfo *)directoryWithPath:(NXString *)path;
@end

@interface NXVolume (Borrowed)
// The volume on a block device which isn't its own, such as a card slot, which it
// mounts, and doesn't release, or nil if it has no filesystem it reads
+ (NXVolume *)volumeOnBlock:(hw_block_t *)block;

// Unmounts it from its block, whatever else has it, so another can be mounted on the
// block, or the block released: after this, it's a volume whose calls fail
- (void)invalidate;
@end

@interface NXVolume (Tree)
// For NXFileManager: what's in a directory, and what's known of a file, with paths in
// the tree, under a volume's name
- (NXArray *)contentsOfDirectoryAtPath:(const char *)path volumeName:(const char *)name;
- (NXFileInfo *)infoForPath:(const char *)path volumeName:(const char *)name;
@end
