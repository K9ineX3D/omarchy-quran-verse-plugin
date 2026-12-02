const test = require("node:test")
const assert = require("node:assert/strict")
const quotes = require("../Quotes.js")

test("the bundled quote list is sizeable and free of empty entries", () => {
  assert.ok(quotes.TOTAL_QUOTES >= 100, `only ${quotes.TOTAL_QUOTES} quotes`)
  for (const quote of quotes.QUOTES) {
    assert.equal(typeof quote.text, "string")
    assert.equal(typeof quote.author, "string")
    assert.ok(quote.text.trim().length > 0, "empty quote text")
    assert.ok(quote.author.trim().length > 0, "empty quote author")
    assert.ok(quote.text.length <= 220, `quote too long: ${quote.text}`)
  }
})

test("quote texts are unique", () => {
  const seen = new Set()
  for (const quote of quotes.QUOTES) {
    assert.ok(!seen.has(quote.text), `duplicate quote: ${quote.text}`)
    seen.add(quote.text)
  }
})

test("quoteForHour is stable within an hour and advances at the boundary", () => {
  const first = quotes.quoteForHour(123)
  assert.equal(quotes.quoteForHour(123), first)
  assert.notEqual(quotes.quoteForHour(124), first)
})

test("quoteForHour wraps in both directions and survives bad input", () => {
  assert.equal(quotes.quoteForHour(quotes.TOTAL_QUOTES), quotes.QUOTES[0])
  assert.equal(quotes.quoteForHour(-1), quotes.QUOTES[quotes.TOTAL_QUOTES - 1])
  assert.equal(quotes.quoteForHour("nope"), quotes.QUOTES[0])
  assert.equal(quotes.quoteForHour(undefined), quotes.QUOTES[0])
})

test("a manual quote offset moves independently and wraps", () => {
  assert.equal(quotes.quoteForHour(10, 1), quotes.QUOTES[11])
  assert.equal(quotes.quoteForHour(quotes.TOTAL_QUOTES - 1, 1), quotes.QUOTES[0])
  assert.equal(quotes.quoteForHour(0, -1), quotes.QUOTES[quotes.TOTAL_QUOTES - 1])
  assert.equal(quotes.quoteForHour(10, quotes.TOTAL_QUOTES), quotes.quoteForHour(10))
  assert.equal(quotes.quoteForHour(10, "nope"), quotes.quoteForHour(10))
  assert.equal(quotes.normaliseOffset(-1), quotes.TOTAL_QUOTES - 1)
  assert.equal(quotes.normaliseOffset(quotes.TOTAL_QUOTES + 3), 3)
  assert.equal(quotes.normaliseOffset("nope"), 0)
})

test("a full quote cycle visits every quote exactly once", () => {
  const seen = new Set()
  for (let hour = 0; hour < quotes.TOTAL_QUOTES; hour++) {
    seen.add(quotes.quoteForHour(hour).text)
  }
  assert.equal(seen.size, quotes.TOTAL_QUOTES)
})
