/**
 * @file WaveshareEPaper75HD.h
 * @brief Defines the WaveshareEPaper75HD class, Waveshare's 7.5inch HD e-Paper HAT.
 */
#pragma once
#include <Graphics/NXDisplay.h>
#include "NXDeviceManager.h"

/**
 * @brief Waveshare's 7.5inch HD e-Paper HAT, on a Raspberry Pi: an 880x528 black and
 * white e-paper display, with an SSD1677 controller.
 * @ingroup Devices
 *
 * It's on SPI0 with CE0, /dev/spidev0.0, with /DC on GPIO25, /RESET on GPIO17, BUSY on
 * GPIO24, and on newer HATs the panel's power on GPIO18. A full refresh flashes, and
 * takes about three and a half seconds, and a partial one, of only what was redrawn,
 * about three quarters of a second, but leaves a little of what was there, which the
 * next full one clears. It isn't redrawn again until a refresh is done. Colors are black
 * or white, whichever is nearer. It keeps its picture without power.
 *
 * \headerfile WaveshareEPaper75HD.h Devices/Devices.h
 */
@interface WaveshareEPaper75HD : NXDisplay <NXDisplayDevice> {
@private
  void *_panel;   ///< picofuse's dev_ssd1677_t
  void *_spi;     ///< Its SPI device
  void *_pins[4]; ///< Its /DC, /RESET, BUSY and power pins
}

/**
 * @brief Returns the display, with every refresh full, or nil if there's no SPI0 or its
 * pins are in use, or the panel stays busy.
 */
+ (WaveshareEPaper75HD *)display;

/**
 * @brief Returns the display, upside down if the rotation is 180, with partial
 * refreshes.
 * @param rotation 0 or 180 degrees: on Waveshare's HAT, its cable has it at 180.
 * @param partial Partial refreshes between full ones, or 0 for every one to be full.
 * The first is always full.
 * @return The display, or nil, including for another rotation.
 */
+ (WaveshareEPaper75HD *)displayWithRotation:(uint16_t)rotation partial:(uint8_t)partial;

/**
 * @brief Initializes the display, as +displayWithRotation:partial:.
 */
- (id)initWithRotation:(uint16_t)rotation partial:(uint8_t)partial;

@end
