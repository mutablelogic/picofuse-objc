/**
 * @file NXGraphicsContext.h
 * @brief Defines the NXGraphicsContext class, for drawing on a display.
 */
#pragma once
#include <Foundation/NXGeometry.h>

/**
 * @brief What a display is drawn with, while it's being drawn: a display gives it to
 * its delegate's -display:drawRect:inContext:, and it can't be drawn with after that
 * returns.
 * @ingroup Graphics
 *
 * Drawing is clipped to the display. A color with an opacity under 1 is blended onto
 * what's there, unless blending is turned off, when it replaces it. A display which
 * has fewer colors, such as an e-ink one, shows the nearest it has.
 *
 * \code
 * - (void)display:(NXDisplay *)display drawRect:(NXRect)rect inContext:(NXGraphicsContext *)context {
 *   [context fillWithColor:[NXColor whiteColor]];
 *   [context fillRect:NXMakeRect(10, 10, 40, 20) withColor:[NXColor redColor]];
 *   [context drawLineFrom:NXMakePoint(0, 0) to:NXMakePoint(50, 50) withColor:[NXColor blackColor]];
 * }
 * \endcode
 *
 * \headerfile NXGraphicsContext.h Graphics/Graphics.h
 */
@interface NXGraphicsContext : NXObject {
@private
  void *_bitmap; ///< The pix bitmap while it's drawing, or NULL
}

/**
 * @brief Returns the size of what's drawn on, which is the display's.
 */
- (NXSize)size;

/**
 * @brief Returns YES if a color with an opacity under 1 is blended, the default, or NO
 * if it replaces what's there.
 */
- (BOOL)blending;

/**
 * @brief Sets whether a color with an opacity under 1 is blended, or replaces what's
 * there. It's YES again each time a display is drawn.
 */
- (void)setBlending:(BOOL)blending;

/**
 * @brief Fills everything with a color.
 */
- (void)fillWithColor:(NXColor *)color;

/**
 * @brief Fills a rectangle with a color.
 */
- (void)fillRect:(NXRect)rect withColor:(NXColor *)color;

/**
 * @brief Draws a line one pixel wide, including both ends.
 */
- (void)drawLineFrom:(NXPoint)from to:(NXPoint)to withColor:(NXColor *)color;

/**
 * @brief Sets a pixel to a color.
 */
- (void)setColor:(NXColor *)color atPoint:(NXPoint)point;

/**
 * @brief Returns the color of a pixel, or nil if it's outside, or it isn't drawing.
 */
- (NXColor *)colorAtPoint:(NXPoint)point;

/**
 * @brief Draws a JPEG image read from a stream, as large as fits in a rectangle, and
 * centered in it.
 * @param stream The stream, read from where it is, such as a file opened with
 * -[NXFileManager openFileAtPath:mode:], and left open.
 * @param rect Where it's drawn.
 * @param background The color the rest of the rectangle is filled with, or nil to
 * leave it.
 * @return YES if it's drawn, or NO if the stream isn't a JPEG which can be read, such
 * as a progressive one, or it's a stream which can't go back, such as a pipe, which
 * has been peeked at, which leaves the rectangle as it was, or it's corrupt, in which
 * case what was drawn of it stays.
 *
 * It's drawn at its size, or 1/2, 1/4 or 1/8 of it, the largest of those which fits,
 * or 1/8 if none does, when what's outside the rectangle is drawn too. It's decoded a
 * few rows at a time, straight onto the display, so none of it is kept: draw it again
 * by reading it again. A large photo takes seconds, as all of it is read whatever its
 * scale, so it's best resized for the display first. One is decoded at a time: NO is
 * returned if another is being drawn at once.
 */
- (BOOL)drawJPEGFromStream:(NXStream *)stream
                    inRect:(NXRect)rect
                background:(NXColor *)background;

@end
