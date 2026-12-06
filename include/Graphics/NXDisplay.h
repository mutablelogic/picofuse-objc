/**
 * @file NXDisplay.h
 * @brief Defines the NXDisplay class, what every display shares, and NXApplication's
 * methods for attaching one.
 */
#pragma once
#include <Foundation/NXGeometry.h>
#include <Application/Application.h>
#include <picofuse/pix.h>

/**
 * @brief What a display tells its delegate.
 * @ingroup Graphics
 *
 * \headerfile NXDisplay.h Graphics/Graphics.h
 */
@protocol NXDisplayDelegate
/**
 * @brief Called on any worker to draw the part of a display which has changed. What's
 * outside it may not be shown, so it's best to draw all of it, which is the whole
 * display the first time.
 * @param display The display.
 * @param rect The part which has changed.
 * @param context What it's drawn with, until this returns.
 */
- (void)display:(NXDisplay *)display
       drawRect:(NXRect)rect
      inContext:(NXGraphicsContext *)context;
@end

/**
 * @brief A display, which the application redraws when it has changed, while it's
 * attached with -[NXApplication attachDisplay:]. Each kind of display is a subclass of
 * its own, such as SDLWindow, so this isn't made itself.
 * @ingroup Graphics
 *
 * It's drawn by its delegate once it has changed, at most as often as its interval and
 * the device allow: an e-ink panel, for one, takes seconds to refresh. It's drawn on
 * whichever worker is free, one draw at a time, or on worker 0 for a display which has
 * to be, such as SDLWindow, so a delegate with more than one worker locks what it shares
 * with its events. It keeps what was drawn, so only what changes needs drawing again.
 * Its delegate is first asked to draw all of it.
 *
 * \code
 * SDLWindow *display = [SDLWindow windowWithTitle:@"demo" size:NXMakeSize(320, 240)];
 * [display setDelegate:self];
 * [[NXApplication sharedApplication] attachDisplay:display];
 * \endcode
 *
 * The run loop redraws it after each event it dispatches, or every few ms without one,
 * so animating it with an NXTimer redraws it on each tick.
 *
 * A subclass makes its pix display, and gives it to -initWithDisplay:, and overrides
 * -deinitDisplay: if it isn't freed with pix_display_deinit().
 *
 * \headerfile NXDisplay.h Graphics/Graphics.h
 */
@interface NXDisplay : NXObject <NXEventSource> {
@private
  pix_display_t *_display;       ///< The pix display
  id<NXDisplayDelegate> _delegate; ///< Not retained
  NXGraphicsContext *_context;   ///< Given to the delegate while it draws
  BOOL _attached;                ///< YES while it's attached to the application
  uintptr_t _drawing;            ///< The thread drawing it, or 0
}

/**
 * @brief Initializes it with its pix display, which it owns from then on. For a
 * subclass.
 * @return It, or nil if the display is NULL, which it releases.
 */
- (id)initWithDisplay:(pix_display_t *)display;

/**
 * @brief Frees its pix display, when it's deallocated, with pix_display_deinit(). A
 * subclass overrides it to free it some other way, such as with its device.
 */
- (void)deinitDisplay:(pix_display_t *)display;

/**
 * @brief Returns its pix display.
 */
- (pix_display_t *)display;

/**
 * @brief Returns its size, in pixels.
 */
- (NXSize)size;

/**
 * @brief Returns YES for e-paper, which keeps its picture, and is slow to change it:
 * its partial refreshes may only draw black and white, so draw in those.
 */
- (BOOL)isEPaper;

/**
 * @brief Returns the delegate, which isn't retained.
 */
- (id<NXDisplayDelegate>)delegate;

/**
 * @brief Sets the delegate, which isn't retained, and draws all of it again.
 */
- (void)setDelegate:(id<NXDisplayDelegate>)delegate;

/**
 * @brief Sets the shortest time between redraws, from 1 ms: 0, the default, for as
 * often as it changes and the device allows.
 */
- (void)setInterval:(NXDuration)interval;

/**
 * @brief Marks all of it as changed, so it's drawn again.
 */
- (void)setNeedsDisplay;

/**
 * @brief Marks part of it as changed, so that's drawn again. Parts marked before it's
 * drawn are drawn together, as the rectangle which covers them.
 */
- (void)setNeedsDisplayInRect:(NXRect)rect;

/**
 * @brief Returns YES while it's attached to the application.
 */
- (BOOL)isAttached;

@end

/**
 * @brief Attaching displays to the application.
 * @ingroup Graphics
 *
 * \headerfile NXDisplay.h Graphics/Graphics.h
 */
@interface NXApplication (Graphics)

/**
 * @brief Attaches a display, which is retained until it's detached, and drawn while
 * it's attached and the application runs. As -attachEventSource:.
 * @return YES, or NO if it's attached already.
 */
- (BOOL)attachDisplay:(NXDisplay *)display;

/**
 * @brief Detaches a display, which isn't drawn after that: if it's being drawn on
 * another worker, this waits for its delegate to return, and its delegate can detach
 * it, and release it, while it draws.
 */
- (void)detachDisplay:(NXDisplay *)display;

@end
