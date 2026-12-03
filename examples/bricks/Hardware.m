#include "Hardware.h"

// Waveshare's 9.7inch HAT, with partial refreshes in grays, or in black and white
#define PICO_DISPLAY_WAVESHARE970 (PICO_DISPLAY_WAVESHARE970_GRAY4 || PICO_DISPLAY_WAVESHARE970_MONO)
#if PICO_DISPLAY_WAVESHARE970_MONO
#define WAVESHARE970_FAST YES
#else
#define WAVESHARE970_FAST NO
#endif

// Partial refreshes between full ones, on e-paper, which clear what's left behind
#define PARTIAL 20

// What to check when the display it's built for can't be had
#define NO_SDL                                                                         \
  "Can't open a window with SDL: picofuse may be built without SDL3, which needs SDL3 " \
  "installed when it's built, or SDL couldn't start, as without a window system"
#define NO_DRM                                                                         \
  "Can't open the screen with DRM: it needs a /dev/dri/card device it can open, as "   \
  "root or in the video group, which no window system is using"
#define NO_HAT "Can't start the HAT's display: is it attached, with SPI enabled?"
#if PICO_DISPLAY_SDL && PICO_DISPLAY_DRM
#define NO_DISPLAY "Can't open a window, or the screen: " NO_SDL "; or " NO_DRM
#elif PICO_DISPLAY_SDL
#define NO_DISPLAY NO_SDL
#elif PICO_DISPLAY_DRM
#define NO_DISPLAY NO_DRM
#elif PICO_DISPLAY_PRESTO
#define NO_DISPLAY "Can't start the Presto's display: is this a Pimoroni Presto?"
#elif PICO_DISPLAY_PICODISPLAY114 || PICO_DISPLAY_PICODISPLAY280
#define NO_DISPLAY "Can't find a Pimoroni Pico Display Pack: is one fitted?"
#elif PICO_DISPLAY_INKYPACK
#define NO_DISPLAY "Can't find a Pimoroni Pico Inky Pack: is one fitted?"
#elif PICO_DISPLAY_WAVESHARE750_MONO || PICO_DISPLAY_WAVESHARE970
#define NO_DISPLAY NO_HAT
#else
#error "PICO_DISPLAY isn't sdl, drm, presto, picodisplay114, picodisplay280, inkypack, waveshare750-mono, waveshare970-gray4 or waveshare970-mono"
#endif

@interface Hardware ()
+ (NXDisplay *)makeDisplayWithFlags:(NXMap *)flags target:(id)target;
@end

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
#if PICO_DISPLAY_SDL && PICO_DISPLAY_DRM
  [flags appendObject:[NXArgument argumentWithName:@"display" short:@"d" default:@""]];
#endif
#if PICO_DISPLAY_WAVESHARE970
  [flags appendObject:[NXArgument argumentWithName:@"vcom"
                                             short:nil
                                           default:[NXNumber numberWithUnsignedInt16:0]]];
#endif
  return flags;
}

+ (NXDisplay *)displayWithFlags:(NXMap *)flags target:(id)target {
  NXDisplay *display = [self makeDisplayWithFlags:flags target:target];
  if (display == nil) {
    NXLog(@"%s", NO_DISPLAY);
  }
  return display;
}

// The display, which is the one PICO_DISPLAY names, or on a host, a window, or else
// the whole screen, unless --display names one
+ (NXDisplay *)makeDisplayWithFlags:(NXMap *)flags target:(id)target {
  uint16_t rotation = (uint16_t)[[flags objectForKey:@"rotate"] unsignedInt32Value];
  (void)rotation;
  (void)target;
#if PICO_DISPLAY_SDL && PICO_DISPLAY_DRM
  NXString *name = [flags objectForKey:@"display"];
  BOOL any = [name length] == 0;
#elif PICO_DISPLAY_SDL || PICO_DISPLAY_DRM
  NXString *name = nil;
  BOOL any = YES;
#endif
#if PICO_DISPLAY_SDL
  if (any || [name isEqual:@"sdl"]) {
    SDLWindow *window = [SDLWindow windowWithTitle:@"bricks" size:NXMakeSize(320, 240)];
    [window setTarget:target selector:@selector(input:)];
    if (window != nil || !any) {
      return window;
    }
  }
#endif
#if PICO_DISPLAY_DRM
  if (any || [name isEqual:@"drm"]) {
    return [DRMDisplay displayWithDevice:nil rotation:rotation];
  }
#endif
#if PICO_DISPLAY_PRESTO
  PimoroniPresto *presto = [PimoroniPresto prestoWithSize:480
                                                 rotation:0
                                                    clock:PimoroniPrestoClock200MHz];
  [presto setTarget:target selector:@selector(input:)];
  return presto;
#elif PICO_DISPLAY_PICODISPLAY114
  return [PimoroniDisplayPack displayPack];
#elif PICO_DISPLAY_PICODISPLAY280
  return [PimoroniDisplayPack displayPackWithSize:PimoroniDisplayPack28 rotation:90];
#elif PICO_DISPLAY_INKYPACK
  return [PimoroniInkyPack inkyPackWithRotation:rotation
                                          speed:PimoroniInkyPackSpeedTurbo
                                        partial:PARTIAL];
#elif PICO_DISPLAY_WAVESHARE750_MONO
  return [WaveshareEPaper75HD displayWithRotation:rotation partial:PARTIAL];
#elif PICO_DISPLAY_WAVESHARE970
  return [WaveshareEPaper97 displayWithVCOM:(uint16_t)[[flags objectForKey:@"vcom"] unsignedInt32Value]
                                   rotation:rotation
                                    partial:PARTIAL
                                       fast:WAVESHARE970_FAST];
#else
  return nil; // a host's, which isn't the one --display names
#endif
}

+ (BOOL)isPaper {
#if PICO_DISPLAY_INKYPACK || PICO_DISPLAY_WAVESHARE750_MONO || PICO_DISPLAY_WAVESHARE970
  return YES;
#else
  return NO;
#endif
}

+ (NXLight *)lightOfDisplay:(NXDisplay *)display {
#if PICO_DISPLAY_PICODISPLAY114 || PICO_DISPLAY_PICODISPLAY280
  return [(PimoroniDisplayPack *)display light];
#else
  (void)display;
  return nil;
#endif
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
