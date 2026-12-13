/**
 * @file Audio.h
 * @brief Audio framework header
 * @defgroup Audio Audio Framework
 * @ingroup objc
 *
 * Sound, played through an output. NXAudioOutput is what every output shares, with a
 * mixer which adds up what's playing through it. Each output is a class of its own,
 * named after it, in the Devices framework, such as SDLAudio or PimoroniAudioPack.
 * NXAudioPlayer plays an MP3 through one, from a stream, and NXAudioVoice a wave or a
 * sample, such as a note or a sound effect.
 */
#pragma once
#include <Application/Application.h>

#if __OBJC__

@class NXAudioOutput;
@class NXAudioPlayer;
@class NXAudioVoice;

#include "NXAudioOutput.h"
#include "NXAudioPlayer.h"
#include "NXAudioVoice.h"

#endif
