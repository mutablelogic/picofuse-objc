// The slideshow: the JPEGs on the card, one at a time, moving on with a timer, or a
// tap, a click or a key.
#pragma once
#include <Devices/Devices.h>
#include <Filesystem/Filesystem.h>

@interface Slideshow : NXObject <NXApplicationDelegate, NXDisplayDelegate> {
@private
  NXDisplay *_display;
  NXFileManager *_files;
  NXVolume *_card;  // the card's volume, kept so another card's can't be at its address
  NXString *_path;  // the JPEG shown, or nil if there isn't one
  uint64_t _shown;  // when it was
}
@end
