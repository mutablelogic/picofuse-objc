// -[NXGraphicsContext drawJPEGFromStream:inRect:background:], on a bitmap of 64x48, of
// a JPEG of 32x32 in four colored quadrants: centered in a larger rectangle, with the
// rest of it filled and what's outside it left; at half, in a smaller one; with no
// background, which leaves the rest; and refused, leaving it as it was, outside a
// draw, without a stream, and for a stream which isn't a JPEG. One peeked at first is
// drawn.
#include "../../src/Graphics/NXGraphicsContext+Private.h"
#include "images.h"
#include <Graphics/Graphics.h>
#include <test/test.h>

#define WIDTH 64
#define HEIGHT 48

static uint8_t rgb[HEIGHT][WIDTH * 3];
static pix_bitmap_t bitmap = {.data = rgb,
                              .size = {.w = WIDTH, .h = HEIGHT},
                              .stride = sizeof(rgb[0]),
                              .fmt = PIX_FMT_RGB888,
                              .op = PIX_BLEND};

// Whether a pixel's near a color, as JPEG's lossy
static BOOL near(int x, int y, pix_color_t want) {
  pix_color_t got = pix_bitmap_get_pixel(&bitmap, (pix_point_t){(int16_t)x, (int16_t)y});
  for (int shift = 8; shift <= 24; shift += 8) {
    int a = (int)((got >> shift) & 0xFF), b = (int)((want >> shift) & 0xFF);
    if (a - b > 24 || b - a > 24) {
      sys_printf("[graphics_002] (%d,%d) is %08x, not near %08x\n", x, y, (unsigned)got,
                 (unsigned)want);
      return NO;
    }
  }
  return YES;
}

// The four quadrants' middles, of an image at an origin and a size
static void check_quadrants(int x, int y, int size) {
  int q = size / 4;
  test_assert(near(x + q, y + q, PIX_COLOR_RED));
  test_assert(near(x + 3 * q, y + q, PIX_COLOR_GREEN));
  test_assert(near(x + q, y + 3 * q, PIX_COLOR_BLUE));
  test_assert(near(x + 3 * q, y + 3 * q, PIX_COLOR_WHITE));
}

static NXStream *image(void) {
  return [NXStream streamWithBytes:quad_jpg length:quad_jpg_len];
}

test_main(0) {
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  NXGraphicsContext *context = [[NXGraphicsContext new] autorelease];
  NXColor *black = [NXColor blackColor];
  NXRect all = NXMakeRect(0, 0, WIDTH, HEIGHT);

  // Not outside a draw
  test_assert(![context drawJPEGFromStream:image() inRect:all background:black]);

  // Centered in a larger rectangle, at (16,12), with the rest of it black, and the
  // white outside it left
  [context setBitmap:&bitmap];
  [context fillWithColor:[NXColor whiteColor]];
  test_assert([context drawJPEGFromStream:image()
                                   inRect:NXMakeRect(8, 8, 48, 40)
                               background:black]);
  test_assert([context blending]); // its mode's kept
  check_quadrants(16, 12, 32);
  test_assert(near(9, 9, PIX_COLOR_BLACK) && near(12, 30, PIX_COLOR_BLACK));
  test_assert(near(52, 30, PIX_COLOR_BLACK) && near(30, 46, PIX_COLOR_BLACK));
  test_assert(near(4, 4, PIX_COLOR_WHITE) && near(60, 30, PIX_COLOR_WHITE));

  // At half, in a smaller one, and with no background, leaving the rest
  [context fillWithColor:[NXColor whiteColor]];
  test_assert([context drawJPEGFromStream:image()
                                   inRect:NXMakeRect(0, 0, 20, 16)
                               background:nil]);
  check_quadrants(2, 0, 16);
  test_assert(near(0, 8, PIX_COLOR_WHITE) && near(19, 8, PIX_COLOR_WHITE));

  // Peeked at first, which a stream which can go back keeps in its stream
  NXStream *peeked = image();
  test_assert([peeked peek] == 0xFF);
  test_assert([context drawJPEGFromStream:peeked inRect:all background:black]);

  // Refused, leaving it as it was: no stream, and not a JPEG
  [context fillWithColor:[NXColor whiteColor]];
  test_assert(![context drawJPEGFromStream:nil inRect:all background:black]);
  test_assert(![context drawJPEGFromStream:[NXStream streamWithString:@"not a JPEG"]
                                    inRect:all
                                background:black]);
  test_assert(near(32, 24, PIX_COLOR_WHITE));

  [context setBitmap:NULL];
  [pool release];
}
