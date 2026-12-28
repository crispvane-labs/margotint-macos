/**
 * MargoTint — Content-script settings sanitizer
 * Classic-script mirror of src/shared/settingsSchema.js so YouTube content
 * scripts persist and apply only finite, hex-safe, whitelist-validated settings.
 */
(function (root) {
  'use strict';

  const ns = (root.__MARGOTINT__ = root.__MARGOTINT__ || {});

  const THEME_MODES = Object.freeze(['auto', 'light', 'dark']);
  const FONT_FAMILIES = Object.freeze([
    'casual',
    'cursive',
    'dyslexie',
    'monospaced-sans',
    'monospaced-serif',
    'opendyslexic',
    'proportional-sans',
    'proportional-serif',
    'small-caps'
  ]);
  const CAPTION_COLORS = Object.freeze([
    '#FFFFFF',
    '#FFFF00',
    '#00FF00',
    '#00FFFF',
    '#0000FF',
    '#FF00FF',
    '#FF0000',
    '#000000'
  ]);
  const BACKGROUND_OPACITIES_PCT = Object.freeze([0, 25, 50, 75, 100]);
  const FONT_OPACITIES_PCT = Object.freeze([25, 50, 75, 100]);
  const CHARACTER_EDGE_STYLES = Object.freeze([
    'none',
    'drop-shadow',
    'raised',
    'depressed'
  ]);
  const LIMITS = Object.freeze({
    MIN_OUTLINE_THICKNESS_PX: 0,
    MAX_OUTLINE_THICKNESS_PX: 18,
    OUTLINE_THICKNESS_STEP_PX: 0.5,
    MIN_FONT_SIZE_PX: 14,
    MAX_FONT_SIZE_PX: 120
  });
  const DEFAULT_CAPTION_BOX = Object.freeze({
    leftPct: 0.15,
    topPct: 0.72,
    widthPct: 0.7,
    heightPct: 0.22
  });
  const DEFAULT_SETTINGS = Object.freeze({
    schemaVersion: 2,
    enabled: true,
    backgroundColor: '#000000',
    backgroundOpacityPct: 75,
    roundedBackgroundEnabled: true,
    captionBox: DEFAULT_CAPTION_BOX,
    maxFontSizeToBox: false,
    windowColor: '#000000',
    windowOpacityPct: 0,
    fontColor: '#FFFFFF',
    fontFamily: 'proportional-sans',
    fontOpacityPct: 100,
    fontSizePx: null,
    characterEdgeStyle: 'none',
    outlineEnabled: true,
    outlineColor: '#000000',
    outlineThicknessPx: 1.5,
    themeMode: 'auto'
  });

  const HEX_COLOR_RE = /^#[0-9A-Fa-f]{6}$/;
  const VALID_FONT_FAMILIES = new Set(FONT_FAMILIES);
  const VALID_CAPTION_COLORS = new Set(CAPTION_COLORS);
  const VALID_EDGE_STYLES = new Set(CHARACTER_EDGE_STYLES);

  function clampNumber(value, min, max, fallbackValue) {
    if (typeof value !== 'number' || !Number.isFinite(value)) {
      return fallbackValue;
    }
    return Math.min(max, Math.max(min, value));
  }

  function roundToStep(value, step) {
    return Math.round(value / step) * step;
  }

  function sanitizeHexColor(value, fallback = DEFAULT_SETTINGS.outlineColor) {
    if (typeof value !== 'string') {
      return fallback;
    }
    const trimmed = value.trim();
    if (!HEX_COLOR_RE.test(trimmed)) {
      return fallback;
    }
    return trimmed.toUpperCase();
  }

  function sanitizeCaptionBox(raw) {
    const input = raw && typeof raw === 'object' ? raw : {};
    const minW = 0.01;
    const minH = 0.01;
    const widthPct = Number(
      clampNumber(input.widthPct, minW, 1, DEFAULT_CAPTION_BOX.widthPct).toFixed(4)
    );
    const heightPct = Number(
      clampNumber(input.heightPct, minH, 1, DEFAULT_CAPTION_BOX.heightPct).toFixed(4)
    );
    const leftPct = Number(
      clampNumber(
        input.leftPct,
        0,
        Math.max(0, 1 - widthPct),
        Math.min(DEFAULT_CAPTION_BOX.leftPct, Math.max(0, 1 - widthPct))
      ).toFixed(4)
    );
    const topPct = Number(
      clampNumber(
        input.topPct,
        0,
        Math.max(0, 1 - heightPct),
        Math.min(DEFAULT_CAPTION_BOX.topPct, Math.max(0, 1 - heightPct))
      ).toFixed(4)
    );
    return { leftPct, topPct, widthPct, heightPct };
  }

  function pickCaptionColor(val, fallback) {
    const clean = sanitizeHexColor(val, fallback);
    return VALID_CAPTION_COLORS.has(clean) ? clean : fallback;
  }

  function pickAllowedNum(val, allowed, fallback) {
    return typeof val === 'number' && allowed.includes(val) ? val : fallback;
  }

  function sanitizeSettings(raw) {
    const input = raw && typeof raw === 'object' ? raw : {};

    const rawOutline = clampNumber(
      input.outlineThicknessPx,
      LIMITS.MIN_OUTLINE_THICKNESS_PX,
      LIMITS.MAX_OUTLINE_THICKNESS_PX,
      DEFAULT_SETTINGS.outlineThicknessPx
    );
    const outlineThicknessPx = Number(
      roundToStep(rawOutline, LIMITS.OUTLINE_THICKNESS_STEP_PX).toFixed(1)
    );
    const outlineEnabled =
      typeof input.outlineEnabled === 'boolean'
        ? input.outlineEnabled
        : outlineThicknessPx > 0;

    let fontSizePx = null;
    if (input.fontSizePx !== null && input.fontSizePx !== undefined) {
      const clampedFont = clampNumber(
        input.fontSizePx,
        LIMITS.MIN_FONT_SIZE_PX,
        LIMITS.MAX_FONT_SIZE_PX,
        NaN
      );
      fontSizePx = Number.isFinite(clampedFont) ? Math.round(clampedFont) : null;
    }

    const themeMode =
      typeof input.themeMode === 'string' && THEME_MODES.includes(input.themeMode)
        ? input.themeMode
        : DEFAULT_SETTINGS.themeMode;
    const fontFamily = VALID_FONT_FAMILIES.has(input.fontFamily)
      ? input.fontFamily
      : DEFAULT_SETTINGS.fontFamily;
    const characterEdgeStyle = VALID_EDGE_STYLES.has(input.characterEdgeStyle)
      ? input.characterEdgeStyle
      : DEFAULT_SETTINGS.characterEdgeStyle;

    return {
      schemaVersion: 2,
      enabled:
        typeof input.enabled === 'boolean' ? input.enabled : DEFAULT_SETTINGS.enabled,
      backgroundColor: pickCaptionColor(
        input.backgroundColor,
        DEFAULT_SETTINGS.backgroundColor
      ),
      backgroundOpacityPct: pickAllowedNum(
        input.backgroundOpacityPct,
        BACKGROUND_OPACITIES_PCT,
        DEFAULT_SETTINGS.backgroundOpacityPct
      ),
      roundedBackgroundEnabled:
        typeof input.roundedBackgroundEnabled === 'boolean'
          ? input.roundedBackgroundEnabled
          : DEFAULT_SETTINGS.roundedBackgroundEnabled,
      captionBox: sanitizeCaptionBox(input.captionBox),
      maxFontSizeToBox:
        typeof input.maxFontSizeToBox === 'boolean'
          ? input.maxFontSizeToBox
          : DEFAULT_SETTINGS.maxFontSizeToBox,
      windowColor: pickCaptionColor(input.windowColor, DEFAULT_SETTINGS.windowColor),
      windowOpacityPct: pickAllowedNum(
        input.windowOpacityPct,
        BACKGROUND_OPACITIES_PCT,
        DEFAULT_SETTINGS.windowOpacityPct
      ),
      fontColor: pickCaptionColor(input.fontColor, DEFAULT_SETTINGS.fontColor),
      fontFamily,
      fontOpacityPct: pickAllowedNum(
        input.fontOpacityPct,
        FONT_OPACITIES_PCT,
        DEFAULT_SETTINGS.fontOpacityPct
      ),
      fontSizePx,
      characterEdgeStyle,
      outlineEnabled,
      outlineColor: sanitizeHexColor(input.outlineColor, DEFAULT_SETTINGS.outlineColor),
      outlineThicknessPx,
      themeMode
    };
  }

  ns.settingsGuard = Object.freeze({
    DEFAULT_SETTINGS,
    sanitizeSettings,
    sanitizeCaptionBox,
    sanitizeHexColor
  });
})(globalThis);
