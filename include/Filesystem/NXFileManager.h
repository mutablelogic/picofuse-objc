/**
 * @file NXFileManager.h
 * @brief Defines NXFileManager, the volumes in one tree.
 */
#pragma once
#include "NXVolume.h"

/**
 * @brief Volumes, each mounted at a name, in one tree, so a path names its volume
 * first, such as @"/sd/notes.txt", and the root lists the volumes, as directories.
 * @ingroup Filesystem
 *
 * Its methods are a volume's (see NXVolume), with paths in the tree. A file or
 * directory can't be moved from one volume to another.
 *
 * \code
 * NXFileManager *files = [[[NXFileManager alloc] init] autorelease];
 * [files mountVolume:[NXVolume volumeWithImage:@"card.img"] named:@"sd"];
 * for (NXFileInfo *info in [files contentsOfDirectoryAtPath:@"/sd"]) {
 *   NXLog(@"%@", [info path]);
 * }
 * \endcode
 *
 * The board's own volumes are mounted by -initWithBoard, which NXApplicationMain makes it
 * with, with NXApplicationFeatureFiles, as -[NXApplication fileManager].
 *
 * It can be used from any thread.
 *
 * \headerfile NXFileManager.h Filesystem/Filesystem.h
 */
@interface NXFileManager : NXObject {
@private
  NXMap *_volumes;           ///< Each volume, by its name
  void *_slot;               ///< The board's SD card slot, from -initWithBoard, or NULL
  NXVolume *_slotVolume;     ///< The slot's card's volume, while it's mounted, or nil
  uint32_t _slotGeneration; ///< The slot's card which was last mounted
}

/**
 * @brief Returns a file manager with the board's own volumes mounted: on a Pimoroni
 * Presto, the card in its SD card slot at @"sd", if there's one with a filesystem it
 * reads, and again as cards are swapped, while the application runs. The slot's one
 * file manager's at a time.
 *
 * With the application's NXDeviceManager, the volumes of its JSON's "volumes" are
 * mounted too, each at its key, as NXVolume reads it, and those which can't be are
 * logged:
 *
 * \code
 * "volumes": {
 *   "data": { "image": "data.img" },
 *   "scratch": { "size": 65536, "type": "littlefs" },
 *   "flash": { "flash": 1048576 }
 * }
 * \endcode
 */
- (id)initWithBoard;

/**
 * @brief Mounts a volume at a name, which it's retained by.
 * @param volume The volume.
 * @param name Its name, such as @"sd", without "/".
 * @return NO if the volume's nil, or the name's empty, has "/", is "." or "..", or a
 * volume's mounted at it.
 */
- (BOOL)mountVolume:(NXVolume *)volume named:(NXString *)name;

/**
 * @brief Unmounts a volume from its name, which releases it.
 * @return NO if there's none at the name.
 */
- (BOOL)unmountVolumeNamed:(NXString *)name;

/**
 * @brief Returns the volume mounted at a name, or nil if there's none.
 */
- (NXVolume *)volumeNamed:(NXString *)name;

/**
 * @brief Returns the names volumes are mounted at.
 */
- (NXArray *)volumeNames;

/**
 * @brief Opens a file as a stream (see -[NXVolume openFileAtPath:mode:]).
 */
- (NXStream *)openFileAtPath:(NXString *)path mode:(NXFileMode)mode;

/**
 * @brief Returns what's known of a file or directory, with its path in the tree, or nil
 * if it isn't there. The root, and each volume's, are directories.
 */
- (NXFileInfo *)infoForPath:(NXString *)path;

/**
 * @brief Returns the files and directories in a directory, as NXFileInfos with their
 * paths in the tree, or nil if it isn't a directory. The root's are the volumes.
 */
- (NXArray *)contentsOfDirectoryAtPath:(NXString *)path;

/**
 * @brief Makes a directory (see -[NXVolume createDirectoryAtPath:]).
 */
- (BOOL)createDirectoryAtPath:(NXString *)path;

/**
 * @brief Removes a file, or an empty directory (see -[NXVolume removeItemAtPath:]). A
 * volume's root isn't removed: unmount it.
 */
- (BOOL)removeItemAtPath:(NXString *)path;

/**
 * @brief Moves, or renames, a file or directory, on its volume (see
 * -[NXVolume moveItemAtPath:toPath:]).
 * @return NO as well if the paths are on different volumes.
 */
- (BOOL)moveItemAtPath:(NXString *)path toPath:(NXString *)newPath;

@end
