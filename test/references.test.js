const test = require("node:test")
const assert = require("node:assert/strict")
const refs = require("../References.js")

test("hourNumber is a whole number of hours and advances at the boundary", () => {
  const base = Date.UTC(2026, 0, 1, 10, 0, 0)
  assert.equal(refs.hourNumber(new Date(base)), base / 3600000)
  assert.equal(refs.hourNumber(new Date(base + 3599999)), base / 3600000)
  assert.equal(refs.hourNumber(new Date(base + 3600000)), base / 3600000 + 1)
})

test("seedIndex stays in range and is stable within the same hour", () => {
  const base = Date.UTC(2026, 0, 1, 0, 0, 0)
  for (let i = 0; i < 10000; i++) {
    const date = new Date(base + i * 3600000)
    const index = refs.seedIndex(date)
    assert.ok(Number.isInteger(index), `not an integer at hour ${i}`)
    assert.ok(index >= 0 && index < refs.TOTAL_AYAHS, `out of range: ${index}`)
  }
  const morning = new Date(Date.UTC(2026, 5, 1, 9, 15, 0))
  const later = new Date(Date.UTC(2026, 5, 1, 9, 59, 59))
  assert.equal(refs.seedIndex(morning), refs.seedIndex(later))
})

test("a full cycle of hourly steps visits all 6,236 ayahs exactly once", () => {
  const seen = new Set()
  let index = 0
  for (let i = 0; i < refs.TOTAL_AYAHS; i++) {
    seen.add(index)
    index = refs.advanceIndex(index, 1)
  }
  assert.equal(seen.size, refs.TOTAL_AYAHS)
  assert.equal(index, 0, "the cursor returns to the start after a full cycle")
})

test("consecutive manual refreshes never repeat an ayah", () => {
  let index = 123
  const seen = new Set([index])
  for (let i = 0; i < 1000; i++) {
    index = refs.advanceIndex(index, 1)
    assert.ok(!seen.has(index), `repeated ayah at step ${i}`)
    seen.add(index)
  }
})

test("advanceIndex wraps in both directions and clamps bad steps", () => {
  assert.equal(refs.advanceIndex(refs.TOTAL_AYAHS - 1, 1), refs.STEP - 1)
  assert.equal(refs.advanceIndex(0, -1), refs.TOTAL_AYAHS - refs.STEP)
  assert.equal(refs.advanceIndex(5, "nope"), refs.advanceIndex(5, 1))
  assert.equal(refs.normaliseIndex(-1), refs.TOTAL_AYAHS - 1)
  assert.equal(refs.normaliseIndex(refs.TOTAL_AYAHS + 7), 7)
  assert.equal(refs.normaliseIndex("nope"), 0)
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

test("isoDateTime formats a cache-friendly timestamp", () => {
  assert.equal(refs.isoDateTime(new Date(2026, 0, 5, 9, 7)), "2026-01-05 09:07")
})
