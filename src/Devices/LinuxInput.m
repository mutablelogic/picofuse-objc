#include "NXDisplayDevice+Private.h"
#if defined(SYSTEM_NAME_LINUX)
#include <unistd.h>
#endif

@interface LinuxInput (Private) <NXEventSourcePrivate>
@end

@implementation LinuxInput

+ (LinuxInput *)inputWithPath:(NXString *)path target:(id)target selector:(SEL)selector {
  if (path == nil || target == nil || selector == NULL || NXMethodArguments(selector) != 1) {
    return nil;
  }
  const char *types = object_getMethodTypes(target, selector);
  if (types == NULL || !NXMethodReturnsScalar(types) || !NXMethodTakesObject(types)) {
    return nil;
  }
  LinuxInput *input = [[[self alloc] init] autorelease];
  if (input != nil) {
    input->_path = [path copy];
    input->_target = [target retain];
    input->_selector = selector;
  }
  return input;
}

- (void)dealloc {
  [_path release];
  [_target release];
  [super dealloc];
}

- (NXString *)path {
  return _path;
}

- (BOOL)setTarget:(id)target selector:(SEL)selector {
  if (!NXDeviceTargetIsValid(target, selector)) {
    return NO;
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

- (void)setPointerSize:(NXSize)size {
  @synchronized(self) {
    _size = size;
  }
}


- (void)setPointerSize:(NXSize)size rotation:(uint16_t)rotation {
  @synchronized(self) {
    _size = size;
    _pointerRotation = rotation;
  }
}

- (void)setPointerSpeed:(float)speed {
  @synchronized(self) {
    _pointerSpeed = speed;
  }
}

- (void)setExclusive:(BOOL)exclusive {
  @synchronized(self) {
    _exclusive = exclusive;
  }
}

- (BOOL)isAttached {
  BOOL attached;
  @synchronized(self) {
    attached = _device != NULL;
  }
  return attached;
}

- (NXString *)description {
  return [NXString stringWithFormat:@"<LinuxInput %@>", _path];
}

///////////////////////////////////////////////////////////////////////////////
// INPUT DEVICE

// YES if a device can be read, which is only on Linux
static BOOL readable(NXString *path) {
#if defined(SYSTEM_NAME_LINUX)
  return access([path cStr], R_OK) == 0;
#else
  (void)path;
  return NO;
#endif
}

// Its settings are path, which it has to have, rotate, as its display's turned, speed,
// for a mouse's pointer, which is 1 without it, and exclusive, which is true without it
- (id)initWithArchive:(NXArchive *)archive {
  NXString *path = [archive decodeObjectOfClass:[NXString class] forKey:@"path"];
  uint16_t rotation = (uint16_t)NXDisplaySetting(archive, @"rotate", 0, UINT16_MAX);
  float speed = [archive containsKey:@"speed"] ? [archive decodeFloat32ForKey:@"speed"] : 1;
  BOOL exclusive = [archive containsKey:@"exclusive"] ? [archive decodeBoolForKey:@"exclusive"] : YES;
  if ([path length] == 0) {
    [archive failWithReason:@"path is the device it reads, such as /dev/input/event0"];
  }
  // One which can't be read isn't made, so the next of several is tried
  if ([archive failed] || !readable(path) || (self = [super init]) == nil) {
    [self release];
    return nil;
  }
  _path = [path copy];
  _pointerRotation = rotation;
  _pointerSpeed = speed;
  _exclusive = exclusive;
  return self;
}

- (BOOL)encodeWithArchive:(NXArchive *)archive {
  return [archive encodeObject:_path forKey:@"path"] &&
         [archive encodeUnsignedInt32:_pointerRotation forKey:@"rotate"] &&
         [archive encodeFloat32:_pointerSpeed forKey:@"speed"] &&
         [archive encodeBool:_exclusive forKey:@"exclusive"];
}

+ (NXString *)deviceHint {
  return @"It needs Linux, and to be read, as root or in the input group";
}

@end

@implementation LinuxInput (Private)

// picofuse's evdev HID device, which opens the device, or NO, which is logged, if it
// can't be, or it isn't Linux
- (BOOL)attachToHID:(hid_t *)hid {
  BOOL attached;
  @synchronized(self) {
    if (_device == NULL) {
      hid_evdev_config_t config = {.width = _size.width,
                                   .height = _size.height,
                                   .exclusive = _exclusive ? true : false,
                                   .pointer_rotation = _pointerRotation,
                                   .pointer_speed = _pointerSpeed};
      _device = hid_register_evdev(hid, [_path cStr], &config, NULL);
    }
    attached = _device != NULL;
  }
  if (!attached) {
    NXLog(@"LinuxInput: %@ can't be read: %@", _path, [LinuxInput deviceHint]);
  }
  return attached;
}

- (void)detachFromHID:(hid_t *)hid {
  @synchronized(self) {
    if (_device != NULL) {
      hid_deregister(hid, _device);
      _device = NULL;
    }
  }
}

- (BOOL)ownsEvent:(hid_event_t *)event {
  BOOL owns;
  @synchronized(self) {
    owns = _device != NULL && event->device == _device;
  }
  return owns;
}

// Keys and moves go to the target, if it's still attached, as it may have been
// detached since the application found it was
- (void)handleEvent:(hid_event_t *)event {
  if (![self ownsEvent:event]) {
    return;
  }
  id target;
  SEL selector;
  @synchronized(self) {
    target = [_target retain];
    selector = _selector;
  }
  NXDeviceSendInput(target, selector, event, self);
  [target release];
}

@end
