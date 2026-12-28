/**
 * MargoTint — Dynamic Caption Font-Size Bounds Engine (Slice 4)
 * Pure math helpers computing the maximum caption font size that fits inside
 * the live YouTube video window frame and enforcing the readability floor.
 */
(function (root) {
  'use strict';

  const ns = (root.__MARGOTINT__ = root.__MARGOTINT__ || {});

  const BOUNDS = Object.freeze({
    MIN_READABLE_FONT_SIZE_PX: 14,
    ABSOLUTE_MAX_FONT_SIZE_PX: 120,
    FALLBACK_MAX_FONT_SIZE_PX: 48,
    DEFAULT_BASE_FONT_SIZE_PX: 24,
    FONT_SIZE_STEP_PX: 4
  });

  /**
   * Compute the maximum caption font size (px) that stays inside the given
   * YouTube video player dimensions without clipping multi-line captions.
   */
  function computeMaxFontSizePx(playerWidth, playerHeight) {
    if (
      typeof playerWidth !== 'number' ||
      typeof playerHeight !== 'number' ||
      !Number.isFinite(playerWidth) ||
      !Number.isFinite(playerHeight) ||
      playerWidth <= 0 ||
      playerHeight <= 0
    ) {
      return BOUNDS.FALLBACK_MAX_FONT_SIZE_PX;
    }

    const heightCap = Math.floor(playerHeight * 0.135);
    const widthCap = Math.floor(playerWidth / 15);
    const rawCap = Math.min(heightCap, widthCap);

    return Math.max(
      BOUNDS.MIN_READABLE_FONT_SIZE_PX,
      Math.min(BOUNDS.ABSOLUTE_MAX_FONT_SIZE_PX, rawCap)
    );
  }

  /**
   * Clamp a requested font size into [MIN_READABLE_FONT_SIZE_PX, maxFontSizePx].
   * Passing null/undefined preserves YouTube's default caption font size.
   */
  function clampFontSizePx(requestedPx, maxFontSizePx) {
    const safeMax =
      typeof maxFontSizePx === 'number' && Number.isFinite(maxFontSizePx)
        ? Math.max(
            BOUNDS.MIN_READABLE_FONT_SIZE_PX,
            Math.min(BOUNDS.ABSOLUTE_MAX_FONT_SIZE_PX, Math.round(maxFontSizePx))
          )
        : BOUNDS.FALLBACK_MAX_FONT_SIZE_PX;

    if (requestedPx === null || requestedPx === undefined) {
      return {
        effectivePx: null,
        minPx: BOUNDS.MIN_READABLE_FONT_SIZE_PX,
        maxPx: safeMax,
        atMin: false,
        atMax: false
      };
    }

    const numeric =
      typeof requestedPx === 'number' && Number.isFinite(requestedPx)
        ? Math.round(requestedPx)
        : BOUNDS.DEFAULT_BASE_FONT_SIZE_PX;

    const effectivePx = Math.max(
      BOUNDS.MIN_READABLE_FONT_SIZE_PX,
      Math.min(safeMax, numeric)
    );

    return {
      effectivePx,
      minPx: BOUNDS.MIN_READABLE_FONT_SIZE_PX,
      maxPx: safeMax,
      atMin: effectivePx <= BOUNDS.MIN_READABLE_FONT_SIZE_PX,
      atMax: effectivePx >= safeMax
    };
  }

  /**
   * Step font size up (+1) or down (-1) from currentPx, clamped to live bounds.
   */
  function stepFontSizePx(currentPx, direction, maxFontSizePx, fallbackBasePx) {
    const safeMax =
      typeof maxFontSizePx === 'number' && Number.isFinite(maxFontSizePx)
        ? Math.max(
            BOUNDS.MIN_READABLE_FONT_SIZE_PX,
            Math.min(BOUNDS.ABSOLUTE_MAX_FONT_SIZE_PX, Math.round(maxFontSizePx))
          )
        : BOUNDS.FALLBACK_MAX_FONT_SIZE_PX;

    const base =
      typeof currentPx === 'number' && Number.isFinite(currentPx)
        ? currentPx
        : typeof fallbackBasePx === 'number' && Number.isFinite(fallbackBasePx)
          ? fallbackBasePx
          : BOUNDS.DEFAULT_BASE_FONT_SIZE_PX;

    // Clamp base first so stepping down from a stored fullscreen size shrinks immediately
    const clampedBase = Math.max(
      BOUNDS.MIN_READABLE_FONT_SIZE_PX,
      Math.min(safeMax, Math.round(base))
    );
    const delta =
      direction >= 0 ? BOUNDS.FONT_SIZE_STEP_PX : -BOUNDS.FONT_SIZE_STEP_PX;

    return clampFontSizePx(clampedBase + delta, safeMax);
  }

  ns.captionBounds = Object.freeze({
    BOUNDS,
    computeMaxFontSizePx,
    clampFontSizePx,
    stepFontSizePx
  });
})(globalThis);
