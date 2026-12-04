#include <Devices/Devices.h>
#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/drm.h>

@implementation DRMDisplay

+ (DRMDisplay *)display {
  return [self displayWithDevice:nil];
}

+ (DRMDisplay *)displayWithDevice:(NXString *)device {
  return [[[self alloc] initWithDevice:device] autorelease];
}

+ (DRMDisplay *)displayWithDevice:(NXString *)device rotation:(uint16_t)rotation {
  return [[[self alloc] initWithDevice:device rotation:rotation] autorelease];
}

- (id)initWithDevice:(NXString *)device {
  return [self initWithDevice:device rotation:0];
}

- (id)initWithDevice:(NXString *)device rotation:(uint16_t)rotation {
  return [super initWithDisplay:dev_drm_init(device == nil ? NULL : [device cStr], rotation)];
}


///////////////////////////////////////////////////////////////////////////////
// DISPLAY DEVICE

// Its settings are device, such as /dev/dri/card1, or the first without it, and rotate
- (id)initWithArchive:(NXArchive *)archive {
  NXString *device = [archive decodeObjectOfClass:[NXString class] forKey:@"device"];
  uint16_t rotation = (uint16_t)NXDisplaySetting(archive, @"rotate", 0, UINT16_MAX);
  if ([archive failed]) {
    [self release];
    return nil;
  }
  return [self initWithDevice:device rotation:rotation];
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  (void)archive;
  return YES;
}

+ (NXString *)displayHint {
  return @"It needs a /dev/dri/card device it can open, as root or in the video group, "
         @"which no window system is using";
}

@end
