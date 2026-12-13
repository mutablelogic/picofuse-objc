#include <Devices/Devices.h>
#include <runtime/gcc/runtime.h>
#include <string.h>

///////////////////////////////////////////////////////////////////////////////
// GLOBALS

// The most layers there can be, which is the shipped descriptions, the program's, and
// a local one, and more than enough
#define LAYERS_MAX 8

// The keys of the description
#define CLASS_KEY @"@class"
#define DISPLAY_KEY @"display"
#define AUDIO_KEY @"audio"
#define BOARD_KEY @"board"
#define VOLUMES_KEY @"volumes" // the Filesystem framework's, which NXFileManager mounts

// The flag which names a file of another layer, on a host
#define DEVICES_FLAG @"devices"

// The layers registered before main(), in order, which are only written then
static struct {
  const char *name;
  const char *json;
} layers[LAYERS_MAX];
static size_t layers_count = 0;

///////////////////////////////////////////////////////////////////////////////
// PRIVATE FUNCTIONS

// A layer, from JSON, which is a map, or nil, which is logged
static NXMap *read_layer(NXString *name, NXStream *stream) {
  NXArchive *archive = [NXArchive JSONDecoderWithStream:stream];
  NXMap *layer = [archive decodeObjectOfClass:[NXMap class] forKey:nil];
  if ([archive failed] || layer == nil) {
    NXLog(@"NXDeviceManager: %@ can't be read: %@", name,
          [archive failure] ?: @"it isn't a JSON object");
    return nil;
  }
  return layer;
}

// A file's layer, or nil, which is logged
static NXMap *read_file(NXString *path) {
#if defined(SYSTEM_NAME_PICO)
  NXLog(@"NXDeviceManager: %@ can't be read on a Pico", path);
  return nil;
#else
  NXStream *stream = [[[NXStream alloc] initWithStream:sys_file_open([path cStr],
                                                                     sys_iostream_event_read)]
      autorelease];
  if (stream == nil) {
    NXLog(@"NXDeviceManager: %@ can't be opened", path);
    return nil;
  }
  return read_layer(path, stream);
#endif
}

// A value merged over another: an object is merged into an object, key by key, unless
// it's of a different class, and into each of an array, unless it has a class.
// Anything else replaces what's there.
static id merge(id base, id over) {
  if (![over isKindOfClass:[NXMap class]]) {
    return over;
  }
  NXString *overClass = [over objectForKey:CLASS_KEY];
  if ([base isKindOfClass:[NXArray class]]) {
    if (overClass != nil) {
      return over;
    }
    NXArray *merged = [NXArray arrayWithCapacity:[base count]];
    for (id each in base) {
      [merged appendObject:merge(each, over)];
    }
    return merged;
  }
  if (![base isKindOfClass:[NXMap class]]) {
    return over;
  }
  NXString *baseClass = [base objectForKey:CLASS_KEY];
  if (overClass != nil && baseClass != nil && ![overClass isEqual:baseClass]) {
    return over;
  }
  NXMap *merged = [NXMap mapWithCapacity:[base count] + [over count]];
  for (id key in [base allKeys]) {
    [merged setObject:[base objectForKey:key] forKey:key];
  }
  for (id key in [over allKeys]) {
    [merged setObject:merge([base objectForKey:key], [over objectForKey:key]) forKey:key];
  }
  return merged;
}

// A device from its description, which is decoded as the class it names, which
// conforms to a protocol, or nil, which is logged with what to check. The key is where
// it is in the description, such as display.
static id make_device(NXString *key, id description, objc_protocol_t *protocol,
                      const char *kind) {
  if (![description isKindOfClass:[NXMap class]]) {
    NXLog(@"NXDeviceManager: %@ isn't a JSON object", key);
    return nil;
  }
  NXString *name = [description objectForKey:CLASS_KEY];
  Class cls = [name isKindOfClass:[NXString class]] ? objc_lookupClass([name cStr]) : Nil;
  if (cls == Nil || !class_conformsTo(cls, protocol)) {
    NXLog(@"NXDeviceManager: %@'s @class, %@, isn't %s which is linked", key, name, kind);
    return nil;
  }
  NXArchive *archive = [NXArchive JSONDecoderWithObject:description];
  id device = [archive decodeObjectOfClass:cls forKey:nil];
  if (device != nil && ![archive failed]) {
    return device;
  }

  // Its settings are wrong, or it couldn't be had
  NXString *failure = [archive failure];
  if (failure != nil && ![failure hasPrefix:@"-["]) {
    NXLog(@"NXDeviceManager: %@, %@, can't be made: %@", key, name, failure);
  } else {
    NXLog(@"NXDeviceManager: no %@, %@: %@", key, name, [cls deviceHint]);
  }
  return nil;
}

// The device a key describes, or the first of several which can be had
static id make_first_device(NXString *key, id description, objc_protocol_t *protocol,
                            const char *kind) {
  if (![description isKindOfClass:[NXArray class]]) {
    return make_device(key, description, protocol, kind);
  }
  for (id each in description) {
    id device = make_device(key, each, protocol, kind);
    if (device != nil) {
      return device;
    }
  }
  return nil;
}

///////////////////////////////////////////////////////////////////////////////
// PUBLIC FUNCTIONS

void NXDeviceManagerRegister(const char *name, const char *json) {
  if (name == NULL || json == NULL || layers_count >= LAYERS_MAX) {
    return;
  }
  layers[layers_count].name = name;
  layers[layers_count].json = json;
  layers_count++;
}

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

@implementation NXDeviceManager

+ (NXArray *)commandLineFlags {
#if defined(SYSTEM_NAME_PICO)
  return nil;
#else
  return [NXArray arrayWithObjects:[NXArgument argumentWithName:DEVICES_FLAG short:nil default:@""],
                                   nil];
#endif
}

- (id)initWithFlags:(NXMap *)flags {
  self = [super init];
  if (self == nil) {
    return nil;
  }

  // The layers, merged in order, and then the file --devices names, if there's one
  id devices = [NXMap map];
  for (size_t i = 0; i < layers_count; i++) {
    NXStream *stream = [NXStream streamWithBytes:layers[i].json length:strlen(layers[i].json)];
    NXMap *layer = read_layer([NXString stringWithCString:layers[i].name], stream);
    if (layer != nil) {
      devices = merge(devices, layer);
    }
  }
  NXString *path = [flags objectForKey:DEVICES_FLAG];
  if ([path length] > 0) {
    NXMap *layer = read_file(path);
    if (layer != nil) {
      devices = merge(devices, layer);
    }
  }
  _devices = [devices retain];

  // The display, or the first which can be had
  id display = [_devices objectForKey:DISPLAY_KEY];
  if (display != nil) {
    _display = [make_first_device(DISPLAY_KEY, display,
                                  (objc_protocol_t *)@protocol(NXDisplayDevice), "a display")
                    retain];
  }

  // The sound output, or the first which can be had
  id audio = [_devices objectForKey:AUDIO_KEY];
  if (audio != nil) {
    _audio = [make_first_device(AUDIO_KEY, audio, (objc_protocol_t *)@protocol(NXAudioDevice),
                                "a sound output") retain];
  }

  // Every other device, which sends input, attached to the application, which reads
  // it once it runs, with a mouse's pointer kept within the display
  _inputs = [[NXArray alloc] init];
  _named = [[NXMap alloc] init];
  NXApplication *application = [NXApplication sharedApplication];
  for (NXString *key in [_devices allKeys]) {
    id description = [_devices objectForKey:key];
    if ([key isEqual:DISPLAY_KEY] || [key isEqual:AUDIO_KEY] || [key isEqual:BOARD_KEY] ||
        [key isEqual:VOLUMES_KEY]) {
      continue;
    }
    id<NXInputDevice> input =
        make_first_device(key, description, (objc_protocol_t *)@protocol(NXInputDevice),
                          "an input device");
    if (input == nil) {
      continue;
    }
    if (_display != nil && [(id)input respondsToSelector:@selector(setPointerSize:)]) {
      [input setPointerSize:[_display size]];
    }
    if (![application attachEventSource:(id<NXEventSource>)input]) {
      NXLog(@"NXDeviceManager: %@ can't be read: %@", key, [object_getClass(input) deviceHint]);
      continue;
    }
    [_inputs appendObject:input];
    [_named setObject:input forKey:key];
  }
  return self;
}

- (void)dealloc {
  NXApplication *application = [NXApplication sharedApplication];
  for (id input in _inputs) {
    [application detachEventSource:input];
  }
  [_named release];
  [_inputs release];
  [_display release];
  [_audio release];
  [_devices release];
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// INPUT

- (BOOL)setTarget:(id)target selector:(SEL)selector {
  BOOL ok = YES;
  if ([_display conformsTo:@protocol(NXInputDevice)] &&
      ![(id<NXInputDevice>)_display setTarget:target selector:selector]) {
    ok = NO;
  }
  for (id<NXInputDevice> input in _inputs) {
    if (![input setTarget:target selector:selector]) {
      ok = NO;
    }
  }
  return ok;
}

///////////////////////////////////////////////////////////////////////////////
// PROPERTIES

- (NXMap *)devices {
  return _devices;
}

- (NXArray *)inputs {
  return _inputs;
}

- (NXDisplay *)display {
  return _display;
}

- (NXAudioOutput *)audio {
  return _audio;
}

- (id<NXSensorDevice>)sensorNamed:(NXString *)name {
  id device = name == nil ? nil : [_named objectForKey:name];
  return [device conformsTo:@protocol(NXSensorDevice)] ? device : nil;
}

@end
