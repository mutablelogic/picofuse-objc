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

// A display from its description, which is decoded as the class it names, or nil,
// which is logged with what to check
static NXDisplay *make_display(id description) {
  if (![description isKindOfClass:[NXMap class]]) {
    NXLog(@"NXDeviceManager: a display isn't a JSON object");
    return nil;
  }
  NXString *name = [description objectForKey:CLASS_KEY];
  Class cls = [name isKindOfClass:[NXString class]] ? objc_lookupClass([name cStr]) : Nil;
  if (cls == Nil || !class_conformsTo(cls, (objc_protocol_t *)@protocol(NXDisplayDevice))) {
    NXLog(@"NXDeviceManager: a display's @class, %@, isn't a display device which is linked",
          name);
    return nil;
  }
  NXArchive *archive = [NXArchive JSONDecoderWithObject:description];
  NXDisplay *display = [archive decodeObjectOfClass:cls forKey:nil];
  if (display != nil && ![archive failed]) {
    return display;
  }

  // Its settings are wrong, or it couldn't be had
  NXString *failure = [archive failure];
  if (failure != nil && ![failure hasPrefix:@"-["]) {
    NXLog(@"NXDeviceManager: %@ can't be made: %@", name, failure);
  } else {
    NXLog(@"NXDeviceManager: no %@: %@", name, [cls displayHint]);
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
  if ([display isKindOfClass:[NXArray class]]) {
    for (id each in display) {
      if (_display == nil) {
        _display = [make_display(each) retain];
      }
    }
  } else if (display != nil) {
    _display = [make_display(display) retain];
  }
  return self;
}

- (void)dealloc {
  [_display release];
  [_devices release];
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// PROPERTIES

- (NXMap *)devices {
  return _devices;
}

- (NXDisplay *)display {
  return _display;
}

@end
