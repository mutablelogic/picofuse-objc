// WaveshareEPaper75HD and WaveshareEPaper97: Waveshare's e-paper HATs on a Raspberry Pi.
// Where there's no /dev/spidev0.0, as on a Mac or a Pico, there's neither. Otherwise,
// the 9.7inch HAT, with the VCOM on its cable, is 1200x825, and can be made again once
// it's gone, which frees its pins; or if it isn't attached, the 7.5inch HD one, which
// with its pins on the same GPIOs can't be attached too, is 880x528. A rotation other
// than 0 or 180 is refused.
#include <Devices/Devices.h>
#include <picofuse/hw.h>
#include <test/test.h>
#if defined(__linux__)
#include <unistd.h>
#endif

#define VCOM 1710 // -1.71V, as on the 9.7inch panel's cable

test_main(0) {
  hw_init(); // as NXApplicationMain does
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];

  BOOL spi = NO;
#if defined(__linux__)
  spi = access("/dev/spidev0.0", R_OK | W_OK) == 0;
#endif
  sys_printf("[devices_003] %s /dev/spidev0.0\n", spi ? "with" : "without");
  test_assert([WaveshareEPaper97 displayWithVCOM:VCOM rotation:90 partial:0 fast:NO] == nil);
  test_assert([WaveshareEPaper75HD displayWithRotation:270 partial:0] == nil);
  if (!spi) {
    test_assert([WaveshareEPaper97 displayWithVCOM:VCOM] == nil);
    test_assert([WaveshareEPaper75HD display] == nil);
  } else {
    // The 9.7inch HAT, twice, or else the 7.5inch HD one
    for (int i = 0; i < 2; i++) {
      NXAutoreleasePool *inner = [[NXAutoreleasePool alloc] init];
      WaveshareEPaper97 *display = [WaveshareEPaper97 displayWithVCOM:VCOM
                                                             rotation:0
                                                              partial:4
                                                                 fast:YES];
      sys_printf("[devices_003] %s 9.7inch HAT\n", display != nil ? "with a" : "without a");
      if (display != nil) {
        NXSize size = [display size];
        test_assert(size.width == 1200 && size.height == 825);
      }
      [inner release];
      if (display == nil) {
        WaveshareEPaper75HD *hd = [WaveshareEPaper75HD displayWithRotation:180 partial:2];
        sys_printf("[devices_003] %s 7.5inch HD HAT\n", hd != nil ? "with a" : "without a");
        if (hd != nil) {
          NXSize size = [hd size];
          test_assert(size.width == 880 && size.height == 528);
        }
        break;
      }
    }
  }

  [pool release];
  hw_exit();
}
