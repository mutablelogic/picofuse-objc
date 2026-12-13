#include "../Application/NXApplication+Private.h"
#include "../Foundation/NXMethod+Private.h"
#include "NXAudioOutput+Private.h"
#include "NXStream+Private.h"
#include <runtime/gcc/runtime.h>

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
  // output's retained, to let go; and closes its streams, and what's behind them goes
  snd_player_deinit(_player);
  [_target release];
  [_output release];
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// PLAYING

- (BOOL)playStream:(NXStream *)stream {
  // What's behind it goes with it, when the player closes it, as it does if it can't
  // play it
  sys_iostream_t *source = stream == nil ? NULL : [stream takeStream];
  if (source == NULL) {
    return NO;
  }
  return snd_player_play(_player, source) ? YES : NO;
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
    if (types == NULL || NXMethodArguments(selector) != 1 ||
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

// On the run loop, in its event, which has a pool: it's sent to the target, outside the
// lock. The player's kept until the event's done, as a target which releases it would
// otherwise wait in -dealloc for the event it's in.
- (void)changed:(const snd_player_state_t *)state {
  (void)state;
  id target;
  SEL selector;
  @synchronized(self) {
    target = [_target retain];
    selector = _selector;
  }
  if (target != nil) {
    [[self retain] autorelease];
    void (*imp)(void) = (void (*)(void))objc_msg_lookup(target, selector);
    ((void (*)(id, SEL, id))imp)(target, selector, self);
  }
  [target release];
}

@end
