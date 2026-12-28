/**
 * MargoTint — Unified Caption Styler
 * Applies strictly sanitized flat MargoTint settings directly to YouTube
 * captions: Background & Box, Font & Size, and Outline & Edge.
 * Zero innerHTML, zero page-script globals, instant clean restore when disabled.
 */
(function (root) {
  'use strict';

  const ns = (root.__MARGOTINT__ = root.__MARGOTINT__ || {});
  const HEX_COLOR_RE = /^#[0-9A-Fa-f]{6}$/;

  const LIMITS = Object.freeze({
    MIN_OUTLINE_THICKNESS_PX: 0,
    MAX_OUTLINE_THICKNESS_PX: 18,
    OUTLINE_THICKNESS_STEP_PX: 0.5
  });

  const FONT_STACKS = Object.freeze({
    casual: '"Comic Sans MS", "Chalkboard SE", cursive, sans-serif',
    cursive: '"Apple Chancery", "Brush Script MT", cursive',
    dyslexie: '"Dyslexie", "Dyslexie Regular", Verdana, Tahoma, Arial, sans-serif',
    'monospaced-sans': '"DejaVu Sans Mono", "Lucida Console", Monaco, monospace',
    'monospaced-serif': '"Courier New", Courier, monospace',
    opendyslexic: '"OpenDyslexic", "OpenDyslexic3", "OpenDyslexicAlta", Verdana, Arial, sans-serif',
    'proportional-sans': '"YouTube Noto", Roboto, Arial, Helvetica, sans-serif',
    'proportional-serif': '"Times New Roman", Times, Georgia, serif',
    'small-caps': '"YouTube Noto", Roboto, Arial, Helvetica, sans-serif'
  });

  const DYSLEXIA_FRIENDLY_FAMILIES = new Set(['dyslexie', 'opendyslexic']);

  const EDGE_SHADOWS = Object.freeze({
    none: 'none',
    'drop-shadow': '0.08em 0.10em 0.12em rgba(0, 0, 0, 0.95)',
    raised:
      '-0.04em -0.04em 0 rgba(255, 255, 255, 0.85), 0.05em 0.05em 0 rgba(0, 0, 0, 0.95), 0.10em 0.10em 0 rgba(0, 0, 0, 0.8), 0.14em 0.14em 0.06em rgba(0, 0, 0, 0.65)',
    depressed:
      '-0.06em -0.06em 0 rgba(0, 0, 0, 0.95), -0.10em -0.10em 0.04em rgba(0, 0, 0, 0.75), 0.05em 0.05em 0 rgba(255, 255, 255, 0.8), 0.09em 0.09em 0.04em rgba(255, 255, 255, 0.45)'
  });

  const EDGE_FILTERS = Object.freeze({
    none: 'none',
    'drop-shadow': 'drop-shadow(0.08em 0.10em 0.10em rgba(0, 0, 0, 0.9))',
    raised: 'drop-shadow(0.06em 0.07em 0 rgba(0, 0, 0, 0.9))',
    depressed:
      'drop-shadow(-0.05em -0.05em 0 rgba(0, 0, 0, 0.85)) drop-shadow(0.04em 0.04em 0 rgba(255, 255, 255, 0.65))'
  });

  const BG_OPACITIES = new Set([0, 25, 50, 75, 100]);
  const FONT_OPACITIES = new Set([25, 50, 75, 100]);

  function sanitizeOutlineThickness(value) {
    if (typeof value !== 'number' || !Number.isFinite(value)) {
      return 1.5;
    }
    const clamped = Math.min(
      LIMITS.MAX_OUTLINE_THICKNESS_PX,
      Math.max(LIMITS.MIN_OUTLINE_THICKNESS_PX, value)
    );
    return Number(
      (Math.round(clamped / LIMITS.OUTLINE_THICKNESS_STEP_PX) *
        LIMITS.OUTLINE_THICKNESS_STEP_PX).toFixed(1)
    );
  }

  function sanitizeOutlineColor(value, fallback = '#000000') {
    if (typeof value !== 'string') {
      return fallback;
    }
    const trimmed = value.trim();
    return HEX_COLOR_RE.test(trimmed) ? trimmed.toUpperCase() : fallback;
  }

  function hexToRgba(hex, opacityPct) {
    const safeHex = sanitizeOutlineColor(hex, '#000000');
    const r = Number.parseInt(safeHex.slice(1, 3), 16);
    const g = Number.parseInt(safeHex.slice(3, 5), 16);
    const b = Number.parseInt(safeHex.slice(5, 7), 16);
    const alpha = Math.max(0, Math.min(1, opacityPct / 100));
    return `rgba(${r}, ${g}, ${b}, ${Number(alpha.toFixed(2))})`;
  }

  function buildScopedCss(selectors) {
    const seg = selectors.CAPTION_SEGMENT;
    const win = selectors.CAPTION_WINDOW || '.caption-window';
    const container =
      selectors.CAPTION_WINDOW_CONTAINER || '.ytp-caption-window-container';

    return [
      `html[data-margotint-enabled="true"] ${seg} {`,
      '  font-family: var(--mt-font-family) !important;',
      '  font-variant: var(--mt-font-variant, normal) !important;',
      '  letter-spacing: var(--mt-letter-spacing, normal) !important;',
      '  word-spacing: var(--mt-word-spacing, normal) !important;',
      '  color: var(--mt-font-color, rgba(255, 255, 255, 1)) !important;',
      '}',
      `html[data-margotint-enabled="true"][data-margotint-outline="true"] ${seg} {`,
      '  -webkit-text-stroke-width: var(--mt-outline-width, 1.5px) !important;',
      '  -webkit-text-stroke-color: var(--mt-outline-color, #000000) !important;',
      '  paint-order: stroke fill !important;',
      '  text-shadow: var(--mt-edge-shadow, none) !important;',
      '  filter: var(--mt-edge-filter, none) !important;',
      '}',
      `html[data-margotint-enabled="true"][data-margotint-outline="false"] ${seg} {`,
      '  -webkit-text-stroke-width: 0px !important;',
      '  text-shadow: var(--mt-edge-shadow, none) !important;',
      '  filter: var(--mt-edge-filter, none) !important;',
      '}',
      `html[data-margotint-enabled="true"][data-margotint-fontsize="custom"] ${seg} {`,
      '  font-size: var(--mt-font-size) !important;',
      '  max-width: 100% !important;',
      '  overflow-wrap: break-word !important;',
      '}',
      `html[data-margotint-enabled="true"][data-margotint-fontsize="custom"] ${win} {`,
      '  max-width: calc(100% - 24px) !important;',
      '  max-height: calc(100% - 24px) !important;',
      '  overflow: hidden !important;',
      '}',
      `html[data-margotint-enabled="true"][data-margotint-bg="on"] ${container} {`,
      '  position: absolute !important;',
      '  inset: 0 !important;',
      '  width: 100% !important;',
      '  height: 100% !important;',
      '  pointer-events: none !important;',
      '  z-index: 90 !important;',
      '}',
      `html[data-margotint-enabled="true"][data-margotint-bg="on"] ${win} {`,
      '  position: absolute !important;',
      '  left: var(--mt-box-left, 15%) !important;',
      '  top: var(--mt-box-top, 72%) !important;',
      '  width: var(--mt-box-width, 70%) !important;',
      '  height: var(--mt-box-height, 22%) !important;',
      '  right: auto !important;',
      '  bottom: auto !important;',
      '  margin: 0 !important;',
      '  transform: none !important;',
      '  transition: none !important;',
      '  animation: none !important;',
      '  max-width: 100% !important;',
      '  max-height: 100% !important;',
      '  box-sizing: border-box !important;',
      '  pointer-events: none !important;',
      '  background: var(--mt-bg-color, rgba(0, 0, 0, 0.75)) !important;',
      '  background-color: var(--mt-bg-color, rgba(0, 0, 0, 0.75)) !important;',
      '  border-radius: 12px !important;',
      '  padding: 8px 14px !important;',
      '  display: flex !important;',
      '  flex-direction: column !important;',
      '  align-items: center !important;',
      '  justify-content: flex-start !important;',
      '  overflow: hidden !important;',
      '  text-align: center !important;',
      '}',
      `html[data-margotint-enabled="true"][data-margotint-bg="on"] ${win} ~ ${win} {`,
      '  background: transparent !important;',
      '  background-color: transparent !important;',
      '}',
      `html[data-margotint-enabled="true"][data-margotint-bg="on"] ${win} .captions-text,`,
      `html[data-margotint-enabled="true"][data-margotint-bg="on"] ${win} .caption-visual-line {`,
      '  visibility: hidden !important;',
      '  opacity: 0 !important;',
      '  pointer-events: none !important;',
      '}',
      `html[data-margotint-enabled="true"][data-margotint-bg="on"] ${seg} {`,
      '  visibility: hidden !important;',
      '  opacity: 0 !important;',
      '}',
      `html[data-margotint-enabled="true"][data-margotint-bg="off"] ${win} {`,
      '  background: var(--mt-window-bg, transparent) !important;',
      '  background-color: var(--mt-window-bg, transparent) !important;',
      '  border-radius: 0 !important;',
      '}',
      `html[data-margotint-enabled="true"][data-margotint-bg="off"] ${seg} {`,
      '  background: var(--mt-bg-color, transparent) !important;',
      '  background-color: var(--mt-bg-color, transparent) !important;',
      '  border-radius: 4px !important;',
      '  padding: 0.08em 0.3em !important;',
      '}'
    ].join('\n');
  }

  function ensureStyleElement(doc) {
    const selectors = ns.selectors || {
      STYLE_ELEMENT_ID: 'margotint-caption-styles',
      CAPTION_SEGMENT: '.ytp-caption-segment',
      CAPTION_WINDOW: '.caption-window',
      CAPTION_WINDOW_CONTAINER: '.ytp-caption-window-container'
    };
    const desiredCss = buildScopedCss(selectors);
    let styleEl = doc.getElementById(selectors.STYLE_ELEMENT_ID);
    if (!styleEl) {
      styleEl = doc.createElement('style');
      styleEl.id = selectors.STYLE_ELEMENT_ID;
      styleEl.textContent = desiredCss;
      const target = doc.head || doc.documentElement;
      if (target) {
        target.appendChild(styleEl);
      }
    } else if (styleEl.textContent !== desiredCss) {
      styleEl.textContent = desiredCss;
    }
    return styleEl;
  }

  const CUSTOM_PROPS = [
    '--mt-outline-width',
    '--mt-outline-stroke-width',
    '--mt-outline-color',
    '--mt-font-size',
    '--mt-font-family',
    '--mt-font-variant',
    '--mt-letter-spacing',
    '--mt-word-spacing',
    '--mt-font-color',
    '--mt-bg-color',
    '--mt-window-bg',
    '--mt-edge-shadow',
    '--mt-edge-filter'
  ];

  function applyCaptionSettings(doc, settings, options) {
    if (!doc || !doc.documentElement) {
      return { applied: false };
    }

    const rootEl = doc.documentElement;
    const safe = settings && typeof settings === 'object' ? settings : {};
    const opts = options && typeof options === 'object' ? options : {};
    const enabled = safe.enabled !== false;

    ensureStyleElement(doc);

    if (!enabled) {
      rootEl.setAttribute('data-margotint-enabled', 'false');
      rootEl.removeAttribute('data-margotint-outline');
      rootEl.removeAttribute('data-margotint-bg');
      rootEl.removeAttribute('data-margotint-box-max');
      rootEl.removeAttribute('data-margotint-fontsize');
      for (const prop of CUSTOM_PROPS) {
        rootEl.style.removeProperty(prop);
      }
      return { applied: true, enabled: false };
    }

    const outlineThicknessPx = sanitizeOutlineThickness(safe.outlineThicknessPx);
    const outlineColor = sanitizeOutlineColor(safe.outlineColor, '#000000');
    const outlineEnabled =
      typeof safe.outlineEnabled === 'boolean'
        ? safe.outlineEnabled && outlineThicknessPx > 0
        : outlineThicknessPx > 0;

    const roundedBackgroundEnabled =
      typeof safe.roundedBackgroundEnabled === 'boolean'
        ? safe.roundedBackgroundEnabled
        : true;
    const maxFontSizeToBox =
      roundedBackgroundEnabled && safe.maxFontSizeToBox === true;

    const fontFamily = Object.hasOwn(FONT_STACKS, safe.fontFamily)
      ? safe.fontFamily
      : 'proportional-sans';
    const fontColor = sanitizeOutlineColor(safe.fontColor, '#FFFFFF');
    const fontOpacityPct = FONT_OPACITIES.has(safe.fontOpacityPct)
      ? safe.fontOpacityPct
      : 100;

    const backgroundColor = sanitizeOutlineColor(safe.backgroundColor, '#000000');
    const backgroundOpacityPct = BG_OPACITIES.has(safe.backgroundOpacityPct)
      ? safe.backgroundOpacityPct
      : 75;

    const windowColor = sanitizeOutlineColor(safe.windowColor, '#000000');
    const windowOpacityPct = BG_OPACITIES.has(safe.windowOpacityPct)
      ? safe.windowOpacityPct
      : 0;

    const characterEdgeStyle = Object.hasOwn(EDGE_SHADOWS, safe.characterEdgeStyle)
      ? safe.characterEdgeStyle
      : 'none';

    const boundsApi = ns.captionBounds;
    const clampedFont = boundsApi
      ? boundsApi.clampFontSizePx(safe.fontSizePx, opts.maxFontSizePx)
      : { effectivePx: null, minPx: 14, maxPx: 48, atMin: false, atMax: false };

    rootEl.setAttribute('data-margotint-enabled', 'true');
    rootEl.setAttribute(
      'data-margotint-outline',
      outlineEnabled ? 'true' : 'false'
    );
    rootEl.setAttribute(
      'data-margotint-bg',
      roundedBackgroundEnabled ? 'on' : 'off'
    );
    rootEl.setAttribute(
      'data-margotint-box-max',
      maxFontSizeToBox ? 'true' : 'false'
    );

    rootEl.style.setProperty('--mt-outline-width', `${outlineThicknessPx}px`);
    rootEl.style.setProperty(
      '--mt-outline-stroke-width',
      outlineEnabled ? `${outlineThicknessPx}px` : '0px'
    );
    rootEl.style.setProperty('--mt-outline-color', outlineColor);
    rootEl.style.setProperty('--mt-font-family', FONT_STACKS[fontFamily]);
    rootEl.style.setProperty(
      '--mt-font-variant',
      fontFamily === 'small-caps' ? 'small-caps' : 'normal'
    );
    const isDyslexiaFont = DYSLEXIA_FRIENDLY_FAMILIES.has(fontFamily);
    rootEl.style.setProperty(
      '--mt-letter-spacing',
      isDyslexiaFont ? '0.05em' : 'normal'
    );
    rootEl.style.setProperty(
      '--mt-word-spacing',
      isDyslexiaFont ? '0.14em' : 'normal'
    );
    rootEl.style.setProperty(
      '--mt-font-color',
      hexToRgba(fontColor, fontOpacityPct)
    );
    rootEl.style.setProperty(
      '--mt-bg-color',
      hexToRgba(backgroundColor, backgroundOpacityPct)
    );
    rootEl.style.setProperty(
      '--mt-window-bg',
      windowOpacityPct > 0
        ? hexToRgba(windowColor, windowOpacityPct)
        : 'transparent'
    );
    rootEl.style.setProperty('--mt-edge-shadow', EDGE_SHADOWS[characterEdgeStyle]);
    rootEl.style.setProperty('--mt-edge-filter', EDGE_FILTERS[characterEdgeStyle]);

    if (clampedFont.effectivePx !== null) {
      rootEl.setAttribute('data-margotint-fontsize', 'custom');
      rootEl.style.setProperty('--mt-font-size', `${clampedFont.effectivePx}px`);
    } else {
      rootEl.removeAttribute('data-margotint-fontsize');
      rootEl.style.removeProperty('--mt-font-size');
    }

    return {
      applied: true,
      enabled: true,
      outlineEnabled,
      outlineThicknessPx,
      outlineColor,
      roundedBackgroundEnabled,
      maxFontSizeToBox,
      fontFamily,
      fontColor,
      fontOpacityPct,
      backgroundColor,
      backgroundOpacityPct,
      windowColor,
      windowOpacityPct,
      characterEdgeStyle,
      effectiveFontSizePx: clampedFont.effectivePx,
      minFontSizePx: clampedFont.minPx,
      maxFontSizePx: clampedFont.maxPx,
      atMinFontSize: clampedFont.atMin,
      atMaxFontSize: clampedFont.atMax
    };
  }

  ns.captionStyler = Object.freeze({
    sanitizeOutlineThickness,
    sanitizeOutlineColor,
    hexToRgba,
    buildScopedCss,
    ensureStyleElement,
    applyCaptionSettings
  });
})(globalThis);
