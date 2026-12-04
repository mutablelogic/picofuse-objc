#include <Devices/Devices.h>
#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/it8951.h>
#include <picofuse/hw.h>

#define PIN_RST 17
#define PIN_HRDY 24
#define SPI_HZ 12000000
#define VCOM_MAX 5 // the most negative VCOM, in volts

@implementation WaveshareEPaper97

+ (WaveshareEPaper97 *)displayWithVCOM:(uint16_t)vcom {
  return [self displayWithVCOM:vcom rotation:0 partial:0 fast:NO];
}

+ (WaveshareEPaper97 *)displayWithVCOM:(uint16_t)vcom
                              rotation:(uint16_t)rotation
                               partial:(uint8_t)partial
                                  fast:(BOOL)fast {
  return [[[self alloc] initWithVCOM:vcom rotation:rotation partial:partial
                                fast:fast] autorelease];
}

// The controller's SPI device and pins, then the controller, or none of them
- (id)initWithVCOM:(uint16_t)vcom
          rotation:(uint16_t)rotation
           partial:(uint8_t)partial
              fast:(BOOL)fast {
  hw_spi_config_t spi = {.cs_active_low = true, .mode = hw_spi_mode_0, .bits_per_word = 8};
  _spi = hw_spi_init_device("/dev/spidev0.0", NULL, SPI_HZ, &spi);
  _pins[0] = hw_gpio_init(0, PIN_RST, hw_gpio_none);
  _pins[1] = hw_gpio_init(0, PIN_HRDY, hw_gpio_none);
  pix_display_t *display = NULL;
  if (_spi != NULL && _pins[0] != NULL && _pins[1] != NULL) {
    dev_it8951_config_t config = {
        .rotation = rotation, .vcom = vcom, .partial = partial, .fast = fast};
    _panel = dev_it8951_init(_spi, _pins[0], _pins[1], &config);
    display = dev_it8951_display(_panel);
  }
  if (display == NULL) {
    [self deinitDisplay:NULL];
  }
  return [super initWithDisplay:display];
}

// The display, then the controller, which stands by, and then its SPI device and pins
- (void)deinitDisplay:(pix_display_t *)display {
  if (display != NULL) {
    pix_display_deinit(display);
  }
  dev_it8951_deinit(_panel);
  _panel = NULL;
  for (int i = 0; i < 2; i++) {
    if (_pins[i] != NULL) {
      hw_gpio_deinit(_pins[i]);
      _pins[i] = NULL;
    }
  }
  if (_spi != NULL) {
    hw_deviceio_deinit(_spi);
    _spi = NULL;
  }
}


///////////////////////////////////////////////////////////////////////////////
// DISPLAY DEVICE

// Its settings are vcom, in volts, as on its cable, such as -1.71, rotate, partial, and
// fast, for partial refreshes in black and white, rather than in grays
- (id)initWithArchive:(NXArchive *)archive {
  float volts = [archive decodeFloat32ForKey:@"vcom"];
  if (volts > 0 || volts < -VCOM_MAX) {
    [archive failWithReason:[NXString stringWithFormat:@"vcom is %@ volts, not from 0 to -%u, "
                                                       @"as on the panel's cable",
                                                       [NXNumber numberWithFloat32:volts],
                                                       (unsigned)VCOM_MAX]];
  }
  uint16_t vcom = (uint16_t)(-volts * 1000.0f + 0.5f);
  uint16_t rotation = (uint16_t)NXDisplaySetting(archive, @"rotate", 0, UINT16_MAX);
  uint8_t partial = (uint8_t)NXDisplaySetting(archive, @"partial", 0, UINT8_MAX);
  BOOL fast = [archive decodeBoolForKey:@"fast"];
  if ([archive failed]) {
    [self release];
    return nil;
  }
  return [self initWithVCOM:vcom rotation:rotation partial:partial fast:fast];
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  (void)archive;
  return YES;
}

+ (NXString *)displayHint {
  return @"Is the HAT attached, with SPI enabled?";
}

- (BOOL)isEPaper {
  return YES;
}

@end
