/**
 * @file NXAudioPlayer.h
 * @brief Defines the NXAudioPlayer class, which plays MP3s.
 */
#pragma once
#include <Application/Application.h>
#include "NXAudioOutput.h"

/**
 * @brief What an NXAudioPlayer is doing.
 * @ingroup Audio
 */
typedef enum {
  NXAudioStopped = 0, ///< Stopped, or not yet played
  NXAudioPlaying,     ///< Playing
  NXAudioPaused,      ///< Paused where it is
  NXAudioEnded,       ///< Played to its end
  NXAudioFailed,      ///< Not an MP3, or its stream failed
} NXAudioState;

/**
 * @brief Plays an MP3 through an output, from a stream, such as a file or a socket,
 * while the application runs.
 * @ingroup Audio
 *
 * It's decoded a little at a time by the application's run loop, which reads more of
 * the stream as the output needs it. A stream which can say it's readable, such as a
 * socket, is waited for when there's nothing to read, until it ends. Each change of
 * its state, to playing, paused, stopped, ended or failed, is sent to its target on
 * the run loop. There's one player at a time.
 *
 * \headerfile NXAudioPlayer.h Audio/Audio.h
 */
@interface NXAudioPlayer : NXObject {
@private
  NXAudioOutput *_output; ///< Retained
  void *_player;          ///< picofuse's snd_player_t
  id _target;             ///< Retained, or nil
  SEL _selector;          ///< Has the player as its one argument
  NXStream *_streams[4];  ///< Retained while it has what's behind them
}

/**
 * @brief Returns a player for an output, or nil if the application isn't running, or
 * there's already a player.
 */
+ (NXAudioPlayer *)playerWithOutput:(NXAudioOutput *)output;

/**
 * @brief Initializes a player, as +playerWithOutput:.
 */
- (id)initWithOutput:(NXAudioOutput *)output;

/**
 * @brief Plays an MP3 from its start, instead of what's playing.
 * @param stream Its bytes, which the player has from here: the stream's closed, and
 * the player closes what it was once it's done with it.
 * @return NO if there's no stream, or it's closed, or it's been read from with -peek,
 * or the application's too busy to start it.
 */
- (BOOL)playStream:(NXStream *)stream;

/**
 * @brief Pauses where it is, if it's playing.
 */
- (void)pause;

/**
 * @brief Plays on from where it was paused.
 */
- (void)resume;

/**
 * @brief Stops, and closes its stream.
 */
- (void)stop;

/**
 * @brief Moves to a position from the MP3's start.
 * @return NO if it's stopped, or its stream can't seek, such as a socket, or it
 * hasn't started decoding yet.
 */
- (BOOL)seekTo:(NXDuration)position;

/**
 * @brief Changes its gain, ramping to it.
 * @param gain From 0, silent, to 1, which it is when it's made.
 * @return NO if the gain's out of range.
 */
- (BOOL)setGain:(float)gain;

/**
 * @brief Returns what it's doing.
 */
- (NXAudioState)state;

/**
 * @brief Returns where it is, from the MP3's start.
 */
- (NXDuration)position;

/**
 * @brief Returns how long the MP3 is, or 0 if that isn't known, such as for a stream
 * from the radio.
 */
- (NXDuration)duration;

/**
 * @brief Returns how many times the output's run out of what's been decoded, such as
 * when a socket's too slow.
 */
- (uint32_t)underruns;

/**
 * @brief Sets what each change of its state is sent to, on the run loop.
 * @param target What the message is sent to, which is retained, or nil for nothing.
 * @param selector A method of the target which has the player as its one argument,
 * such as -playerChanged:.
 * @return NO if the target doesn't respond to the selector.
 */
- (BOOL)setTarget:(id)target selector:(SEL)selector;

@end
