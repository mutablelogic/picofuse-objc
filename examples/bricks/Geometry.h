// Rectangles: whether two overlap, and where. A redraw only fills where what's drawn
// overlaps the part of the display being drawn, as the display isn't clipped to it.
#pragma once
#include <Devices/Devices.h>

// YES if two rectangles overlap
static inline BOOL RectsIntersect(NXRect a, NXRect b) {
  return a.origin.x < b.origin.x + b.size.width && b.origin.x < a.origin.x + a.size.width &&
         a.origin.y < b.origin.y + b.size.height && b.origin.y < a.origin.y + a.size.height;
}

// Where two rectangles overlap, which is empty if they don't
static inline NXRect RectIntersection(NXRect a, NXRect b) {
  if (!RectsIntersect(a, b)) {
    return NXMakeRect(0, 0, 0, 0);
  }
  int16_t left = a.origin.x > b.origin.x ? a.origin.x : b.origin.x;
  int16_t top = a.origin.y > b.origin.y ? a.origin.y : b.origin.y;
  int16_t right = a.origin.x + a.size.width < b.origin.x + b.size.width
                      ? a.origin.x + a.size.width
                      : b.origin.x + b.size.width;
  int16_t bottom = a.origin.y + a.size.height < b.origin.y + b.size.height
                       ? a.origin.y + a.size.height
                       : b.origin.y + b.size.height;
  return NXMakeRect(left, top, (uint16_t)(right - left), (uint16_t)(bottom - top));
}

// Fills where a rectangle overlaps the part of the display being drawn
static inline void FillRectIn(NXGraphicsContext *context, NXRect rect, NXRect drawing,
                              NXColor *color) {
  if (RectsIntersect(rect, drawing)) {
    [context fillRect:RectIntersection(rect, drawing) withColor:color];
  }
}
