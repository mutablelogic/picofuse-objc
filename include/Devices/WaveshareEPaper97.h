/**
 * @file WaveshareEPaper97.h
 * @brief Defines the WaveshareEPaper97 class, Waveshare's 9.7inch e-Paper HAT.
 */
#pragma once
#include <Graphics/NXDisplay.h>
#include "NXDeviceManager.h"

/**
 * @brief Waveshare's 9.7inch e-Paper HAT, on a Raspberry Pi: a 1200x825 e-paper display
 * in sixteen grays, with an IT8951 controller.
 * @ingroup Devices
 *
 * Its switch is on SPI, so it's on SPI0 with CE0, /dev/spidev0.0, with /RESET on GPIO17
 * and HRDY on GPIO24. The panel's VCOM is on its cable, such as -1.71V. A full refresh
 * flashes, and takes about a second, and a partial one, of only what was redrawn, about
 * half a second in grays, or a third in black and white. It isn't redrawn again until a
 * refresh is done. Colors are the nearest of the sixteen grays to their brightness. It
 * keeps its picture without power.
 *
 * \headerfile WaveshareEPaper97.h Devices/Devices.h
 */
@interface WaveshareEPaper97 : NXDisplay <NXDisplayDevice> {
@private
  void *_panel;   ///< picofuse's dev_it8951_t
  void *_spi;     ///< Its SPI device
  void *_pins[2]; ///< Its /RESET and HRDY pins
}

/**
 * @brief Returns the display, with every refresh full, or nil if there's no SPI0 or its
 * pins are in use, or the controller doesn't answer.
 * @param vcom The panel's VCOM, in negative millivolts, as on its cable: -1.71V is 1710.
 * 0 keeps the controller's own.
 */
+ (WaveshareEPaper97 *)displayWithVCOM:(uint16_t)vcom;

/**
 * @brief Returns the display, upside down if the rotation is 180, with partial
 * refreshes.
 * @param vcom The panel's VCOM, as for +displayWithVCOM:.
 * @param rotation 0 or 180 degrees.
 * @param partial Partial refreshes between full ones, or 0 for every one to be full.
 * The first is always full.
 * @param fast YES for partial refreshes in black and white, which are faster, rather
 * than in grays.
 * @return The display, or nil, including for another rotation.
 */
+ (WaveshareEPaper97 *)displayWithVCOM:(uint16_t)vcom
                              rotation:(uint16_t)rotation
                               partial:(uint8_t)partial
                                  fast:(BOOL)fast;

/**
 * @brief Initializes the display, as +displayWithVCOM:rotation:partial:fast:.
 */
- (id)initWithVCOM:(uint16_t)vcom
          rotation:(uint16_t)rotation
           partial:(uint8_t)partial
              fast:(BOOL)fast;

@end
