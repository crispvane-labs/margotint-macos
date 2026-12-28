/**
 * MargoTint for macOS — WKWebView Bridge Entrypoint
 * Connects native SwiftUI MargoTintSettings to the audited caption engine
 * (selectors, settingsGuard, captionBounds, captionStyler, resizableBox).
 */
(function (root) {
  'use strict';

  const selectors = root.__MARGOTINT__?.selectors;
  const settingsGuard = root.__MARGOTINT__?.settingsGuard;
  const bounds = root.__MARGOTINT__?.captionBounds;
  const styler = root.__MARGOTINT__?.captionStyler;
  const resizableBox = root.__MARGOTINT__?.resizableBox;
  if (!selectors || !settingsGuard || !bounds || !styler) return;

  let latestSettings = settingsGuard.sanitizeSettings({});
  let observedPlayer = null;
  let resizeObserver = null;
  let captionMutationObserver = null;
  let observedCaptionContainer = null;
  let currentMaxFontSizePx = bounds.BOUNDS.FALLBACK_MAX_FONT_SIZE_PX;

  function postToNative(payload) {
    try {
      root.webkit?.messageHandlers?.margotintBridge?.postMessage(payload);
    } catch {
      // Ignore if native handler is unavailable
    }
  }

  function findActivePlayer() {
    const players = document.querySelectorAll(selectors.PLAYER_CONTAINER);
    for (const el of players) {
      const rect = el.getBoundingClientRect();
      if (rect.width > 0 && rect.height > 0) return el;
    }
    return players[0] || null;
  }

  function measurePlayerBounds() {
    const player = findActivePlayer();
    if (player) {
      const rect = player.getBoundingClientRect();
      if (rect.width > 0 && rect.height > 0) {
        currentMaxFontSizePx = bounds.computeMaxFontSizePx(
          Math.round(rect.width),
          Math.round(rect.height)
        );
        return;
      }
    }
    currentMaxFontSizePx = bounds.BOUNDS.FALLBACK_MAX_FONT_SIZE_PX;
  }

  function isBoxActive() {
    return (
      latestSettings.enabled !== false &&
      latestSettings.roundedBackgroundEnabled !== false
    );
  }

  function getUsableMaxFontPx(player) {
    if (!isBoxActive() || !resizableBox || !player) return currentMaxFontSizePx;
    const rect = player.getBoundingClientRect();
    const safeBox = resizableBox.sanitizeBox(latestSettings.captionBox);
    const boxH = rect.height > 0 ? rect.height * safeBox.heightPct : 110;
    return Math.max(
      bounds.BOUNDS.MIN_READABLE_FONT_SIZE_PX,
      Math.min(
        bounds.BOUNDS.ABSOLUTE_MAX_FONT_SIZE_PX,
        resizableBox.computeMaxSingleLineFontPx(boxH)
      )
    );
  }

  function detachCaptionObserver() {
    captionMutationObserver?.disconnect();
    captionMutationObserver = null;
    observedCaptionContainer = null;
  }

  function attachCaptionObserver(player) {
    if (!player || typeof MutationObserver !== 'function') return;
    const container =
      player.querySelector(selectors.CAPTION_WINDOW_CONTAINER) || player;
    if (container === observedCaptionContainer) return;

    detachCaptionObserver();
    observedCaptionContainer = container;
    captionMutationObserver = new MutationObserver(() => {
      attachCaptionObserver(player);
      if (resizableBox) {
        resizableBox.syncResizableBox(document, player, latestSettings, {
          onCommit: (nextBox) => {
            latestSettings = settingsGuard.sanitizeSettings({
              ...latestSettings,
              captionBox: nextBox
            });
            postToNative({ type: 'boxCommitted', captionBox: latestSettings.captionBox });
          }
        });
      }
    });
    captionMutationObserver.observe(container, {
      childList: true,
      subtree: true,
      characterData: true
    });
  }

  function applyCurrent() {
    measurePlayerBounds();
    const player = findActivePlayer();
    const applied = styler.applyCaptionSettings(document, latestSettings, {
      maxFontSizePx: currentMaxFontSizePx
    });
    if (resizableBox) {
      resizableBox.syncResizableBox(document, player, latestSettings, {
        onCommit: (nextBox) => {
          latestSettings = settingsGuard.sanitizeSettings({
            ...latestSettings,
            captionBox: nextBox
          });
          postToNative({ type: 'boxCommitted', captionBox: latestSettings.captionBox });
        }
      });
    }
    attachCaptionObserver(player);
    postToNative({
      type: 'boundsUpdated',
      minFontSizePx: bounds.BOUNDS.MIN_READABLE_FONT_SIZE_PX,
      maxFontSizePx: getUsableMaxFontPx(player)
    });
    return applied;
  }

  function attachPlayerObserver() {
    const player = findActivePlayer();
    if (player === observedPlayer) return;

    if (resizeObserver) {
      resizeObserver.disconnect();
      resizeObserver = null;
    }

    observedPlayer = player;
    if (player && typeof ResizeObserver === 'function') {
      resizeObserver = new ResizeObserver(() => applyCurrent());
      resizeObserver.observe(player);
    }
    applyCurrent();
  }

  root.__MARGOTINT_MACOS__ = Object.freeze({
    applySettings(rawObj) {
      latestSettings = settingsGuard.sanitizeSettings(rawObj || {});
      attachPlayerObserver();
      return {
        minFontSizePx: bounds.BOUNDS.MIN_READABLE_FONT_SIZE_PX,
        maxFontSizePx: getUsableMaxFontPx(findActivePlayer())
      };
    },
    clampFontSize(requestedPx) {
      measurePlayerBounds();
      const player = findActivePlayer();
      const maxPx = getUsableMaxFontPx(player);
      const num = Number(requestedPx);
      const fittedPx = Number.isFinite(num)
        ? bounds.clampFontSizePx(num, maxPx).effectivePx
        : bounds.BOUNDS.MIN_READABLE_FONT_SIZE_PX;
      return {
        fittedPx,
        clamped: Number.isFinite(num) && fittedPx < num,
        minFontSizePx: bounds.BOUNDS.MIN_READABLE_FONT_SIZE_PX,
        maxFontSizePx: maxPx
      };
    }
  });

  const handleNavigation = () => {
    attachPlayerObserver();
    window.setTimeout(attachPlayerObserver, 400);
  };

  window.addEventListener('yt-navigate-finish', handleNavigation, { passive: true });
  window.addEventListener('yt-page-data-updated', handleNavigation, { passive: true });
  document.addEventListener('fullscreenchange', applyCurrent, { passive: true });
  window.addEventListener('resize', applyCurrent, { passive: true });

  if (typeof MutationObserver === 'function' && document.body) {
    const domObserver = new MutationObserver(() => {
      if (!observedPlayer || !document.contains(observedPlayer)) {
        attachPlayerObserver();
      }
      if (observedCaptionContainer && !observedCaptionContainer.isConnected) {
        detachCaptionObserver();
        applyCurrent();
      }
    });
    domObserver.observe(document.body, { childList: true, subtree: true });
  }

  attachPlayerObserver();
})(globalThis);
