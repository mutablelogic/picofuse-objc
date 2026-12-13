/**
 * @file Devices.h
 * @brief Devices framework header
 * @defgroup Devices Devices Framework
 * @ingroup objc
 *
 * A class for each device, named after it: displays, such as SDLWindow, DRMDisplay,
 * Pimoroni's boards and packs and Waveshare's e-paper HATs, which are NXDisplays, and
 * inputs, such as LinuxInput, which send NXKeyEvents and NXMoveEvents, and sound
 * outputs, such as SDLAudio and PimoroniAudioPack, which are NXAudioOutputs. Each is a
 * file of its own, so a program only links the devices it uses, and their drivers. It
 * includes the Graphics, Audio and Application frameworks.
 */
#pragma once
#include <Application/Application.h>
#include <Graphics/Graphics.h>
#include <Audio/Audio.h>

#if __OBJC__

#include "NXDeviceManager.h"
#include "SDLWindow.h"
#include "DRMDisplay.h"
#include "PimoroniDisplayPack.h"
#include "PimoroniInkyPack.h"
#include "PimoroniPresto.h"
#include "WaveshareEPaper75HD.h"
#include "WaveshareEPaper97.h"
#include "LinuxInput.h"
#include "BME280Sensor.h"
#include "BME680Sensor.h"
#include "LSM6DS3Sensor.h"
#include "LTR559Sensor.h"
#include "QwSTPad.h"
#include "SDLAudio.h"
#include "PimoroniAudioPack.h"

#endif
