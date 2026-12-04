#include "Hardware.h"

@implementation Hardware

+ (NXArray *)commandLineFlags {
  NXArray *flags = [NXArray array];
#if !defined(SYSTEM_NAME_PICO)
  [flags appendObject:[NXArgument argumentWithName:@"input" short:@"i" default:@""]];
  [flags appendObject:[NXArgument argumentWithName:@"rotate"
                                             short:@"r"
                                           default:[NXNumber numberWithUnsignedInt16:0]]];
  [flags appendObject:[NXArgument argumentWithName:@"pointer-speed"
                                             short:nil
                                           default:[NXNumber numberWithFloat32:1]]];
#endif
  return flags;
}

+ (id)inputWithFlags:(NXMap *)flags display:(NXDisplay *)display target:(id)target {
#if defined(SYSTEM_NAME_PICO)
  (void)flags;
  (void)display;
  (void)target;
  return nil;
#else
  NXString *path = [flags objectForKey:@"input"];
  if ([path length] == 0) {
    return nil;
  }
  LinuxInput *input = [LinuxInput inputWithPath:path target:target selector:@selector(input:)];
  [input setPointerSize:[display size]
               rotation:(uint16_t)[[flags objectForKey:@"rotate"] unsignedInt32Value]];
  [input setPointerSpeed:[[flags objectForKey:@"pointer-speed"] float32Value]];
  [input setExclusive:YES];
  if (input == nil || ![[NXApplication sharedApplication] attachEventSource:input]) {
    NXLog(@"Input %@ can't be read", path);
    return nil;
  }
  return input;
#endif
}

@end
