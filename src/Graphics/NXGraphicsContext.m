#include "NXGraphicsContext+Private.h"
#include "NXStream+Private.h"
#include <Graphics/Graphics.h>
#include <picofuse/pix.h>

// pix's point and size for ours
static inline pix_point_t pix_point(NXPoint point) {
  return (pix_point_t){.x = point.x, .y = point.y};
}

static inline pix_size_t pix_size(NXSize size) {
  return (pix_size_t){.w = size.width, .h = size.height};
}

@implementation NXGraphicsContext

- (NXSize)size {
  pix_bitmap_t *bitmap = _bitmap;
  if (bitmap == NULL) {
    return NXMakeSize(0, 0);
  }
  return NXMakeSize(bitmap->size.w, bitmap->size.h);
}

- (BOOL)blending {
  pix_bitmap_t *bitmap = _bitmap;
  return bitmap == NULL || bitmap->op == PIX_BLEND;
}

- (void)setBlending:(BOOL)blending {
  pix_bitmap_set_op(_bitmap, blending ? PIX_BLEND : PIX_SET);
}

- (void)fillWithColor:(NXColor *)color {
  pix_bitmap_t *bitmap = _bitmap;
  if (bitmap != NULL && color != nil) {
    pix_bitmap_fill_rect(bitmap, (pix_point_t){0}, bitmap->size, [color rgbaValue]);
  }
}

- (void)fillRect:(NXRect)rect withColor:(NXColor *)color {
  if (_bitmap != NULL && color != nil) {
    pix_bitmap_fill_rect(_bitmap, pix_point(rect.origin), pix_size(rect.size),
                         [color rgbaValue]);
  }
}

- (void)drawLineFrom:(NXPoint)from to:(NXPoint)to withColor:(NXColor *)color {
  if (_bitmap != NULL && color != nil) {
    pix_bitmap_draw_line(_bitmap, pix_point(from), pix_point(to), [color rgbaValue]);
  }
}

- (void)setColor:(NXColor *)color atPoint:(NXPoint)point {
  if (_bitmap != NULL && color != nil) {
    pix_bitmap_set_pixel(_bitmap, pix_point(point), [color rgbaValue]);
  }
}

- (NXColor *)colorAtPoint:(NXPoint)point {
  pix_bitmap_t *bitmap = _bitmap;
  if (bitmap == NULL || point.x < 0 || point.y < 0 || point.x >= bitmap->size.w ||
      point.y >= bitmap->size.h) {
    return nil;
  }
  return [NXColor colorWithRGBA:pix_bitmap_get_pixel(bitmap, pix_point(point))];
}

- (BOOL)drawJPEGFromStream:(NXStream *)stream
                    inRect:(NXRect)rect
                background:(NXColor *)background {
  pix_bitmap_t *bitmap = _bitmap;
  // A byte peeked at from a stream which can't go back isn't in its stream
  sys_iostream_t *input = [stream stream];
  if (bitmap == NULL || input == NULL || [stream hasPeeked]) {
    return NO;
  }
  pix_jpeg_t *jpeg = pix_jpeg_init(input);
  if (jpeg == NULL) {
    return NO;
  }

  // Its size at the scale which fits, centered
  uint8_t scale = pix_jpeg_scale_to_fit(jpeg, pix_size(rect.size));
  pix_size_t full = pix_jpeg_size(jpeg);
  int32_t w = full.w >> scale, h = full.h >> scale;
  int32_t x = rect.origin.x + ((int32_t)rect.size.width - w) / 2;
  int32_t y = rect.origin.y + ((int32_t)rect.size.height - h) / 2;

  // The rest of the rectangle: above it, below it, and either side of it
  if (background != nil) {
    pix_color_t color = [background rgbaValue];
    int32_t left = rect.origin.x, top = rect.origin.y;
    int32_t right = left + rect.size.width, bottom = top + rect.size.height;
    int32_t above = y > top ? y : top, below = y + h < bottom ? y + h : bottom;
    int32_t before = x > left ? x : left, after = x + w < right ? x + w : right;
    NXRect bands[4] = {
        NXMakeRect(left, top, rect.size.width, above - top),
        NXMakeRect(left, below, rect.size.width, bottom - below),
        NXMakeRect(left, above, before - left, below - above),
        NXMakeRect(after, above, right - after, below - above),
    };
    for (size_t i = 0; i < 4; i++) {
      if (bands[i].size.width > 0 && bands[i].size.height > 0) {
        pix_bitmap_fill_rect(bitmap, pix_point(bands[i].origin), pix_size(bands[i].size),
                             color);
      }
    }
  }

  BOOL drawn = pix_jpeg_draw(jpeg, bitmap, (pix_point_t){(int16_t)x, (int16_t)y}, scale);
  pix_jpeg_deinit(jpeg);
  return drawn;
}

@end

@implementation NXGraphicsContext (Private)

- (void)setBitmap:(pix_bitmap_t *)bitmap {
  _bitmap = bitmap;
  pix_bitmap_set_op(bitmap, PIX_BLEND);
}

@end
