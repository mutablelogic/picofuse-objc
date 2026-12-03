#include "../Application/NXLight+Private.h"
#include <Devices/Devices.h>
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

@end
