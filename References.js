// Picks the next ayah in a fixed rotation through all 6,236 ayahs.
//
// The index advances by STEP each hour and on each manual refresh. STEP is
// coprime with the total, so the sequence visits every ayah exactly once
// before repeating (6,236 hours, about 8.6 months). A cursor is stored with
// the cache, which keeps the position across restarts and makes "refresh"
// simply mean "next ayah".
var TOTAL_AYAHS = 6236
var STEP = 1699 // prime, and coprime with 6236 = 2^2 * 1559
var HOUR_MS = 3600000

var DEFAULT_TRANSLATION = "en.sahih"
// English editions only: the widget is designed to show one English line, so a
// setting that points at an Arabic or other-language edition is rejected.
var TRANSLATION_PATTERN = /^en\.[a-z0-9-]{2,40}$/

// Whole hours since the Unix epoch. Epoch hours are timezone-independent, so
// an hour boundary is the same instant everywhere and DST cannot skip one.
function hourNumber(date) {
  var ms = date && typeof date.getTime === "function" ? date.getTime() : Number(date)
  return Math.floor(ms / HOUR_MS)
}

// Wraps any integer into 0..TOTAL_AYAHS-1.
function normaliseIndex(value) {
  var n = Math.floor(Number(value))
  if (!isFinite(n)) return 0
  return ((n % TOTAL_AYAHS) + TOTAL_AYAHS) % TOTAL_AYAHS
}

// Where a fresh install starts: a different ayah for every hour, so the first
// verse does not depend on installation time beyond the hour.
function seedIndex(date) {
  return normaliseIndex(hourNumber(date) * STEP)
}

// Moves the cursor forward (or backward) by whole steps.
function advanceIndex(index, steps) {
  var s = Math.floor(Number(steps))
  if (!isFinite(s)) s = 1
  return normaliseIndex(normaliseIndex(index) + STEP * s)
}

function pad2(n) {
  return n < 10 ? "0" + n : String(n)
}

// Debug-friendly timestamp for the cache file.
function isoDateTime(date) {
  return date.getFullYear() + "-" + pad2(date.getMonth() + 1) + "-" + pad2(date.getDate()) +
    " " + pad2(date.getHours()) + ":" + pad2(date.getMinutes())
}

function normaliseTranslation(value) {
  var t = String(value || "").trim().toLowerCase()
  return TRANSLATION_PATTERN.test(t) ? t : DEFAULT_TRANSLATION
}

// api.alquran.cloud accepts an ayah by its global number (1..6236) and an
// edition identifier such as en.sahih or en.pickthall.
function apiUrl(ayahNumber, translation) {
  var n = Math.floor(Number(ayahNumber))
  if (!(n >= 1 && n <= TOTAL_AYAHS)) {
    throw new RangeError("ayah number out of range: " + ayahNumber)
  }
  return "https://api.alquran.cloud/v1/ayah/" + n + "/" + encodeURIComponent(normaliseTranslation(translation))
}

// Qur'an translations use brackets for clarifying words, so only collapse
// whitespace and strip the BOM some editions return. Markup is not removed
// here: the panel renders this through Text.PlainText.
function cleanText(raw) {
  return String(raw || "").replace(/^\uFEFF/, "").replace(/\s+/g, " ").trim()
}

// For values handed to Omarchy-owned widgets and notification sinks, whose
// internal text format this plugin cannot set. Never let them see markup.
function plainText(value) {
  return String(value || "")
    .replace(/</g, "\u2039")
    .replace(/>/g, "\u203A")
    .replace(/\s+/g, " ")
    .trim()
}

// Surah English names are ASCII transliterations (Al-Baqara, An-Naas, ...).
// Anything else is rejected rather than passed to a shared text sink.
function safeLabel(value, fallback) {
  var s = String(value || "").replace(/\s+/g, " ").trim()
  if (!/^[A-Za-z0-9 '().-]+$/.test(s)) return String(fallback || "")
  return s
}

function referenceLabel(surahName, surahNumber, ayahNumber) {
  var name = safeLabel(surahName, "Quran")
  var s = Math.floor(Number(surahNumber))
  var a = Math.floor(Number(ayahNumber))
  if (!(s >= 1 && s <= 114) || !(a >= 1)) return name
  return name + " " + s + ":" + a
}

if (typeof module !== "undefined") {
  module.exports = {
    TOTAL_AYAHS: TOTAL_AYAHS,
    STEP: STEP,
    DEFAULT_TRANSLATION: DEFAULT_TRANSLATION,
    hourNumber: hourNumber,
    normaliseIndex: normaliseIndex,
    seedIndex: seedIndex,
    advanceIndex: advanceIndex,
    isoDateTime: isoDateTime,
    normaliseTranslation: normaliseTranslation,
    apiUrl: apiUrl,
    cleanText: cleanText,
    plainText: plainText,
    safeLabel: safeLabel,
    referenceLabel: referenceLabel
  }
}
