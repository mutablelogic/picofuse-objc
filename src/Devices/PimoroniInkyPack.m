#include <Devices/Devices.h>
#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/pimoroni/inkypack.h>

@implementation PimoroniInkyPack

+ (PimoroniInkyPack *)inkyPack {
  return [self inkyPackWithRotation:0];
}

+ (PimoroniInkyPack *)inkyPackWithRotation:(uint16_t)rotation {
  return [[[self alloc] initWithRotation:rotation] autorelease];
}

+ (PimoroniInkyPack *)inkyPackWithRotation:(uint16_t)rotation
                                     speed:(PimoroniInkyPackSpeed)speed
                                   partial:(uint8_t)partial {
  return [[[self alloc] initWithRotation:rotation speed:speed partial:partial] autorelease];
}

- (id)initWithRotation:(uint16_t)rotation {
  return [self initWithRotation:rotation speed:PimoroniInkyPackSpeedDefault partial:0];
}

// The pack owns its display, so it's freed with the pack
- (id)initWithRotation:(uint16_t)rotation
                 speed:(PimoroniInkyPackSpeed)speed
               partial:(uint8_t)partial {
  dev_uc8151_config_t config = {
      .rotation = rotation, .speed = (dev_uc8151_speed_t)speed, .partial = partial};
  dev_inkypack_t *pack = dev_inkypack_init(&config);
  _pack = pack;
  return [super initWithDisplay:dev_inkypack_display(pack)];
}

- (void)deinitDisplay:(pix_display_t *)display {
  (void)display;
  dev_inkypack_deinit(_pack);
  _pack = NULL;
}


///////////////////////////////////////////////////////////////////////////////
// DISPLAY DEVICE

// Its settings are rotate, partial, and speed: default, medium, fast or turbo
- (id)initWithArchive:(NXArchive *)archive {
  uint16_t rotation = (uint16_t)NXDisplaySetting(archive, @"rotate", 0, UINT16_MAX);
  uint8_t partial = (uint8_t)NXDisplaySetting(archive, @"partial", 0, UINT8_MAX);
  NXString *speed = [archive decodeObjectOfClass:[NXString class] forKey:@"speed"];
  if ([archive failed]) {
    [self release];
    return nil;
  }
  return [self initWithRotation:rotation
                          speed:[speed isEqual:@"turbo"]    ? PimoroniInkyPackSpeedTurbo
                                : [speed isEqual:@"fast"]   ? PimoroniInkyPackSpeedFast
                                : [speed isEqual:@"medium"] ? PimoroniInkyPackSpeedMedium
                                                            : PimoroniInkyPackSpeedDefault
                        partial:partial];
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  (void)archive;
  return YES;
}

+ (NXString *)displayHint {
  return @"Is a Pimoroni Pico Inky Pack fitted?";
}

- (BOOL)isEPaper {
  return YES;
}

@end
