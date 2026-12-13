// NXAudioVoice, through SDLAudio with SDL's dummy driver on a host, or a Pimoroni Pico
// Audio Pack on a Pico: a wave plays once it's started, until it's stopped and has
// released; its settings are checked; a sample plays through and stops, unless it
// loops, and one without a root can't change its frequency; a voice can't be had past
// the output's eight; and a voice deallocated while it plays waits until it's silent.
// Where there's no output, as without SDL, there's nothing to test.
#include <Audio/Audio.h>
#include <Devices/Devices.h>
#include <picofuse/hw.h>
#include <test/test.h>
#if !defined(SYSTEM_NAME_PICO)
#include <stdlib.h>
#endif

#define RATE 44100

// Whether a voice stops playing within a time
static BOOL stops_within(NXAudioVoice *voice, uint32_t ms) {
  uint64_t start = sys_timestamp_ms();
  while ([voice isPlaying]) {
    if (sys_timestamp_ms() - start > ms) {
      return NO;
    }
    sys_sleep_ms(1);
  }
  return YES;
}

// A tenth of a second of a 1 kHz tone, in memory
static int16_t tone[RATE / 10];

test_main(0) {
  hw_init();
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
#if defined(SYSTEM_NAME_PICO)
  NXAudioOutput *output = [[PimoroniAudioPack audioPack] retain];
#else
  setenv("SDL_AUDIO_DRIVER", "dummy", 1);
  NXAudioOutput *output = [[SDLAudio audio] retain];
#endif
  if (output == nil) {
    sys_printf("[audio_002] no audio output\n");
    [pool release];
    return;
  }
  for (size_t i = 0; i < sizeof(tone) / sizeof(tone[0]); i++) {
    tone[i] = (int16_t)((i / 22) % 2 ? 8000 : -8000);
  }

  // Wrong arguments
  test_assert([NXAudioVoice voiceWithOutput:nil wave:NXAudioWaveSine frequency:440] == nil);
  test_assert([NXAudioVoice voiceWithOutput:output wave:NXAudioWaveSine frequency:0] == nil);
  test_assert([NXAudioVoice voiceWithOutput:output wave:NXAudioWaveSine frequency:RATE] == nil);
  test_assert([NXAudioVoice voiceWithOutput:output wave:(NXAudioWave)99 frequency:440] == nil);
  test_assert([NXAudioVoice voiceWithOutput:output sample:nil rate:RATE] == nil);
  test_assert([NXAudioVoice voiceWithOutput:output sample:[NXData data] rate:RATE] == nil);
  test_assert([[[NXAudioVoice alloc] initWithOutput:output
                                            samples:tone
                                              count:4410
                                               rate:RATE
                                               root:0
                                          loopStart:4410] autorelease] == nil);

  // A wave: silent until it's started, and playing until it's stopped and released
  NXAudioVoice *sine = [NXAudioVoice voiceWithOutput:output wave:NXAudioWaveSine frequency:440];
  test_assert(sine != nil && [sine output] == output);
  test_assert(![sine isPlaying]);
  [sine start];
  test_assert([sine isPlaying]);
  sys_sleep_ms(50);
  test_assert([sine isPlaying]);
  test_assert([sine setFrequency:880] && ![sine setFrequency:0]);
  test_assert([sine setGain:0.5f] && ![sine setGain:1.5f] && ![sine setGain:-0.1f]);
  test_assert([sine setPan:-1] && [sine setPan:1] && ![sine setPan:1.5f]);
  test_assert(![sine setDuty:0.25f]); // not a square
  [sine stop];
  test_assert(stops_within(sine, 100));

  // A square's duty, and an envelope: its release is waited for
  NXAudioVoice *square = [NXAudioVoice voiceWithOutput:output
                                                  wave:NXAudioWaveSquare
                                             frequency:220];
  test_assert(square != nil);
  test_assert([square setDuty:0.25f] && ![square setDuty:0] && ![square setDuty:1]);
  NXAudioEnvelope tooLong = {0, 0, 1, 61 * NXSecond};
  NXAudioEnvelope negative = {-NXMillisecond, 0, 1, 0};
  NXAudioEnvelope loud = {0, 0, 1.5f, 0};
  test_assert(![square setEnvelope:&tooLong] && ![square setEnvelope:&negative]);
  test_assert(![square setEnvelope:&loud]);
  NXAudioEnvelope pluck = {5 * NXMillisecond, 50 * NXMillisecond, 0.3f, 200 * NXMillisecond};
  test_assert([square setEnvelope:&pluck]);
  [square start];
  sys_sleep_ms(100);
  [square stop];
  sys_sleep_ms(50);
  test_assert([square isPlaying]); // releasing
  test_assert(stops_within(square, 400));
  test_assert([square setEnvelope:NULL]);

  // A sample plays through, then stops; one that loops plays on, and with a root, it
  // can change its frequency
  NXData *data = [NXData dataWithBytes:tone length:sizeof(tone)];
  NXAudioVoice *once = [NXAudioVoice voiceWithOutput:output sample:data rate:RATE];
  test_assert(once != nil);
  test_assert(![once setFrequency:880]); // no root
  [once start];
  test_assert([once isPlaying]);
  test_assert(stops_within(once, 400));
  NXAudioVoice *loop = [[[NXAudioVoice alloc] initWithOutput:output
                                                      samples:tone
                                                        count:sizeof(tone) / sizeof(tone[0])
                                                         rate:RATE
                                                         root:1000
                                                    loopStart:0] autorelease];
  test_assert(loop != nil);
  test_assert([loop setFrequency:500]); // twice as long
  [loop start];
  sys_sleep_ms(500);
  test_assert([loop isPlaying]);
  [loop stop];
  test_assert(stops_within(loop, 100));

  // Started and deallocated at once, before it's mixed: it's waited for until the
  // mixer's let go, so its copy of the sample can go
  for (int i = 0; i < 20; i++) {
    NXAudioVoice *quick = [[NXAudioVoice alloc] initWithOutput:output
                                                         sample:data
                                                           rate:RATE
                                                           root:0
                                                      loopStart:NXAudioNoLoop];
    test_assert(quick != nil);
    [quick start];
    sys_sleep_ms((uint32_t)i % 3);
    [quick release];
  }

  // Eight voices at most: four here already, so four more, then none
  NXAudioVoice *more[4];
  for (int i = 0; i < 4; i++) {
    more[i] = [[NXAudioVoice alloc] initWithOutput:output
                                              wave:NXAudioWaveTriangle
                                         frequency:330];
    test_assert(more[i] != nil);
  }
  test_assert([NXAudioVoice voiceWithOutput:output wave:NXAudioWaveSine frequency:440] == nil);

  // Deallocated while it plays, with a long release: it's waited for, so its slot's
  // free for another once it's gone
  NXAudioEnvelope slow = {0, 0, 1, 300 * NXMillisecond};
  test_assert([more[0] setEnvelope:&slow]);
  [more[0] start];
  sys_sleep_ms(300); // sounding, as SDL's dummy driver can take a while to mix a block
  uint64_t start = sys_timestamp_ms();
  [more[0] release];
  uint64_t waited = sys_timestamp_ms() - start;
  sys_printf("[audio_002] deallocated in %u ms\n", (unsigned)waited);
  test_assert(waited >= 200);
  sys_sleep_ms(50); // the mixer reclaims its slot
  NXAudioVoice *again = [NXAudioVoice voiceWithOutput:output wave:NXAudioWaveSine frequency:440];
  test_assert(again != nil);
  for (int i = 1; i < 4; i++) {
    [more[i] release];
  }

  [pool release];
  [output release];
}
