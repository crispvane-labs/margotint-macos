/**
 * MargoTint — Interactive Resizable Caption Box & Auto-Fill Text Engine (Slice 7)
 *
 * Converts the rounded caption background into an edge-resizable box clamped
 * strictly to the current YouTube video window frame, with double-headed arrow
 * resize cursors on every border and dynamic binary-search font scaling so
 * caption text auto-fills 100% of the box.
 */
(function (root) {
  'use strict';

  const ns = (root.__MARGOTINT__ = root.__MARGOTINT__ || {});
  const OVERLAY_ID = 'margotint-resize-overlay';

  const DEFAULT_BOX = Object.freeze({
    leftPct: 0.15,
    topPct: 0.72,
    widthPct: 0.7,
    heightPct: 0.22
  });

  const BOX_LIMITS = Object.freeze({
    MIN_WIDTH_PX: 120,
    MIN_HEIGHT_PX: 44,
    MIN_BOX_FONT_PX: 14,
    MAX_BOX_FONT_PX: 200,
    BOX_PADDING_X_PX: 28,
    BOX_PADDING_Y_PX: 16
  });

  const EDGE_CURSORS = Object.freeze({
    n: 'ns-resize',
    s: 'ns-resize',
    e: 'ew-resize',
    w: 'ew-resize',
    nw: 'grab',
    se: 'grab',
    ne: 'grab',
    sw: 'grab'
  });

  const CORNER_EDGES = new Set(['nw', 'ne', 'sw', 'se']);

  let overlayHost = null;
  let overlayFrame = null;
  let pagedTextEl = null;
  let boundPlayer = null;
  let boundPointerMove = null;
  let boundPointerLeave = null;
  let activeDrag = null;
  let latestBox = { ...DEFAULT_BOX };
  let latestMaxFontMode = false;
  let latestUserFontPx = null;
  let lastRawCaptionText = '';
  let pageWords = [];
  let onBoxChangeCallback = null;
  let onBoxCommitCallback = null;

  function clamp(val, min, max) {
    return Math.min(max, Math.max(min, val));
  }

  function sanitizeBox(raw) {
    const input = raw && typeof raw === 'object' ? raw : {};
    const widthPct = Number(
      clamp(
        typeof input.widthPct === 'number' && Number.isFinite(input.widthPct)
          ? input.widthPct
          : DEFAULT_BOX.widthPct,
        0.01,
        1
      ).toFixed(4)
    );
    const heightPct = Number(
      clamp(
        typeof input.heightPct === 'number' && Number.isFinite(input.heightPct)
          ? input.heightPct
          : DEFAULT_BOX.heightPct,
        0.01,
        1
      ).toFixed(4)
    );
    const leftPct = Number(
      clamp(
        typeof input.leftPct === 'number' && Number.isFinite(input.leftPct)
          ? input.leftPct
          : DEFAULT_BOX.leftPct,
        0,
        Math.max(0, 1 - widthPct)
      ).toFixed(4)
    );
    const topPct = Number(
      clamp(
        typeof input.topPct === 'number' && Number.isFinite(input.topPct)
          ? input.topPct
          : DEFAULT_BOX.topPct,
        0,
        Math.max(0, 1 - heightPct)
      ).toFixed(4)
    );

    return { leftPct, topPct, widthPct, heightPct };
  }

  /**
   * Pure geometry calculation when repositioning the box by dragging any corner.
   * Preserves widthPct and heightPct while clamping strictly inside the video frame.
   */
  function computeMovedBox(startBox, deltaX, deltaY, playerWidth, playerHeight) {
    const safe = sanitizeBox(startBox);
    if (
      typeof playerWidth !== 'number' ||
      typeof playerHeight !== 'number' ||
      !Number.isFinite(playerWidth) ||
      !Number.isFinite(playerHeight) ||
      playerWidth <= 0 ||
      playerHeight <= 0
    ) {
      return safe;
    }

    const boxW = safe.widthPct * playerWidth;
    const boxH = safe.heightPct * playerHeight;
    const nextLeft = clamp(safe.leftPct * playerWidth + deltaX, 0, Math.max(0, playerWidth - boxW));
    const nextTop = clamp(safe.topPct * playerHeight + deltaY, 0, Math.max(0, playerHeight - boxH));

    return {
      leftPct: Number((nextLeft / playerWidth).toFixed(4)),
      topPct: Number((nextTop / playerHeight).toFixed(4)),
      widthPct: safe.widthPct,
      heightPct: safe.heightPct
    };
  }

  /**
   * Pure geometry calculation when dragging any border (resize) or corner (reposition).
   * Strictly clamps box within [0, playerWidth] x [0, playerHeight].
   */
  function computeResizedBox(startBox, edge, deltaX, deltaY, playerWidth, playerHeight) {
    if (CORNER_EDGES.has(edge)) {
      return computeMovedBox(startBox, deltaX, deltaY, playerWidth, playerHeight);
    }

    const safe = sanitizeBox(startBox);
    if (
      typeof playerWidth !== 'number' ||
      typeof playerHeight !== 'number' ||
      !Number.isFinite(playerWidth) ||
      !Number.isFinite(playerHeight) ||
      playerWidth <= 0 ||
      playerHeight <= 0
    ) {
      return safe;
    }

    const minW = Math.min(BOX_LIMITS.MIN_WIDTH_PX, playerWidth);
    const minH = Math.min(BOX_LIMITS.MIN_HEIGHT_PX, playerHeight);

    let left = safe.leftPct * playerWidth;
    let top = safe.topPct * playerHeight;
    let right = left + safe.widthPct * playerWidth;
    let bottom = top + safe.heightPct * playerHeight;

    if (edge === 'w') {
      left = clamp(left + deltaX, 0, right - minW);
    }
    if (edge === 'e') {
      right = clamp(right + deltaX, left + minW, playerWidth);
    }
    if (edge === 'n') {
      top = clamp(top + deltaY, 0, bottom - minH);
    }
    if (edge === 's') {
      bottom = clamp(bottom + deltaY, top + minH, playerHeight);
    }

    return {
      leftPct: Number((left / playerWidth).toFixed(4)),
      topPct: Number((top / playerHeight).toFixed(4)),
      widthPct: Number(((right - left) / playerWidth).toFixed(4)),
      heightPct: Number(((bottom - top) / playerHeight).toFixed(4))
    };
  }

  /**
   * Compute a steady maximum font size (px) strictly from the caption box's
   * physical pixel dimensions (never jumping based on word count per cue).
   */
  function computeBoxMaxFontSizePx(boxWidthPx, boxHeightPx) {
    if (
      typeof boxWidthPx !== 'number' ||
      typeof boxHeightPx !== 'number' ||
      !Number.isFinite(boxWidthPx) ||
      !Number.isFinite(boxHeightPx) ||
      boxWidthPx <= 0 ||
      boxHeightPx <= 0
    ) {
      return 36;
    }

    const innerW = Math.max(24, boxWidthPx - BOX_LIMITS.BOX_PADDING_X_PX);
    const innerH = Math.max(18, boxHeightPx - BOX_LIMITS.BOX_PADDING_Y_PX);

    // Fits 2 standard caption lines cleanly (or 1 bold line on compact boxes < 70px tall)
    const maxByHeight =
      boxHeightPx < 70 ? Math.floor(innerH * 0.72) : Math.floor(innerH / 2.2);
    const maxByWidth = Math.floor(innerW / 12);

    return clamp(
      Math.min(maxByHeight, maxByWidth),
      BOX_LIMITS.MIN_BOX_FONT_PX,
      BOX_LIMITS.MAX_BOX_FONT_PX
    );
  }

  /**
   * Maximum font size (px) that allows at least one full line to fit inside the box height.
   */
  function computeMaxSingleLineFontPx(boxHeightPx) {
    if (typeof boxHeightPx !== 'number' || !Number.isFinite(boxHeightPx) || boxHeightPx <= 0) {
      return 48;
    }
    const innerH = Math.max(18, boxHeightPx - BOX_LIMITS.BOX_PADDING_Y_PX);
    return clamp(
      Math.floor(innerH / 1.25),
      BOX_LIMITS.MIN_BOX_FONT_PX,
      BOX_LIMITS.MAX_BOX_FONT_PX
    );
  }

  /**
   * Extract newly spoken words from YouTube's rolling caption stream using
   * largest suffix-prefix word overlap.
   */
  function extractNewWords(prevText, nextText) {
    const normalize = (str) =>
      typeof str === 'string'
        ? str.replace(/\s+/g, ' ').trim()
        : '';

    const prevNorm = normalize(prevText);
    const nextNorm = normalize(nextText);

    if (!nextNorm) return [];
    if (prevNorm === nextNorm) return [];

    const prevWords = prevNorm ? prevNorm.split(' ') : [];
    const nextWords = nextNorm.split(' ');
    if (prevWords.length === 0) return nextWords;

    const maxOverlap = Math.min(prevWords.length, nextWords.length);
    let overlap = 0;
    for (let k = maxOverlap; k >= 1; k -= 1) {
      let match = true;
      for (let i = 0; i < k; i += 1) {
        if (
          prevWords[prevWords.length - k + i].toLowerCase() !==
          nextWords[i].toLowerCase()
        ) {
          match = false;
          break;
        }
      }
      if (match) {
        overlap = k;
        break;
      }
    }

    return nextWords.slice(overlap);
  }

  /**
   * Append new words one by one at fixed font size.
   * Whenever adding a word causes text to exceed available box space (fitsFn returns false),
   * clear all previous words and start fresh at the top-left corner with the new word.
   */
  function appendWordsWithPageTurn(currentWords, newWords, fitsFn) {
    let words = Array.isArray(currentWords) ? [...currentWords] : [];
    if (!Array.isArray(newWords) || newWords.length === 0) {
      return words;
    }

    for (const word of newWords) {
      const candidate = [...words, word];
      if (fitsFn(candidate.join(' '))) {
        words = candidate;
      } else {
        // Box full: delete all existing text and start fresh at top-left with new word
        words = [word];
        fitsFn(words.join(' '));
      }
    }

    return words;
  }

  function applyBoxCssVars(doc, box) {
    if (!doc || !doc.documentElement) return;
    const safe = sanitizeBox(box);
    const rootEl = doc.documentElement;
    rootEl.style.setProperty('--mt-box-left', `${(safe.leftPct * 100).toFixed(2)}%`);
    rootEl.style.setProperty('--mt-box-top', `${(safe.topPct * 100).toFixed(2)}%`);
    rootEl.style.setProperty('--mt-box-width', `${(safe.widthPct * 100).toFixed(2)}%`);
    rootEl.style.setProperty('--mt-box-height', `${(safe.heightPct * 100).toFixed(2)}%`);
  }

  function clearBoxCssVars(doc) {
    if (!doc || !doc.documentElement) return;
    const rootEl = doc.documentElement;
    rootEl.style.removeProperty('--mt-box-left');
    rootEl.style.removeProperty('--mt-box-top');
    rootEl.style.removeProperty('--mt-box-width');
    rootEl.style.removeProperty('--mt-box-height');
    rootEl.style.removeProperty('--mt-box-fixed-font-size');
  }

  /**
   * Compute and apply the fixed box font size (strictly locked to user input or
   * box-geometry Max mode — never changing based on word count).
   */
  function applyFixedBoxFontSize(doc, player, box, maxFontMode, userFontPx) {
    if (!doc || !doc.documentElement) return null;
    const rootEl = doc.documentElement;
    const rect =
      player && typeof player.getBoundingClientRect === 'function'
        ? player.getBoundingClientRect()
        : null;

    const safe = sanitizeBox(box);
    const boxW = rect && rect.width > 0 ? rect.width * safe.widthPct : 600;
    const boxH = rect && rect.height > 0 ? rect.height * safe.heightPct : 110;
    const maxSingleLinePx = computeMaxSingleLineFontPx(boxH);

    let fixedPx;
    if (maxFontMode) {
      fixedPx = computeBoxMaxFontSizePx(boxW, boxH);
    } else if (typeof userFontPx === 'number' && Number.isFinite(userFontPx)) {
      fixedPx = clamp(Math.round(userFontPx), BOX_LIMITS.MIN_BOX_FONT_PX, maxSingleLinePx);
    } else {
      fixedPx = clamp(24, BOX_LIMITS.MIN_BOX_FONT_PX, maxSingleLinePx);
    }

    rootEl.style.setProperty('--mt-box-fixed-font-size', `${fixedPx}px`);
    return fixedPx;
  }

  function getCaptionWindows(player) {
    const selectors = ns.selectors || { CAPTION_WINDOW: '.caption-window' };
    return player && typeof player.querySelectorAll === 'function'
      ? Array.from(player.querySelectorAll(selectors.CAPTION_WINDOW))
      : [];
  }

  function readCaptionWindowText(captionWin) {
    if (!captionWin) return '';
    const selectors = ns.selectors || { CAPTION_SEGMENT: '.ytp-caption-segment' };
    if (typeof captionWin.querySelectorAll === 'function') {
      const segs = captionWin.querySelectorAll(selectors.CAPTION_SEGMENT);
      if (segs && segs.length > 0) {
        return Array.from(segs)
          .map((s) => (s.textContent || '').trim())
          .filter(Boolean)
          .join(' ');
      }
    }
    return (captionWin.textContent || '').trim();
  }

  function syncPagedCaptionText(captionWins) {
    if (!pagedTextEl || !overlayFrame) return;
    const rawText = captionWins.map(readCaptionWindowText).filter(Boolean).join(' ');

    if (!rawText) {
      lastRawCaptionText = '';
      pageWords = [];
      pagedTextEl.textContent = '';
      return;
    }

    if (captionWins.length > 1 && rawText !== lastRawCaptionText) {
      lastRawCaptionText = '';
      pageWords = [];
    }
    const newWords = extractNewWords(lastRawCaptionText, rawText);
    lastRawCaptionText = rawText;

    const availH = Math.max(
      18,
      (overlayFrame.clientHeight || 0) - BOX_LIMITS.BOX_PADDING_Y_PX
    );

    const fitsFn = (candidateText) => {
      pagedTextEl.textContent = candidateText;
      if (!overlayFrame.clientHeight) return true;
      return pagedTextEl.scrollHeight <= availH + 1;
    };

    if (newWords.length > 0) {
      pageWords = appendWordsWithPageTurn(pageWords, newWords, fitsFn);
    } else if (pageWords.length > 0) {
      // Re-check current page if user resized box or changed font size
      if (!fitsFn(pageWords.join(' '))) {
        pageWords = appendWordsWithPageTurn([], pageWords, fitsFn);
      }
    }
  }

  function buildOverlayCss() {
    return [
      ':host {',
      '  position: absolute;',
      '  inset: 0;',
      '  pointer-events: none;',
      '  z-index: 95;',
      '}',
      '.frame {',
      '  position: absolute;',
      '  box-sizing: border-box;',
      '  border-radius: 12px;',
      '  border: 2px dotted transparent;',
      '  pointer-events: none;',
      '  transition: border-color 0.12s ease;',
      '}',
      '.frame::before {',
      '  content: "";',
      '  position: absolute;',
      '  inset: -2px;',
      '  border-radius: 12px;',
      '  border: 2px solid transparent;',
      '  pointer-events: none;',
      '  z-index: -1;',
      '}',
      '.frame.is-box-hovered {',
      '  border: 2px dotted #FFFFFF;',
      '}',
      '.frame.is-box-hovered::before {',
      '  border-color: #000000;',
      '}',
      '.frame.is-hovered, .frame.is-dragging {',
      '  border: 2px dotted #FFFFFF;',
      '}',
      '.frame.is-hovered::before, .frame.is-dragging::before {',
      '  border-color: #000000;',
      '}',
      '.frame.is-fullscreen {',
      '  border-color: transparent !important;',
      '  box-shadow: none !important;',
      '}',
      '.frame.is-fullscreen::before {',
      '  border-color: transparent !important;',
      '}',
      '.frame.is-fullscreen .edge {',
      '  pointer-events: none !important;',
      '}',
      '.paged-text {',
      '  position: absolute;',
      '  inset: 8px 14px;',
      '  overflow: hidden;',
      '  pointer-events: none;',
      '  text-align: start;',
      '  word-break: break-word;',
      '  overflow-wrap: break-word;',
      '  line-height: 1.25;',
      '  font-family: var(--mt-font-family, "YouTube Noto", Roboto, Arial, sans-serif);',
      '  font-variant: var(--mt-font-variant, normal);',
      '  letter-spacing: var(--mt-letter-spacing, normal);',
      '  word-spacing: var(--mt-word-spacing, normal);',
      '  font-size: var(--mt-box-fixed-font-size, 24px);',
      '  color: var(--mt-font-color, rgba(255, 255, 255, 1));',
      '  -webkit-text-stroke-width: var(--mt-outline-stroke-width, 1.5px);',
      '  -webkit-text-stroke-color: var(--mt-outline-color, #000000);',
      '  paint-order: stroke fill;',
      '  text-shadow: var(--mt-edge-shadow, none);',
      '  filter: var(--mt-edge-filter, none);',
      '}',
      '.edge {',
      '  position: absolute;',
      '  pointer-events: auto;',
      '  background: transparent;',
      '  touch-action: none;',
      '}',
      '.edge-n { top: -7px; left: 18px; right: 18px; height: 14px; cursor: ns-resize !important; }',
      '.edge-s { bottom: -7px; left: 18px; right: 18px; height: 14px; cursor: ns-resize !important; }',
      '.edge-w { left: -7px; top: 18px; bottom: 18px; width: 14px; cursor: ew-resize !important; }',
      '.edge-e { right: -7px; top: 18px; bottom: 18px; width: 14px; cursor: ew-resize !important; }',
      '.edge-nw { top: -10px; left: -10px; width: 22px; height: 22px; cursor: grab !important; }',
      '.edge-ne { top: -10px; right: -10px; width: 22px; height: 22px; cursor: grab !important; }',
      '.edge-sw { bottom: -10px; left: -10px; width: 22px; height: 22px; cursor: grab !important; }',
      '.edge-se { bottom: -10px; right: -10px; width: 22px; height: 22px; cursor: grab !important; }',
      '.frame.is-dragging .edge-nw, .frame.is-dragging .edge-ne, .frame.is-dragging .edge-sw, .frame.is-dragging .edge-se { cursor: grabbing !important; }'
    ].join('\n');
  }

  function isPlayerFullscreen(doc, player) {
    if (doc && doc.fullscreenElement) return true;
    if (player && player.classList && player.classList.contains('ytp-fullscreen')) {
      return true;
    }
    return false;
  }

  function isPointInsideBox(clientX, clientY, player, box, marginPx = 10) {
    if (!player || typeof player.getBoundingClientRect !== 'function') return false;
    const rect = player.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) return false;
    const safe = sanitizeBox(box);
    const left = rect.left + safe.leftPct * rect.width - marginPx;
    const top = rect.top + safe.topPct * rect.height - marginPx;
    const right = rect.left + (safe.leftPct + safe.widthPct) * rect.width + marginPx;
    const bottom = rect.top + (safe.topPct + safe.heightPct) * rect.height + marginPx;
    return clientX >= left && clientX <= right && clientY >= top && clientY <= bottom;
  }

  function detachHoverListeners() {
    if (boundPlayer && typeof boundPlayer.removeEventListener === 'function') {
      if (boundPointerMove) {
        boundPlayer.removeEventListener('pointermove', boundPointerMove, true);
      }
      if (boundPointerLeave) {
        boundPlayer.removeEventListener('pointerleave', boundPointerLeave, true);
      }
    }
    boundPlayer = null;
    boundPointerMove = null;
    boundPointerLeave = null;
  }

  function unmountOverlay(doc) {
    detachHoverListeners();
    activeDrag?.release();
    if (overlayHost && typeof overlayHost.remove === 'function') {
      overlayHost.remove();
    } else if (doc && typeof doc.getElementById === 'function') {
      const existing = doc.getElementById(OVERLAY_ID);
      if (existing && typeof existing.remove === 'function') {
        existing.remove();
      }
    }
    overlayHost = null;
    overlayFrame = null;
    pagedTextEl = null;
    activeDrag = null;
    lastRawCaptionText = '';
    pageWords = [];
  }

  function positionOverlayFrame(box) {
    if (!overlayFrame) return;
    const safe = sanitizeBox(box);
    overlayFrame.style.left = `${(safe.leftPct * 100).toFixed(2)}%`;
    overlayFrame.style.top = `${(safe.topPct * 100).toFixed(2)}%`;
    overlayFrame.style.width = `${(safe.widthPct * 100).toFixed(2)}%`;
    overlayFrame.style.height = `${(safe.heightPct * 100).toFixed(2)}%`;
  }

  function createOverlay(doc, player) {
    const host = doc.createElement('div');
    host.id = OVERLAY_ID;

    const shadow = host.attachShadow({ mode: 'closed' });
    const style = doc.createElement('style');
    style.textContent = buildOverlayCss();

    const frame = doc.createElement('div');
    frame.className = 'frame';

    const textLayer = doc.createElement('div');
    textLayer.className = 'paged-text';
    textLayer.dir = 'auto';
    frame.appendChild(textLayer);

    for (const edgeName of Object.keys(EDGE_CURSORS)) {
      const handle = doc.createElement('div');
      handle.className = `edge edge-${edgeName}`;
      handle.dataset.edge = edgeName;

      handle.addEventListener('pointerenter', () => {
        frame.classList.add('is-hovered');
      });
      handle.addEventListener('pointerleave', () => {
        if (!activeDrag) {
          frame.classList.remove('is-hovered');
        }
      });

      const blockClick = (e) => {
        if (typeof e.stopPropagation === 'function') e.stopPropagation();
        if (typeof e.preventDefault === 'function') e.preventDefault();
      };
      handle.addEventListener('click', blockClick);
      handle.addEventListener('dblclick', blockClick);
      handle.addEventListener('mousedown', blockClick);
      handle.addEventListener('mouseup', blockClick);

      const handleWindowMove = (e) => {
        if (!activeDrag || activeDrag.pointerId !== e.pointerId) return;
        blockClick(e);
        const nextBox = computeResizedBox(
          activeDrag.startBox,
          activeDrag.edge,
          e.clientX - activeDrag.startX,
          e.clientY - activeDrag.startY,
          activeDrag.playerWidth,
          activeDrag.playerHeight
        );
        latestBox = nextBox;
        applyBoxCssVars(doc, nextBox);
        positionOverlayFrame(nextBox);
        applyFixedBoxFontSize(doc, player, nextBox, latestMaxFontMode, latestUserFontPx);
        syncPagedCaptionText(getCaptionWindows(player));
        if (typeof onBoxChangeCallback === 'function') {
          onBoxChangeCallback(nextBox);
        }
      };

      const handleWindowEnd = (e) => {
        if (!activeDrag || activeDrag.pointerId !== e.pointerId) return;
        blockClick(e);
        activeDrag.release();
        activeDrag = null;
        frame.classList.remove('is-dragging');
        frame.classList.remove('is-hovered');
        if (typeof onBoxCommitCallback === 'function') {
          onBoxCommitCallback({ ...latestBox });
        }
      };

      handle.addEventListener('pointerdown', (e) => {
        blockClick(e);
        if (e.button !== 0 || activeDrag) return;
        const rect = player.getBoundingClientRect();
        if (rect.width <= 0 || rect.height <= 0) return;

        activeDrag = {
          edge: edgeName,
          pointerId: e.pointerId,
          startX: e.clientX,
          startY: e.clientY,
          startBox: { ...latestBox },
          playerWidth: rect.width,
          playerHeight: rect.height,
          release() {
            if (typeof root.removeEventListener !== 'function') return;
            root.removeEventListener('pointermove', handleWindowMove, true);
            root.removeEventListener('pointerup', handleWindowEnd, true);
            root.removeEventListener('pointercancel', handleWindowEnd, true);
          }
        };
        frame.classList.add('is-dragging');
        if (typeof handle.setPointerCapture === 'function') {
          try {
            handle.setPointerCapture(e.pointerId);
          } catch {
            // Ignore capture errors in synthetic tests
          }
        }
        if (typeof root.addEventListener === 'function') {
          root.addEventListener('pointermove', handleWindowMove, true);
          root.addEventListener('pointerup', handleWindowEnd, true);
          root.addEventListener('pointercancel', handleWindowEnd, true);
        }
      });

      handle.addEventListener('pointermove', handleWindowMove);
      handle.addEventListener('pointerup', handleWindowEnd);
      handle.addEventListener('pointercancel', handleWindowEnd);

      frame.appendChild(handle);
    }

    shadow.appendChild(style);
    shadow.appendChild(frame);

    return { host, frame, textLayer };
  }

  function syncResizableBox(doc, player, settings, callbacks) {
    const safe = settings && typeof settings === 'object' ? settings : {};
    const enabled = safe.enabled !== false;
    const boxActive = enabled && safe.roundedBackgroundEnabled !== false;

    if (!doc || !player || !boxActive) {
      unmountOverlay(doc);
      clearBoxCssVars(doc);
      return { active: false };
    }

    const captionWins = getCaptionWindows(player);

    if (!activeDrag) {
      latestBox = sanitizeBox(safe.captionBox);
    }
    latestMaxFontMode = safe.maxFontSizeToBox === true;
    latestUserFontPx =
      typeof safe.fontSizePx === 'number' && Number.isFinite(safe.fontSizePx)
        ? safe.fontSizePx
        : null;

    applyBoxCssVars(doc, latestBox);
    onBoxChangeCallback = callbacks?.onChange || null;
    onBoxCommitCallback = callbacks?.onCommit || null;

    if (captionWins.length === 0 && !activeDrag) {
      unmountOverlay(doc);
      return { active: true, overlayVisible: false, box: latestBox };
    }

    if (!overlayHost || overlayHost.parentNode !== player) {
      unmountOverlay(doc);
      const created = createOverlay(doc, player);
      overlayHost = created.host;
      overlayFrame = created.frame;
      pagedTextEl = created.textLayer;
      player.appendChild(overlayHost);

      if (typeof player.addEventListener === 'function') {
        boundPlayer = player;
        boundPointerMove = (e) => {
          if (!overlayFrame) return;
          if (isPlayerFullscreen(doc, player)) {
            overlayFrame.classList.add('is-fullscreen');
            overlayFrame.classList.remove('is-box-hovered');
            return;
          }
          overlayFrame.classList.remove('is-fullscreen');
          const inside =
            Boolean(activeDrag) ||
            isPointInsideBox(e.clientX, e.clientY, player, latestBox);
          overlayFrame.classList.toggle('is-box-hovered', inside);
        };
        boundPointerLeave = () => {
          if (!overlayFrame || activeDrag) return;
          overlayFrame.classList.remove('is-box-hovered');
        };
        player.addEventListener('pointermove', boundPointerMove, true);
        player.addEventListener('pointerleave', boundPointerLeave, true);
      }
    }

    if (overlayFrame) {
      const fs = isPlayerFullscreen(doc, player);
      overlayFrame.classList.toggle('is-fullscreen', fs);
      if (fs) {
        overlayFrame.classList.remove('is-box-hovered');
      }
    }

    positionOverlayFrame(latestBox);
    const fixedPx = applyFixedBoxFontSize(
      doc,
      player,
      latestBox,
      latestMaxFontMode,
      latestUserFontPx
    );
    syncPagedCaptionText(captionWins);

    return { active: true, overlayVisible: true, box: latestBox, fixedFontSizePx: fixedPx };
  }

  ns.resizableBox = Object.freeze({
    OVERLAY_ID,
    DEFAULT_BOX,
    BOX_LIMITS,
    EDGE_CURSORS,
    sanitizeBox,
    computeMovedBox,
    computeResizedBox,
    computeBoxMaxFontSizePx,
    computeMaxSingleLineFontPx,
    extractNewWords,
    appendWordsWithPageTurn,
    applyFixedBoxFontSize,
    buildOverlayCss,
    isPointInsideBox,
    isPlayerFullscreen,
    syncResizableBox,
    unmountOverlay
  });
})(globalThis);
