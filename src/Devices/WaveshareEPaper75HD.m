#include <Devices/Devices.h>
#include "NXDisplayDevice+Private.h"
#include <picofuse/dev/ssd1677.h>
#include <picofuse/hw.h>

#define PIN_DC 25
#define PIN_RST 17
#define PIN_BUSY 24
#define PIN_PWR 18
#define SPI_HZ 10000000

@implementation WaveshareEPaper75HD

+ (WaveshareEPaper75HD *)display {
  return [self displayWithRotation:0 partial:0];
}

+ (WaveshareEPaper75HD *)displayWithRotation:(uint16_t)rotation partial:(uint8_t)partial {
  return [[[self alloc] initWithRotation:rotation partial:partial] autorelease];
}

// The panel's SPI device and pins, then the panel, with its power on, or none of them
- (id)initWithRotation:(uint16_t)rotation partial:(uint8_t)partial {
  hw_spi_config_t spi = {.cs_active_low = true, .mode = hw_spi_mode_0, .bits_per_word = 8};
  _spi = hw_spi_init_device("/dev/spidev0.0", NULL, SPI_HZ, &spi);
  _pins[0] = hw_gpio_init(0, PIN_DC, hw_gpio_none);
  _pins[1] = hw_gpio_init(0, PIN_RST, hw_gpio_none);
  _pins[2] = hw_gpio_init(0, PIN_BUSY, hw_gpio_none);
  _pins[3] = hw_gpio_init(0, PIN_PWR, hw_gpio_output);
  pix_display_t *display = NULL;
  if (_spi != NULL && _pins[0] != NULL && _pins[1] != NULL && _pins[2] != NULL &&
      _pins[3] != NULL) {
    hw_gpio_set(_pins[3], true);
    sys_sleep_ms(100);
    dev_ssd1677_config_t config = {.rotation = rotation, .partial = partial};
    _panel = dev_ssd1677_init(_spi, _pins[0], _pins[1], _pins[2], &config);
    display = dev_ssd1677_display(_panel);
  }
  if (display == NULL) {
    [self deinitDisplay:NULL];
  }
  return [super initWithDisplay:display];
}

// The display, then the panel, which sleeps, and then its SPI device and pins
- (void)deinitDisplay:(pix_display_t *)display {
  if (display != NULL) {
    pix_display_deinit(display);
  }
  dev_ssd1677_deinit(_panel);
  _panel = NULL;
  for (int i = 0; i < 4; i++) {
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

// Its settings are rotate and partial
- (id)initWithArchive:(NXArchive *)archive {
  uint16_t rotation = (uint16_t)NXDisplaySetting(archive, @"rotate", 0, UINT16_MAX);
  uint8_t partial = (uint8_t)NXDisplaySetting(archive, @"partial", 0, UINT8_MAX);
  if ([archive failed]) {
    [self release];
    return nil;
  }
  return [self initWithRotation:rotation partial:partial];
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
