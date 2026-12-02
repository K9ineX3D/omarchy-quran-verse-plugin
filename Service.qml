import QtQuick
import Quickshell
import Quickshell.Io
import "References.js" as References
import "Quotes.js" as Quotes

Item {
  id: root

  // Emitted only when a live clock-hour rollover fetched a different ayah.
  // Startup loads, manual refreshes and translation changes stay quiet.
  signal hourlyChanged()

  property var settings: ({})

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: home + "/.local/state/omarchy/"
  readonly property string cachePath: stateDir + "quran-verse-of-the-day.json"

  readonly property string translation: References.normaliseTranslation(setting("translation", References.DEFAULT_TRANSLATION))
  onTranslationChanged: Qt.callLater(function() { root.refreshIfStale() })

  property int currentHour: 0

  property int ayahNumber: 0
  property string surahName: ""
  property int surahNumber: 0
  property int ayahInSurah: 0
  property string verseText: ""
  property string translationName: ""
  property bool loading: false
  property string lastError: ""

  // Cursor state of the ayah that is actually on screen. index is 0-based.
  property int _cachedIndex: -1
  property int _cachedHour: -1
  property string _cachedTranslation: ""
  property int _quoteOffset: 0
  property bool _ready: false
  property bool _cacheLoaded: false
  property bool _primed: false
  property bool _refreshQueued: false

  readonly property string verseReference: root.ayahInSurah > 0 && root.surahNumber > 0
    ? References.referenceLabel(root.surahName, root.surahNumber, root.ayahInSurah)
    : ""

  // The quote is the quote of the hour the visible ayah belongs to. It changes
  // with the hourly rotation, stays stable across restarts, and does not jump
  // around on rapid manual refreshes.
  readonly property var quote: Quotes.quoteForHour(root._cachedHour > 0
    ? root._cachedHour
    : References.hourNumber(new Date()), root._quoteOffset)
  readonly property string quoteText: root.quote ? String(root.quote.text || "") : ""
  readonly property string quoteAuthor: root.quote ? String(root.quote.author || "") : ""

  readonly property string statusText: loading
    ? "Loading…"
    : (verseReference !== "" ? verseReference : (lastError !== "" ? lastError : "Quran Verse"))

  function setting(name, fallback) {
    var value = settings ? settings[name] : undefined
    return value === undefined || value === null ? fallback : value
  }

  function syncHour() {
    root.currentHour = References.hourNumber(new Date())
  }

  // Fetches the ayah at a 0-based index. `reason` is "startup", "manual",
  // "translation" or "hourly"; only "hourly" raises hourlyChanged() after a
  // successful load. Captures the index, edition and hour that were requested,
  // so a rollover or a settings change during the request cannot mislabel the
  // response.
  function fetch(index, reason) {
    if (fetchProc.running) {
      root._refreshQueued = true
      return
    }
    var idx = References.normaliseIndex(index)
    root.syncHour()
    root.loading = true
    root.lastError = ""
    fetchProc.requestedIndex = idx
    fetchProc.requestedTranslation = root.translation
    fetchProc.requestedHour = root.currentHour
    fetchProc.requestedReason = reason || "manual"
    fetchProc.command = ["curl", "-fsS", "--max-time", "8", "--max-filesize", "200000",
      References.apiUrl(idx + 1, fetchProc.requestedTranslation)]
    fetchProc.running = true
  }

  // Manual refresh: always moves to the next ayah in the rotation.
  function refresh() {
    if (fetchProc.running) {
      root._refreshQueued = true
      return
    }
    root.syncHour()
    var base = root._cachedIndex >= 0 ? root._cachedIndex : References.seedIndex(new Date())
    root.fetch(References.advanceIndex(base, 1), "manual")
  }

  // Manual quote refresh: moves to the next quote without touching the ayah.
  // The offset is stored with the cache, so it survives a shell restart and
  // stays independent of the verse's own rotation.
  function refreshQuote() {
    root._quoteOffset = Quotes.normaliseOffset(root._quoteOffset + 1)
    if (root._cachedIndex >= 0) root.saveQuoteOffset()
  }

  // Automatic path: a new ayah once per clock hour. A translation change
  // refetches the same ayah in the new edition instead of skipping it.
  function refreshIfStale() {
    if (!root._ready || !root._cacheLoaded || fetchProc.running) return
    root.syncHour()
    if (root._cachedIndex < 0) {
      root.fetch(References.seedIndex(new Date()), "startup")
    } else if (root._cachedTranslation !== root.translation) {
      root.fetch(root._cachedIndex, "translation")
    } else if (root._cachedHour !== root.currentHour) {
      root.fetch(References.advanceIndex(root._cachedIndex, 1), root._primed ? "hourly" : "startup")
    }
  }

  // Runs after a request settles. Retries only when the request itself became
  // outdated, or when a click arrived while it was in flight. A plain network
  // failure must not spin: that would re-run curl in a loop while offline.
  function retryIfRequestStale() {
    if (fetchProc.running) return
    if (root._refreshQueued) {
      root._refreshQueued = false
      root.refresh()
      return
    }
    root.syncHour()
    if (fetchProc.requestedTranslation !== root.translation) {
      root.fetch(fetchProc.requestedIndex, "translation")
    } else if (fetchProc.requestedHour !== root.currentHour) {
      root.fetch(References.advanceIndex(fetchProc.requestedIndex, 1),
        fetchProc.requestedReason === "hourly" ? "hourly" : "startup")
    }
  }

  function cachePayload() {
    return {
      hour: root._cachedHour,
      index: root._cachedIndex,
      translation: root._cachedTranslation,
      quoteOffset: root._quoteOffset,
      ayah: root._cachedIndex + 1,
      surahName: root.surahName,
      surahNumber: root.surahNumber,
      ayahInSurah: root.ayahInSurah,
      text: root.verseText,
      translationName: root.translationName,
      updatedAt: References.isoDateTime(new Date())
    }
  }

  function saveCache(index, translation, hour) {
    // Mark the cache as current before writing, so a load event triggered by
    // the write cannot look stale and start a second fetch.
    root._cachedIndex = index
    root._cachedTranslation = translation
    root._cachedHour = hour
    cacheFile.setText(JSON.stringify(root.cachePayload(), null, 2) + "\n")
  }

  function saveQuoteOffset() {
    cacheFile.setText(JSON.stringify(root.cachePayload(), null, 2) + "\n")
  }

  function _applyCache(raw) {
    try {
      var data = JSON.parse(String(raw || ""))
      if (!data || typeof data !== "object") throw new Error("bad cache")

      var idx = Math.floor(Number(data.index))
      if (!(idx >= 0 && idx < References.TOTAL_AYAHS)) {
        // Cache written by the day-based version: only the global ayah number
        // exists, so keep that verse and treat it as current for this hour.
        var ayah = Math.floor(Number(data.ayah))
        idx = ayah >= 1 && ayah <= References.TOTAL_AYAHS ? ayah - 1 : -1
      }
      if (idx < 0) throw new Error("bad index")

      var hour = Math.floor(Number(data.hour))
      if (!(hour > 0)) hour = References.hourNumber(new Date())

      root._cachedIndex = idx
      root._cachedHour = hour
      root._cachedTranslation = String(data.translation || "")
      root._quoteOffset = Quotes.normaliseOffset(data.quoteOffset)

      if (typeof data.text === "string" && data.text !== "") {
        root.ayahNumber = Number(data.ayah) || idx + 1
        root.surahName = References.safeLabel(data.surahName, "Quran")
        root.surahNumber = Number(data.surahNumber) || 0
        root.ayahInSurah = Number(data.ayahInSurah) || 0
        root.verseText = References.cleanText(data.text)
        root.translationName = References.safeLabel(data.translationName, "")
      }
    } catch (e) {
      root._cachedIndex = -1
      root._cachedHour = -1
      root._cachedTranslation = ""
      root._quoteOffset = 0
    }
    root._cacheLoaded = true
    root.refreshIfStale()
    // A cache that already matches this hour needs no startup fetch, so the
    // session is primed immediately. A stale or missing cache primes after its
    // fetch settles (see onExited), which keeps the startup reconciliation from
    // raising a preview.
    if (root._cachedIndex >= 0
        && root._cachedHour === root.currentHour
        && root._cachedTranslation === root.translation) {
      root._primed = true
    }
  }

  Process {
    id: ensureDirProc
    command: ["mkdir", "-p", root.stateDir]
    running: false
  }

  Process {
    id: fetchProc
    running: false
    property int requestedIndex: 0
    property string requestedTranslation: ""
    property int requestedHour: 0
    property string requestedReason: "manual"
    stdout: StdioCollector { id: fetchStdout; waitForEnd: true }
    stderr: StdioCollector { id: fetchStderr; waitForEnd: true }
    onExited: function(exitCode) {
      root.loading = false
      // The startup reconciliation has settled, so a later clock-hour change
      // should count as a live rollover and may raise the preview.
      root._primed = true
      if (exitCode !== 0) {
        root.lastError = "Couldn't load the ayah"
        Qt.callLater(root.retryIfRequestStale)
        return
      }
      var stdout = String(fetchStdout.text || "")
      if (stdout.length > 200000) {
        root.lastError = "The ayah response was too large"
        Qt.callLater(root.retryIfRequestStale)
        return
      }
      try {
        var data = JSON.parse(stdout)
        if (data && data.code === 404) throw new Error("edition")
        if (!data || data.code !== 200 || !data.data || typeof data.data.text !== "string") {
          throw new Error("empty response")
        }
        var ayah = data.data
        var editionId = String(ayah.edition && ayah.edition.identifier || "").toLowerCase()
        // The API silently falls back to an Arabic edition for unknown
        // editions. Refuse that instead of rendering Arabic in an English-only
        // widget.
        if (editionId !== fetchProc.requestedTranslation) throw new Error("edition")
        var text = References.cleanText(ayah.text)
        if (text === "" || text.length > 8000) throw new Error("bad text")
        root.ayahNumber = Number(ayah.number) || fetchProc.requestedIndex + 1
        root.surahName = References.safeLabel(ayah.surah && ayah.surah.englishName, "Quran")
        root.surahNumber = Number(ayah.surah && ayah.surah.number) || 0
        root.ayahInSurah = Number(ayah.numberInSurah) || 0
        root.verseText = text
        root.translationName = References.safeLabel(
          ayah.edition && ayah.edition.englishName,
          fetchProc.requestedTranslation)
        root.lastError = ""
        root.saveCache(fetchProc.requestedIndex, fetchProc.requestedTranslation, fetchProc.requestedHour)
        if (fetchProc.requestedReason === "hourly") root.hourlyChanged()
      } catch (e) {
        root.lastError = String(e && e.message) === "edition"
          ? "Unknown translation edition"
          : "Couldn't parse the ayah"
      }
      // The edition or the hour may have moved on while this request was in
      // flight; re-check now that fetchProc.running has settled.
      Qt.callLater(root.retryIfRequestStale)
    }
  }

  property FileView cacheFile: FileView {
    path: root.cachePath
    watchChanges: false
    atomicWrites: true
    printErrors: false
    onLoaded: root._applyCache(text())
    onLoadFailed: {
      root._cacheLoaded = true
      root.refreshIfStale()
    }
  }

  // Checked once a minute: the ayah changes within a minute of every clock
  // hour, and a suspend/resume cycle is caught as soon as timers run again.
  Timer {
    interval: 60000
    repeat: true
    running: true
    onTriggered: root.refreshIfStale()
  }

  Component.onCompleted: {
    ensureDirProc.running = true
    root.syncHour()
    root._ready = true
    Qt.callLater(function() { cacheFile.reload() })
  }
}
