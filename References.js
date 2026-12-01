// Picks one of the 6,236 ayahs for each day.
//
// The ayah number is a modular walk over the whole Quran: STEP is coprime with
// the total, so the sequence visits every ayah exactly once before repeating
// (6,236 days, about 17 years). The same date always resolves to the same
// ayah, in every timezone, because the day number is built from the local
// calendar date converted to a UTC day count (DST cannot skip or repeat a day).
var TOTAL_AYAHS = 6236
var STEP = 1699 // prime, and coprime with 6236 = 2^2 * 1559
var OFFSET = 0

var DEFAULT_TRANSLATION = "en.sahih"
// English editions only: the widget is designed to show one English line, so a
// setting that points at an Arabic or other-language edition is rejected.
var TRANSLATION_PATTERN = /^en\.[a-z0-9-]{2,40}$/

function dayNumber(date) {
  var utc = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate())
  return Math.floor(utc / 86400000)
}

function ayahNumberForDate(date) {
  var index = ((dayNumber(date) * STEP + OFFSET) % TOTAL_AYAHS + TOTAL_AYAHS) % TOTAL_AYAHS
  return index + 1
}

function pad2(n) {
  return n < 10 ? "0" + n : String(n)
}

function isoDate(date) {
  return date.getFullYear() + "-" + pad2(date.getMonth() + 1) + "-" + pad2(date.getDate())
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
    DEFAULT_TRANSLATION: DEFAULT_TRANSLATION,
    ayahNumberForDate: ayahNumberForDate,
    isoDate: isoDate,
    normaliseTranslation: normaliseTranslation,
    apiUrl: apiUrl,
    cleanText: cleanText,
    plainText: plainText,
    safeLabel: safeLabel,
    referenceLabel: referenceLabel
  }
}
