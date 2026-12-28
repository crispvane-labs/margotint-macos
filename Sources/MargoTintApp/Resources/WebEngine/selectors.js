/**
 * MargoTint — Resilient YouTube Player & Caption Selectors
 * Isolated-world classic script for Chrome MV3 content_scripts.
 */
(function (root) {
  'use strict';

  const ns = (root.__MARGOTINT__ = root.__MARGOTINT__ || {});

  ns.selectors = Object.freeze({
    STYLE_ELEMENT_ID: 'margotint-caption-styles',
    PLAYER_CONTAINER: '.html5-video-player',
    CAPTION_WINDOW_CONTAINER: '.ytp-caption-window-container',
    CAPTION_WINDOW: '.caption-window',
    CAPTION_SEGMENT: '.ytp-caption-segment',
    CAPTION_TEXT_LINE: '.caption-visual-line'
  });
})(globalThis);
