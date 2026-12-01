const test = require("node:test")
const assert = require("node:assert/strict")
const refs = require("../References.js")

test("every date maps to an ayah in 1..6236", () => {
  const start = new Date(2026, 0, 1)
  for (let i = 0; i < 10000; i++) {
    const date = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i)
    const n = refs.ayahNumberForDate(date)
    assert.ok(Number.isInteger(n), `not an integer for ${date.toISOString()}`)
    assert.ok(n >= 1 && n <= refs.TOTAL_AYAHS, `out of range: ${n}`)
  }
})

test("a full cycle visits all 6,236 ayahs exactly once", () => {
  const start = new Date(2026, 0, 1)
  const seen = new Set()
  for (let i = 0; i < refs.TOTAL_AYAHS; i++) {
    const date = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i)
    seen.add(refs.ayahNumberForDate(date))
  }
  assert.equal(seen.size, refs.TOTAL_AYAHS)
})

test("the same date always resolves to the same ayah", () => {
  const date = new Date(2026, 11, 1)
  const first = refs.ayahNumberForDate(date)
  for (let i = 0; i < 10; i++) {
    assert.equal(refs.ayahNumberForDate(new Date(2026, 11, 1)), first)
  }
})

test("isoDate uses zero-padded local components", () => {
  assert.equal(refs.isoDate(new Date(2026, 0, 5)), "2026-01-05")
  assert.equal(refs.isoDate(new Date(2026, 11, 31)), "2026-12-31")
})

test("apiUrl builds a fixed HTTPS endpoint", () => {
  assert.equal(
    refs.apiUrl(262, "en.sahih"),
    "https://api.alquran.cloud/v1/ayah/262/en.sahih")
  assert.equal(
    refs.apiUrl(1, "EN.ASAD"),
    "https://api.alquran.cloud/v1/ayah/1/en.asad")
})

test("apiUrl rejects out-of-range ayah numbers", () => {
  assert.throws(() => refs.apiUrl(0, "en.sahih"), RangeError)
  assert.throws(() => refs.apiUrl(6237, "en.sahih"), RangeError)
  assert.throws(() => refs.apiUrl("nope", "en.sahih"), RangeError)
})

test("normaliseTranslation accepts English editions and falls back", () => {
  assert.equal(refs.normaliseTranslation("en.sahih"), "en.sahih")
  assert.equal(refs.normaliseTranslation("  EN.Pickthall  "), "en.pickthall")
  assert.equal(refs.normaliseTranslation(""), refs.DEFAULT_TRANSLATION)
  assert.equal(refs.normaliseTranslation("https://evil.example"), refs.DEFAULT_TRANSLATION)
  assert.equal(refs.normaliseTranslation("en.sahih/../../x"), refs.DEFAULT_TRANSLATION)
  assert.equal(refs.normaliseTranslation("ar.alafasy"), refs.DEFAULT_TRANSLATION)
  assert.equal(refs.normaliseTranslation("quran-uthmani"), refs.DEFAULT_TRANSLATION)
})

test("cleanText strips the BOM and collapses whitespace", () => {
  assert.equal(refs.cleanText("\uFEFF  In the name of Allah.\n\n"), "In the name of Allah.")
  assert.equal(refs.cleanText("a\n b\tc"), "a b c")
  assert.equal(refs.cleanText(""), "")
})

test("plainText neutralizes markup for shared sinks", () => {
  assert.equal(refs.plainText("<b>Al-Baqara</b>"), "\u2039b\u203AAl-Baqara\u2039/b\u203A")
  assert.equal(refs.plainText("<img src=x onerror=alert(1)>"), "\u2039img src=x onerror=alert(1)\u203A")
})

test("safeLabel rejects markup and keeps ordinary surah names", () => {
  assert.equal(refs.safeLabel("Al-Baqara", "Quran"), "Al-Baqara")
  assert.equal(refs.safeLabel("An-Naas", "Quran"), "An-Naas")
  assert.equal(refs.safeLabel("<img src=x>", "Quran"), "Quran")
  assert.equal(refs.safeLabel("", "Quran"), "Quran")
})

test("referenceLabel formats surah name and verse number", () => {
  assert.equal(refs.referenceLabel("Al-Baqara", 2, 255), "Al-Baqara 2:255")
  assert.equal(refs.referenceLabel("An-Naas", 114, 6), "An-Naas 114:6")
  assert.equal(refs.referenceLabel("Al-Baqara", 0, 255), "Al-Baqara")
  assert.equal(refs.referenceLabel("Al-Baqara", 2, 0), "Al-Baqara")
})
