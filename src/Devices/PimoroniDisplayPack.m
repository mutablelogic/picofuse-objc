#include "../Application/NXLight+Private.h"
#include <Devices/Devices.h>
#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/pimoroni/picodisplay.h>

@implementation PimoroniDisplayPack

+ (PimoroniDisplayPack *)displayPack {
  return [self displayPackWithRotation:90];
}

+ (PimoroniDisplayPack *)displayPackWithRotation:(uint16_t)rotation {
  return [[[self alloc] initWithRotation:rotation] autorelease];
}

+ (PimoroniDisplayPack *)displayPackWithSize:(PimoroniDisplayPackSize)size
                                    rotation:(uint16_t)rotation {
  return [[[self alloc] initWithSize:size rotation:rotation] autorelease];
}

- (id)initWithRotation:(uint16_t)rotation {
  return [self initWithSize:PimoroniDisplayPack114 rotation:rotation];
}

// The pack owns its display, so it's freed with the pack
- (id)initWithSize:(PimoroniDisplayPackSize)size rotation:(uint16_t)rotation {
  dev_picodisplay_t *pack = size == PimoroniDisplayPack28 ? dev_picodisplay28_init(rotation)
                            : size == PimoroniDisplayPack114 ? dev_picodisplay_init(rotation)
                                                             : NULL;
  _pack = pack;
  return [super initWithDisplay:dev_picodisplay_display(pack)];
}

- (NXLight *)light {
  return [NXLight lightWithLED:dev_picodisplay_led(_pack) owner:self count:1];
}

- (NXLight *)backlight {
  return [NXLight lightWithLED:dev_picodisplay_backlight(_pack) owner:self count:1];
}

- (void)deinitDisplay:(pix_display_t *)display {
  (void)display;
  dev_picodisplay_deinit(_pack);
  _pack = NULL;
}


///////////////////////////////////////////////////////////////////////////////
// DISPLAY DEVICE

// Its settings are inches, 1.14 or 2.8, which is 1.14 without it, and rotate, which is
// 90 without it
- (id)initWithArchive:(NXArchive *)archive {
  float inches = [archive containsKey:@"inches"] ? [archive decodeFloat32ForKey:@"inches"] : 1.14f;
  uint16_t rotation = (uint16_t)NXDisplaySetting(archive, @"rotate", 90, UINT16_MAX);
  if ([archive failed]) {
    [self release];
    return nil;
  }
  return [self initWithSize:inches > 2 ? PimoroniDisplayPack28 : PimoroniDisplayPack114
                   rotation:rotation];
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  NXSize size = [self size];
  return [archive encodeFloat32:(size.width > 240 || size.height > 240) ? 2.8f : 1.14f
                         forKey:@"inches"];
}

+ (NXString *)displayHint {
  return @"Is a Pimoroni Pico Display Pack fitted?";
}

@end
