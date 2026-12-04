/**
 * @file NXVolume.h
 * @brief Defines NXVolume, a filesystem on a block device.
 */
#pragma once
#include "NXFileInfo.h"
#include <picofuse/fs/file.h>

/**
 * @brief A volume's filesystem.
 * @ingroup Filesystem
 */
typedef enum {
  NXVolumeTypeNone = fs_volume_none,         ///< None
  NXVolumeTypeFAT = fs_volume_fat,           ///< FAT12, FAT16, FAT32 or exFAT
  NXVolumeTypeLittleFS = fs_volume_littlefs, ///< LittleFS
} NXVolumeType;

/**
 * @brief How a file's opened, OR'd: to read, to write, or both, and to write, to make it
 * if it isn't there, to empty it, or to write at its end.
 * @ingroup Filesystem
 */
typedef enum {
  NXFileModeRead = sys_iostream_event_read,         ///< To read
  NXFileModeWrite = sys_iostream_event_write,       ///< To write
  NXFileModeCreate = sys_iostream_event_create,     ///< Made if it isn't there
  NXFileModeTruncate = sys_iostream_event_truncate, ///< Emptied
  NXFileModeAppend = sys_iostream_event_append,     ///< Written at its end
} NXFileMode;

/**
 * @brief A filesystem, FAT or LittleFS, mounted from a block device, such as memory, or
 * a disk image on a host, with the files and directories on it.
 * @ingroup Filesystem
 *
 * Paths are from its root, such as @"/music/a.mp3", with "/" between names, without "."
 * or "..". Files open as streams, of up to 2 GB. FAT is what cards come with, and what
 * computers read; LittleFS survives losing power while it's written, but only picofuse
 * reads it.
 *
 * \code
 * NXVolume *volume = [NXVolume volumeWithSize:128 * 1024
 *                                        type:NXVolumeTypeLittleFS
 *                                       label:@"SCRATCH"];
 * NXStream *file = [volume openFileAtPath:@"/hello.txt"
 *                                    mode:NXFileModeWrite | NXFileModeCreate];
 * [file writeString:@"hello\n"];
 * [file close];
 * \endcode
 *
 * In JSON, such as a volume of the devices JSON's "volumes" (see NXFileManager), it's an
 * image, which is mounted, or a size and a type, "fat" or "littlefs", which is formatted,
 * in memory, with a label, if there's one:
 *
 * \code
 * { "image": "card.img" }
 * { "size": 65536, "type": "littlefs", "label": "SCRATCH" }
 * \endcode
 *
 * A volume's mounted until it's deallocated, and its files' streams fail once it is. A
 * few volumes can be mounted at once, and a few files open, across all of them: see
 * picofuse's FS_VOLUME_CAPACITY and FS_FILE_CAPACITY. Volumes can be used from any
 * thread.
 *
 * \headerfile NXVolume.h Filesystem/Filesystem.h
 */
@interface NXVolume : NXObject <NXArchiving> {
@private
  void *_volume; ///< picofuse's volume
  void *_block;  ///< Its block device
}

/**
 * @brief Returns a volume in memory, from the heap, which is formatted, and empty, and
 * lost once it's deallocated.
 * @param size Its size in bytes, in 512-byte blocks, rounded down.
 * @param type Its filesystem.
 * @param label Its label, or nil for none.
 * @return The volume, or nil if there isn't the memory, or it can't be formatted.
 */
+ (NXVolume *)volumeWithSize:(size_t)size type:(NXVolumeType)type label:(NXString *)label;

/**
 * @brief Returns the volume on a disk image, or a block device, on a host, which is
 * written to as well as read.
 * @param path The image's path.
 * @return The volume, or nil if the image can't be opened, has no filesystem, or isn't a
 * host.
 */
+ (NXVolume *)volumeWithImage:(NXString *)path;

/**
 * @brief Formats a disk image, or a block device, on a host, and returns its volume.
 * Everything on it is lost.
 * @param path The image's path, which exists, at the size the volume is to be.
 * @param type Its filesystem.
 * @param label Its label, or nil for none.
 * @return The volume, or nil if the image can't be opened, or formatted, or it isn't a
 * host.
 */
+ (NXVolume *)volumeWithImage:(NXString *)path type:(NXVolumeType)type label:(NXString *)label;

/**
 * @brief Returns its filesystem.
 */
- (NXVolumeType)type;

/**
 * @brief Returns its label, which is empty if it has none, or nil if it can't be read.
 */
- (NXString *)label;

/**
 * @brief Sets its label, or removes it with nil or an empty one.
 * @return NO if it's too long, of 11 bytes at most, has characters FAT doesn't allow,
 * such as ":" or "?", or can't be written. FAT's labels are upper case.
 */
- (BOOL)setLabel:(NXString *)label;

/**
 * @brief Returns its size in bytes, for files and directories, or 0 if it can't be read.
 */
- (uint64_t)size;

/**
 * @brief Returns how many bytes are free, or 0 if it can't be read.
 */
- (uint64_t)freeSize;

/**
 * @brief Opens a file as a stream.
 * @param path The file's path.
 * @param mode How it's opened.
 * @return The stream, which is closed with -close, or once it's deallocated, or nil if
 * it isn't there and isn't made, it's a directory, or too many files are open.
 */
- (NXStream *)openFileAtPath:(NXString *)path mode:(NXFileMode)mode;

/**
 * @brief Returns what's known of a file or directory, or nil if it isn't there. Its
 * root's path is @"/".
 */
- (NXFileInfo *)infoForPath:(NXString *)path;

/**
 * @brief Returns the files and directories in a directory, as NXFileInfos, in the order
 * they're stored, or nil if it isn't a directory, or can't be read.
 */
- (NXArray *)contentsOfDirectoryAtPath:(NXString *)path;

/**
 * @brief Makes a directory, in one which exists.
 * @return NO if something's there already, or its parent isn't a directory.
 */
- (BOOL)createDirectoryAtPath:(NXString *)path;

/**
 * @brief Removes a file, or an empty directory.
 * @return NO if it isn't there, is a directory which isn't empty, or is the root.
 */
- (BOOL)removeItemAtPath:(NXString *)path;

/**
 * @brief Moves, or renames, a file or directory.
 * @param path Its path.
 * @param newPath Where it's moved to, where there's nothing, in a directory which exists.
 * @return NO if it isn't there, something's at the new path, or a directory would be
 * moved into itself.
 */
- (BOOL)moveItemAtPath:(NXString *)path toPath:(NXString *)newPath;

@end
