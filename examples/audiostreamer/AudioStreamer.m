#include "AudioStreamer.h"
#include <picofuse/net.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if !defined(STREAMER_URL)
#define STREAMER_URL "http://icecast.radiofrance.fr/fip-midfi.mp3"
#endif

@implementation AudioStreamer

static const char *names[] = {"stopped", "playing", "paused", "ended", "failed"};

- (void)dealloc {
  [_host release];
  [_path release];
  [super dealloc];
}

// The host, port and path of an http:// URL, or NO
- (BOOL)parseURL:(const char *)url {
  if (strncmp(url, "http://", 7) != 0) {
    return NO;
  }
  const char *host = url + 7;
  const char *path = strchr(host, '/');
  size_t n = path != NULL ? (size_t)(path - host) : strlen(host);
  char name[128];
  if (n == 0 || n >= sizeof(name)) {
    return NO;
  }
  memcpy(name, host, n);
  name[n] = '\0';
  _port = 80;
  char *colon = strchr(name, ':');
  if (colon != NULL) {
    int port = atoi(colon + 1);
    if (port <= 0 || port > 65535) {
      return NO;
    }
    *colon = '\0';
    _port = (uint16_t)port;
  }
  _host = [[NXString alloc] initWithCString:name];
  _path = [[NXString alloc] initWithCString:path != NULL ? path : "/"];
  return _host != nil && _path != nil;
}

// Waits for a byte from a connection, for five seconds at most
static BOOL next_byte(sys_iostream_t *conn, char *c) {
  for (int i = 0; i < 1000; i++) {
    if (sys_iostream_read(conn, c, 1) == 1) {
      return YES;
    }
    if (sys_iostream_eof(conn)) {
      return NO;
    }
    sys_sleep_ms(5);
  }
  return NO;
}

// Asks for the stream, and reads the response's headers a byte at a time, so that
// what's after them, the MP3, is the player's, or returns nil
- (NXStream *)openAddress:(NXString *)address {
  net_addr_t addr;
  if (!net_addr_parse([address cStr], &addr)) {
    return nil;
  }
  sys_iostream_t *conn = net_open(net_proto_tcp, &addr, _port, 0);
  if (conn == NULL) {
    NXLog(@"Can't connect to %@", _host);
    return nil;
  }
  char request[512];
  int len = snprintf(request, sizeof(request),
                     "GET %s HTTP/1.0\r\nHost: %s\r\nUser-Agent: picofuse\r\n"
                     "Accept: */*\r\n\r\n",
                     [_path cStr], [_host cStr]);
  if (len <= 0 || (size_t)len >= sizeof(request) ||
      sys_iostream_write(conn, request, (size_t)len) != (size_t)len) {
    sys_iostream_close(conn);
    return nil;
  }

  // Its status line, which has to be 200, then the rest, to the blank line
  char line[256];
  size_t at = 0;
  BOOL first = YES, ok = NO;
  char c;
  while (next_byte(conn, &c)) {
    if (c == '\r') {
      continue;
    }
    if (c != '\n') {
      if (at + 1 < sizeof(line)) {
        line[at++] = c;
      }
      continue;
    }
    line[at] = '\0';
    if (first) {
      NXLog(@"%s", line);
      ok = strstr(line, " 200") != NULL;
      first = NO;
    } else if (at == 0) {
      if (ok) {
        return [[[NXStream alloc] initWithStream:conn] autorelease];
      }
      break;
    }
    at = 0;
  }
  sys_iostream_close(conn);
  return nil;
}

// Looks up the station, once
- (void)lookup {
  @synchronized(self) {
    if (_looking) {
      return;
    }
    _looking = YES;
  }
  NXNetworkResolver *resolver = [NXNetworkResolver sharedResolver];
  [resolver setTarget:self selector:@selector(resolved:)];
  NXApplication *application = [NXApplication sharedApplication];
  if (![application attachEventSource:resolver] || ![resolver lookupHost:_host]) {
    NXLog(@"Can't look up %@", _host);
    [application terminateWithStatus:1];
  }
}

// Plays the stream from the station's first address
- (void)resolved:(NXNetworkEvent *)event {
  NXApplication *application = [NXApplication sharedApplication];
  if ([event type] != NXNetworkEventResolved) {
    NXLog(@"Can't find %@", _host);
    [application terminateWithStatus:1];
    return;
  }
  NXStream *stream = [self openAddress:[[event addresses] objectAtIndex:0]];
  if (stream == nil || ![_player playStream:stream]) {
    NXLog(@"Can't play http://%@:%u%@", _host, _port, _path);
    [application terminateWithStatus:1];
  }
}

// On a Pico W, the Wi-Fi network's joined, or couldn't be
- (void)network:(NXNetworkEvent *)event {
  switch ([event type]) {
  case NXNetworkEventConnected:
    NXLog(@"Joined %@", [[event network] name]);
    [self lookup];
    break;
  case NXNetworkEventBadPassword:
  case NXNetworkEventNotFound:
  case NXNetworkEventError:
    NXLog(@"Can't join the network");
    [[NXApplication sharedApplication] terminateWithStatus:1];
    break;
  default:
    break;
  }
}

// Each change, and once it's ended or failed, it quits
- (void)changed:(NXAudioPlayer *)player {
  NXAudioState state = [player state];
  NXLog(@"%s", names[state]);
  if (state == NXAudioEnded || state == NXAudioFailed) {
    [[NXApplication sharedApplication] terminateWithStatus:state == NXAudioEnded ? 0 : 1];
  }
}

- (void)tick:(NXTimer *)timer {
  (void)timer;
  NXLog(@"%u s, %u underruns", NXDurationMilliseconds([_player position]) / 1000,
        (unsigned)[_player underruns]);
}

- (void)applicationDidStart:(NXApplication *)application {
  NXArray *arguments = [[application environment] arguments];
  const char *url = [arguments count] > 0 ? [[arguments objectAtIndex:0] cStr] : STREAMER_URL;
  if (![self parseURL:url]) {
    NXLog(@"Not an http:// URL: %s", url);
    [application terminateWithStatus:1];
    return;
  }

#if defined(SYSTEM_NAME_PICO)
  _output = [[PimoroniAudioPack audioPack] retain];
#else
  _output = [[SDLAudio audio] retain];
#endif
  _player = [[NXAudioPlayer alloc] initWithOutput:_output];
  if (_player == nil) {
    NXLog(@"No sound output");
    [application terminateWithStatus:1];
    return;
  }
  [_player setTarget:self selector:@selector(changed:)];
  [[NXTimer timerWithInterval:10 * NXSecond repeats:YES target:self selector:@selector(tick:)]
      schedule];

#if defined(SYSTEM_NAME_PICO)
  // A Pico W joins the network first
#if defined(WIFI_SSID)
  NXNetworkInterface *wifi = [NXNetworkInterface defaultInterface];
  if (wifi != nil) {
    NXLog(@"Joining %s", WIFI_SSID);
    [wifi setTarget:self selector:@selector(network:)];
    NXString *password = nil;
#if defined(WIFI_PASSWORD)
    password = @WIFI_PASSWORD;
#endif
    if ([application attachEventSource:wifi] &&
        [wifi joinNetwork:[NXWirelessNetwork networkWithName:@WIFI_SSID] password:password]) {
      return;
    }
  }
#endif
  NXLog(@"No network: build it with WIFI_SSID and WIFI_PASSWORD set");
  [application terminateWithStatus:1];
#else
  [self lookup];
#endif
}

// The player before its output, which goes once nothing plays through it
- (void)applicationWillTerminate:(NXApplication *)application signal:(int)signal {
  (void)signal;
  [application detachEventSource:[NXNetworkResolver sharedResolver]];
  [_player release];
  _player = nil;
  [_output release];
  _output = nil;
}

@end
