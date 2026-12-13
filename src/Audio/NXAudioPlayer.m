#include "../Application/NXApplication+Private.h"
#include "../Foundation/NXMethod+Private.h"
#include "NXAudioOutput+Private.h"
#include "NXStream+Private.h"
#include <runtime/gcc/runtime.h>

// The streams a player keeps, for what's behind them, until it's done with them
#define NXAUDIOPLAYER_STREAMS 4

// The run loop's queue, while it runs, which a player's events are posted to, and
// which handles them: each decodes a little, and does what's been asked
static sys_event_queue_t *audio_queue = NULL;

static void start_audio(sys_event_queue_t *queue) {
  audio_queue = queue;
}

static BOOL handle_audio(sys_event_t event) {
  if (!snd_player_event_owned(event)) {
    return NO;
  }
  snd_player_pump(event);
  return YES;
}

static void stop_audio(void) {
  audio_queue = NULL;
}

static const NXApplicationHandler audio_handler = {
    .start = start_audio,
    .handle = handle_audio,
    .stop = stop_audio,
};

@interface NXAudioPlayer (Private)
- (void)changed:(const snd_player_state_t *)state;
@end

// From a player's event, on the run loop, with each change of its state
static void player_changed(snd_player_t *player, const snd_player_state_t *state,
                           void *user) {
  (void)player;
  [(NXAudioPlayer *)user changed:state];
}

static NXDuration duration_ms(uint32_t ms) {
  return (NXDuration)ms * NXMillisecond;
}

@implementation NXAudioPlayer

+ (NXAudioPlayer *)playerWithOutput:(NXAudioOutput *)output {
  return [[[self alloc] initWithOutput:output] autorelease];
}

- (id)initWithOutput:(NXAudioOutput *)output {
  self = [super init];
  if (self == nil) {
    return nil;
  }
  if (output == nil || !NXApplicationAddHandler(&audio_handler) || audio_queue == NULL) {
    [self release];
    return nil;
  }
  _output = [output retain];
  _player = snd_player_init_mp3(audio_queue, [output mixer], player_changed, self);
  if (_player == NULL) {
    [self release];
    return nil;
  }
  return self;
}

- (void)dealloc {
  // It waits for an event which is running, and the mixer, which is filling, as the
  // output's retained, to let go; and closes its streams, so those behind them go
  snd_player_deinit(_player);
  for (size_t i = 0; i < NXAUDIOPLAYER_STREAMS; i++) {
    [_streams[i] release];
  }
  [_target release];
  [_output release];
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// PLAYING

- (BOOL)playStream:(NXStream *)stream {
  if (stream == nil) {
    return NO;
  }
  // A place to keep it, while the player has what's behind it
  size_t slot = NXAUDIOPLAYER_STREAMS;
  @synchronized(self) {
    for (size_t i = 0; i < NXAUDIOPLAYER_STREAMS && slot == NXAUDIOPLAYER_STREAMS; i++) {
      if (_streams[i] == nil) {
        slot = i;
      }
    }
    if (slot == NXAUDIOPLAYER_STREAMS) {
      NXLog(@"-[NXAudioPlayer playStream:] too many streams are still being played");
      return NO;
    }
    sys_iostream_t *source = [stream takeStream];
    if (source == NULL) {
      return NO;
    }
    _streams[slot] = [stream retain];
    if (!snd_player_play(_player, source)) {
      // It's closed the source, so what's behind it can go
      [_streams[slot] release];
      _streams[slot] = nil;
      return NO;
    }
  }
  return YES;
}

- (void)pause {
  snd_player_pause(_player);
}

- (void)resume {
  snd_player_resume(_player);
}

- (void)stop {
  snd_player_stop(_player);
}

- (BOOL)seekTo:(NXDuration)position {
  if (position < 0) {
    return NO;
  }
  return snd_player_seek(_player, NXDurationMilliseconds(position)) ? YES : NO;
}

- (BOOL)setGain:(float)gain {
  return snd_player_set_gain(_player, gain) ? YES : NO;
}

///////////////////////////////////////////////////////////////////////////////
// STATE

- (NXAudioState)state {
  return (NXAudioState)snd_player_state(_player).event;
}

- (NXDuration)position {
  return duration_ms(snd_player_state(_player).position_ms);
}

- (NXDuration)duration {
  return duration_ms(snd_player_state(_player).duration_ms);
}

- (uint32_t)underruns {
  return snd_player_state(_player).underruns;
}

- (BOOL)setTarget:(id)target selector:(SEL)selector {
  if (target != nil) {
    const char *types = selector == NULL ? NULL : object_getMethodTypes(target, selector);
    if (NXMethodArguments(selector) != 1 || types == NULL ||
        !NXMethodReturnsScalar(types) || !NXMethodTakesObject(types)) {
      return NO;
    }
  }
  id old;
  @synchronized(self) {
    old = _target;
    _target = [target retain];
    _selector = target == nil ? NULL : selector;
  }
  [old release];
  return YES;
}

@end

@implementation NXAudioPlayer (Private)

// On the run loop. Once it's ended or failed, it's closed every stream it was given,
// so they can go. Then it's sent to the target, outside the lock.
- (void)changed:(const snd_player_state_t *)state {
  id target;
  SEL selector;
  NXStream *done[NXAUDIOPLAYER_STREAMS] = {nil};
  @synchronized(self) {
    if (state->event == snd_player_ended || state->event == snd_player_failed) {
      for (size_t i = 0; i < NXAUDIOPLAYER_STREAMS; i++) {
        done[i] = _streams[i];
        _streams[i] = nil;
      }
    }
    target = [_target retain];
    selector = _selector;
  }
  for (size_t i = 0; i < NXAUDIOPLAYER_STREAMS; i++) {
    [done[i] release];
  }
  if (target != nil) {
    void (*imp)(void) = (void (*)(void))objc_msg_lookup(target, selector);
    ((void (*)(id, SEL, id))imp)(target, selector, self);
  }
  [target release];
}

@end
