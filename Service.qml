import QtQuick
import Quickshell
import Quickshell.Io
import "References.js" as References

Item {
  id: root

  property var settings: ({})

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: home + "/.local/state/omarchy/"
  readonly property string cachePath: stateDir + "quran-verse-of-the-day.json"

  readonly property string translation: References.normaliseTranslation(setting("translation", References.DEFAULT_TRANSLATION))
  onTranslationChanged: Qt.callLater(function() { root.refreshIfStale() })

  property string todayIso: ""
  property int todayAyah: 0

  property int ayahNumber: 0
  property string surahName: ""
  property int surahNumber: 0
  property int ayahInSurah: 0
  property string verseText: ""
  property string translationName: ""
  property bool loading: false
  property string lastError: ""

  property string _cachedDate: ""
  property string _cachedTranslation: ""
  property int _cachedAyah: 0
  property bool _ready: false

  readonly property string verseReference: root.ayahInSurah > 0 && root.surahNumber > 0
    ? References.referenceLabel(root.surahName, root.surahNumber, root.ayahInSurah)
    : ""

  readonly property string statusText: loading
    ? "Loading…"
    : (verseReference !== "" ? verseReference : (lastError !== "" ? lastError : "Quran Verse"))

  function setting(name, fallback) {
    var value = settings ? settings[name] : undefined
    return value === undefined || value === null ? fallback : value
  }

  function syncToday() {
    var now = new Date()
    root.todayIso = References.isoDate(now)
    root.todayAyah = References.ayahNumberForDate(now)
  }

  // Captures the reference/translation/date actually requested, so a settings
  // change or midnight rollover that lands mid-flight cannot mislabel the
  // response that comes back.
  function fetch() {
    if (fetchProc.running) return
    root.syncToday()
    root.loading = true
    root.lastError = ""
    fetchProc.requestedTranslation = root.translation
    fetchProc.requestedAyah = root.todayAyah
    fetchProc.requestedDate = root.todayIso
    fetchProc.command = ["curl", "-fsS", "--max-time", "8", "--max-filesize", "200000",
      References.apiUrl(fetchProc.requestedAyah, fetchProc.requestedTranslation)]
    fetchProc.running = true
  }

  function refresh() {
    fetch()
  }

  // Retry only when the request itself became outdated (midnight rolled over,
  // translation changed). A plain network failure must not spin: that would
  // re-run curl in a loop while the machine is offline.
  function retryIfRequestStale() {
    if (fetchProc.running) return
    root.syncToday()
    if (fetchProc.requestedDate !== root.todayIso ||
        fetchProc.requestedTranslation !== root.translation ||
        fetchProc.requestedAyah !== root.todayAyah) root.fetch()
  }

  function refreshIfStale() {
    if (!root._ready || fetchProc.running) return
    root.syncToday()
    if (root._cachedDate !== root.todayIso ||
        root._cachedTranslation !== root.translation ||
        root._cachedAyah !== root.todayAyah) root.fetch()
  }

  function saveCache(date, translation, ayah) {
    // Mark the cache as current before writing, so a load event triggered by
    // the write cannot look stale and start a second fetch.
    root._cachedDate = date
    root._cachedTranslation = translation
    root._cachedAyah = ayah
    cacheFile.setText(JSON.stringify({
      date: date,
      translation: translation,
      ayah: ayah,
      surahName: root.surahName,
      surahNumber: root.surahNumber,
      ayahInSurah: root.ayahInSurah,
      text: root.verseText,
      translationName: root.translationName
    }, null, 2) + "\n")
  }

  function _applyCache(raw) {
    try {
      var data = JSON.parse(String(raw || ""))
      if (!data || typeof data !== "object") throw new Error("bad cache")
      root._cachedDate = String(data.date || "")
      root._cachedTranslation = String(data.translation || "")
      root._cachedAyah = Number(data.ayah) || 0
      if (typeof data.text === "string" && data.text !== "") {
        root.ayahNumber = Number(data.ayah) || 0
        root.surahName = References.safeLabel(data.surahName, "Quran")
        root.surahNumber = Number(data.surahNumber) || 0
        root.ayahInSurah = Number(data.ayahInSurah) || 0
        root.verseText = References.cleanText(data.text)
        root.translationName = References.safeLabel(data.translationName, "")
      }
    } catch (e) {
      root._cachedDate = ""
      root._cachedTranslation = ""
      root._cachedAyah = 0
    }
    root.refreshIfStale()
  }

  Process {
    id: ensureDirProc
    command: ["mkdir", "-p", root.stateDir]
    running: false
  }

  Process {
    id: fetchProc
    running: false
    property string requestedTranslation: ""
    property int requestedAyah: 0
    property string requestedDate: ""
    stdout: StdioCollector { id: fetchStdout; waitForEnd: true }
    stderr: StdioCollector { id: fetchStderr; waitForEnd: true }
    onExited: function(exitCode) {
      root.loading = false
      if (exitCode !== 0) {
        root.lastError = "Couldn't load today's ayah"
        Qt.callLater(root.retryIfRequestStale)
        return
      }
      var stdout = String(fetchStdout.text || "")
      if (stdout.length > 200000) {
        root.lastError = "Today's ayah response was too large"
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
        root.ayahNumber = Number(ayah.number) || fetchProc.requestedAyah
        root.surahName = References.safeLabel(ayah.surah && ayah.surah.englishName, "Quran")
        root.surahNumber = Number(ayah.surah && ayah.surah.number) || 0
        root.ayahInSurah = Number(ayah.numberInSurah) || 0
        root.verseText = text
        root.translationName = References.safeLabel(
          ayah.edition && ayah.edition.englishName,
          fetchProc.requestedTranslation)
        root.lastError = ""
        root.saveCache(fetchProc.requestedDate, fetchProc.requestedTranslation, fetchProc.requestedAyah)
      } catch (e) {
        root.lastError = String(e && e.message) === "edition"
          ? "Unknown translation edition"
          : "Couldn't parse today's ayah"
      }
      // The setting or the day may have moved on while this request was in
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
    onLoadFailed: root.fetch()
  }

  Timer {
    interval: 3600000
    repeat: true
    running: true
    onTriggered: root.refreshIfStale()
  }

  Component.onCompleted: {
    ensureDirProc.running = true
    root.syncToday()
    root._ready = true
    Qt.callLater(function() { cacheFile.reload() })
  }
}
