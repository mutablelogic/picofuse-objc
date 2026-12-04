/**
 * @file NXFileInfo.h
 * @brief Defines NXFileInfo, what's known of a file or directory.
 */
#pragma once
#include <Foundation/Foundation.h>

/**
 * @brief A file or a directory, as it was when it was looked at: its path, whether
 * it's a directory, its size, and when it was modified.
 * @ingroup Filesystem
 *
 * \headerfile NXFileInfo.h Filesystem/Filesystem.h
 */
@interface NXFileInfo : NXObject {
@private
  NXString *_path;
  NXDate *_modified;
  uint32_t _size;
  BOOL _directory;
}

/**
 * @brief Returns its path, from the volume's root, or the file manager's, as it was
 * looked up, such as @"/sd/notes.txt".
 */
- (NXString *)path;

/**
 * @brief Returns its name, the last part of its path, or @"/" for a root.
 */
- (NXString *)name;

/**
 * @brief Returns YES if it's a directory.
 */
- (BOOL)isDirectory;

/**
 * @brief Returns a file's size in bytes, or 0 for a directory. A file of 4 GB or more
 * is UINT32_MAX.
 */
- (uint32_t)size;

/**
 * @brief Returns when it was modified, or nil if that isn't known.
 */
- (NXDate *)modified;

@end
