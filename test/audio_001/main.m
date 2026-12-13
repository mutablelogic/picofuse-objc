// NXAudioPlayer, through SDLAudio with SDL's dummy driver on a host, or a Pimoroni Pico
// Audio Pack on a Pico: refused before the application runs, and a second player. While
// it runs, a second of MP3 from memory is played to its end, each change sent to the
// target, playing then ended, at its full length, without an underrun, though its
// NXStream's closed once it's given; played again, five times over, and stopped; and
// what isn't an MP3 fails, and the target releases the player, which goes once the
// event's done. A stream which is closed, or none, isn't played, nor a target without a
// selector. It's all run twice, on one worker and then on every core. Where there's no
// output, as without SDL, there's nothing to test.
#include <Audio/Audio.h>
#include <Devices/Devices.h>
#include <picofuse/hw.h>
#include <test/test.h>
#if !defined(SYSTEM_NAME_PICO)
#include <stdlib.h>
#endif

#include "vbr_mp3.h"

// Long enough for every step, at most
#define TIMEOUT_MS 20000

@interface Listener : NXObject <NXApplicationDelegate> {
@public
  NXAudioOutput *output;
  NXAudioPlayer *player;
  NXTimer *timeout; // invalidated before it terminates, so it's not in the next run
  NXAudioState told[16]; // the changes, in order
  unsigned tells;
  unsigned step; // 0 played, 1 played again and stopped, 2 not an MP3
  NXDuration position, duration;
  uint32_t underruns;
}
@end

@implementation Listener

- (void)fail:(NXTimer *)timer {
  (void)timer;
  @synchronized(self) {
    sys_printf("[audio_001] timed out at step %u, %u changes\n", step, tells);
    [[NXApplication sharedApplication] terminateWithStatus:1];
  }
}

- (void)stop:(NXTimer *)timer {
  (void)timer;
  @synchronized(self) {
    [player stop];
    test_assert([player state] == NXAudioStopped);
  }
}

- (void)changed:(NXAudioPlayer *)sender {
  // Each change is its own event, which may be on another core
  @synchronized(self) {
    test_assert(sender == player && tells < 16);
    NXAudioState state = [sender state];
    told[tells++] = state;
    if (step == 0 && state == NXAudioEnded) {
      position = [sender position];
      duration = [sender duration];
      underruns = [sender underruns];
      step = 1;
      // Each instead of the last, which the player closes, so none is kept
      for (int i = 0; i < 5; i++) {
        NXStream *stream = [NXStream streamWithBytes:_vbr_mp3 length:_vbr_mp3_len];
        test_assert([player playStream:stream]);
      }
    } else if (step == 1 && state == NXAudioPlaying) {
      // Only once it's told it's playing, as the state's read when the message
      // is sent, and on another core, it may be sent after the timer's fired
      test_assert([[NXTimer timerWithInterval:200 * NXMillisecond
                                      repeats:NO
                                       target:self
                                     selector:@selector(stop:)] schedule]);
    } else if (step == 1 && state == NXAudioStopped) {
      step = 2;
      test_assert([player playStream:[NXStream streamWithString:@"this isn't an MP3"]]);
    } else if (step == 2 && state == NXAudioFailed) {
      // Released in its own event
      [player release];
      player = nil;
      [timeout invalidate];
      [[NXApplication sharedApplication] terminateWithStatus:0];
    }
  }
}

- (void)applicationDidStart:(NXApplication *)application {
  player = [[NXAudioPlayer alloc] initWithOutput:output];
  test_assert(player != nil);
  test_assert([NXAudioPlayer playerWithOutput:output] == nil); // there's one
  test_assert([player setTarget:self selector:@selector(changed:)]);
  test_assert(![player setTarget:self selector:@selector(applicationDidStart:watchdogReset:)]);
  test_assert(![player setTarget:self selector:NULL]);
  test_assert([player state] == NXAudioStopped);
  test_assert(![player playStream:nil]);
  NXStream *closed = [NXStream streamWithBytes:_vbr_mp3 length:_vbr_mp3_len];
  [closed close];
  test_assert(![player playStream:closed]);
  test_assert(![player seekTo:0]); // not playing
  // Its bytes are the player's, though it's closed
  NXStream *stream = [NXStream streamWithBytes:_vbr_mp3 length:_vbr_mp3_len];
  test_assert([player playStream:stream]);
  [stream close];
  test_assert([player state] == NXAudioPlaying);
  timeout = [NXTimer timerWithInterval:TIMEOUT_MS * NXMillisecond
                               repeats:NO
                                target:self
                              selector:@selector(fail:)];
  test_assert([timeout schedule]);
  (void)application;
}

@end

// Plays it all with a number of workers, 0 for one on every core
static void run(NXAudioOutput *output, uint8_t workers) {
  Listener *listener = [Listener new];
  listener->output = output;
  NXApplication *application = [NXApplication sharedApplication];
  [application setWorkers:workers];
  [application setDelegate:listener];
  test_assert([application run] == 0);
  [application setDelegate:nil];

  // Played to its end, then again and stopped, then failed
  sys_printf("[audio_001] %u workers: %u changes, played %u of %u ms, %u underruns\n",
             workers, listener->tells, NXDurationMilliseconds(listener->position),
             NXDurationMilliseconds(listener->duration), listener->underruns);
  static const NXAudioState expected[] = {NXAudioEnded, NXAudioPlaying, NXAudioStopped,
                                          NXAudioPlaying, NXAudioFailed};
  test_assert(listener->tells == 6 && listener->told[0] == NXAudioPlaying);
  for (unsigned i = 0; i < 5; i++) {
    test_assert(listener->told[i + 1] == expected[i]);
  }
  test_assert(NXDurationMilliseconds(listener->duration) == 1000);
  test_assert(NXDurationMilliseconds(listener->position) >= 990);
  test_assert(listener->underruns == 0);
  test_assert(listener->player == nil);
  [listener release];
}

test_main(0) {
  hw_init(); // as NXApplicationMain does
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
#if defined(SYSTEM_NAME_PICO)
  NXAudioOutput *output = [[PimoroniAudioPack audioPack] retain];
#else
  setenv("SDL_AUDIO_DRIVER", "dummy", 1);
  NXAudioOutput *output = [[SDLAudio audio] retain];
#endif
  if (output == nil) {
    sys_printf("[audio_001] no audio output\n");
    [pool release];
    return;
  }
  // An I2S clock's as close as it can be
  sys_printf("[audio_001] %u Hz\n", [output rate]);
  test_assert([output rate] > 44100 * 999 / 1000 && [output rate] < 44100 * 1001 / 1000);
  test_assert([output channels] == 2);
  test_assert(![output setGain:2.5f] && [output setGain:1.0f]);

  // Not until the application runs
  test_assert([NXAudioPlayer playerWithOutput:output] == nil);
  test_assert([NXAudioPlayer playerWithOutput:nil] == nil);

  run(output, 1);
  run(output, 0);

  // The players are gone, before their output, which goes once nothing plays through it
  [output release];
  [pool release];
}
