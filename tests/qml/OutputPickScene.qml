import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Ui
import "lib/Model.js" as Model

// The real Panel.qml and a fake service with PipeWire outputs (test_output_pick.py):
// O opens "Play on" on the chosen output and looks for AirPlay speakers while it is
// open; a speaker found meanwhile shows up; Enter picks one (the setting is written,
// the panel says so); the chip under the volume names the output then, and a click on
// it opens the same menu by it; Esc closes; the notes say why a speaker is missing;
// the synced lyrics wait for an output that plays late. Every step is read back from
// the live items and logged as one "STATE {...}" line; SOLFA_PICKER_OUT gets the menu.
ShellRoot {
  id: scene

  readonly property var speaker: ({ name: "alsa_output.pci.HiFi__Speaker__sink", key: "alsa_output.pci.HiFi__Speaker__sink", label: "Speaker", kind: "local" })
  readonly property var headphones: ({ name: "bluez_output.AA_BB.1", key: "bluez_output.AA_BB.1", label: "WH-1000XM4", kind: "bluetooth" })
  readonly property var salon: ({ name: "raop_sink.Sonos-F0F6.local.192.168.1.214.7000", key: "raop_sink.Sonos-F0F6.local", label: "Salon", kind: "airplay" })

  QtObject {
    id: fakeSvc
    property bool bridgeUp: true
    property bool ready: true
    property bool signingIn: false
    property bool gated: false
    property bool closed: false
    property bool signedIn: true
    property bool premium: false
    property bool hasTrack: true
    property bool isPlaying: true
    property bool isAd: false
    property bool adSkippable: false
    property real adDuration: 0
    property real adPosition: 0
    property real adLeft: 0
    property bool panelOpen: false
    property string lastError: ""
    property var engine: ({ status: "ready", error: "", signedIn: true, host: "music.youtube.com", wantRunning: true })
    property var account: ({ signedIn: true, host: "music.youtube.com" })
    property var player: ({ videoId: "ZZZZZZZZZZZ", title: "One", artists: [{ name: "The Examples" }], playing: true, volume: 70, duration: 180,
                            position: 42, ad: false, playlistId: "", setVideoId: "", index: 0, canNext: true })
    property string videoId: player.videoId
    property string title: "One"
    property string artist: "The Examples"
    property string album: ""
    property string thumb: ""
    property real duration: 180
    property real position: 42
    property int volume: 70
    property bool muted: false
    property string repeatMode: "NONE"
    property string like: "INDIFFERENT"
    property int fastClockUsers: 0
    property string engineLine: "Playing"
    property string sleepMode: "off"
    property var settings: ({ audioOutput: "" })
    function setting(name, fallback) {
      var v = settings ? settings[name] : undefined
      return v === undefined || v === null ? fallback : v
    }
    function saveSetting(key, value) { var n = Object.assign({}, settings); n[key] = value; settings = n }
    // The bridge's audio state, as Service.qml holds it, and what Service.qml works out of it.
    property var audio: ({ available: true, outputs: [scene.speaker, scene.headphones], chosen: "", found: true,
                           current: scene.speaker.name, default: scene.speaker.name, latencyMs: 0, airplay: "searching" })
    readonly property int outputLatencyMs: Number(audio.latencyMs) || 0
    readonly property var otherOutput: {
      if (!audio.available || !audio.current || audio.current === audio.default) return null
      for (var i = 0; i < audio.outputs.length; i++) if (audio.outputs[i].name === audio.current) return audio.outputs[i]
      return null
    }
    property var watched: []
    property var chosen: []
    function watchOutputs(open) { watched = watched.concat([open]) }
    function chooseOutput(name) { chosen = chosen.concat([name]); saveSetting("audioOutput", name) }
    property var log: []
    function request(op, args, cb) {
      log.push({ op: op, args: args })
      var reply = { ok: false, error: "not-found" }
      if (op === "queue") reply = { ok: true, data: { items: [], automix: [], index: 0, version: 1 } }
      else if (op === "lyrics") reply = { ok: true, data: { kind: "timed", lines: [{ t: 0, text: "first" }, { t: 40000, text: "heard on the speaker" }, { t: 42000, text: "sent to it" }, { t: 44000, text: "last" }] } }
      if (cb) cb(reply)
      return 0
    }
    function report(code) {}
    function startEngine() {}
    function togglePlaying() {}
    function next() {}
    function previous() {}
    function seek(s) {}
    function seekBy(d) {}
    function setVolume(v) {}
    function nudgeVolume(s) {}
    function toggleMute() {}
    function toggleLike() {}
    function dislike() {}
    function cycleRepeat() {}
    function shuffle() {}
    function signIn() {}
    function showWindow() {}
    function hideWindow() {}
    function playItem(item, cb) {}
    function radioFor(item) {}
    function enqueue(item, next, cb) {}
  }

  FloatingWindow {
    id: win
    implicitWidth: 640
    implicitHeight: 1000
    visible: true
    color: "transparent"

    Item {
      id: stage
      anchors.fill: parent
      SolfaPanel {
        id: panel
        svc: fakeSvc
      }
    }

    TestCase { id: tc; name: "output-pick"; when: false }

    function find(item, name) {
      if (item.objectName === name) return item
      for (var i = 0; i < item.children.length; i++) {
        var f = find(item.children[i], name)
        if (f) return f
      }
      return null
    }
    function findAny(item, test) {
      for (var i = 0; i < item.children.length; i++) {
        var c = item.children[i]
        if (test(c)) return c
        var f = win.findAny(c, test)
        if (f) return f
      }
      return null
    }
    function key(k, t) { var e = { key: k, text: t, modifiers: 0, accepted: false }; panel.onKey(e); return e.accepted }
    Timer { id: settle; interval: 250; property var pending: null
      onTriggered: { var fn = settle.pending; settle.pending = null; if (fn) fn() } }
    function after(cb) { settle.pending = cb; settle.restart() }
    function seq(steps) {
      var i = 0
      var next = function () { if (i < steps.length) { var f = steps[i++]; f(function () { win.after(next) }) } }
      next()
    }
    function labels(p) { return p.rows.map(function (r) { return r.label }) }
    function grab(path, cb) { if (path) win.find(stage, "panelCard").grabToImage(function (r) { r.saveToFile(path); cb() }); else cb() }
    function chipText(chip) { var t = win.findAny(chip, function (c) { return typeof c.text === "string" && c.visible }); return t ? t.text : "" }

    Timer {
      interval: 300
      running: true
      onTriggered: {
        panel.open()
        win.after(function () {
          var st = {}
          var picker = win.find(stage, "outputPicker")
          var chip = win.find(stage, "outputChip")
          win.seq([
            // O: the menu, on "System default" (nothing chosen yet), looking for AirPlay speakers.
            function (done) {
              st.chipAtRest = { visible: chip.visible, text: win.chipText(chip), mark: win.find(stage, "outputMark").name }
              win.key(0, "O")
              st.open = { shown: picker.shown, labels: win.labels(picker), cursor: picker.cursor, watched: fakeSvc.watched.slice(),
                          note: win.find(stage, "outputPickerNote").text, detail: picker.rows[0].detail }
              done()
            },
            // The Sonos turns up while it is open: Down to it, Enter.
            function (done) {
              fakeSvc.audio = Object.assign({}, fakeSvc.audio, { outputs: [scene.speaker, scene.headphones, scene.salon], airplay: "on" })
              win.after(function () {
                st.found = { labels: win.labels(picker), note: win.find(stage, "outputPickerNote").visible }
                win.key(Qt.Key_Down, ""); win.key(Qt.Key_Down, ""); win.key(Qt.Key_Down, "")
                st.found.cursor = picker.cursor
                win.key(Qt.Key_Return, "")
                st.picked = { shown: picker.shown, chosen: fakeSvc.chosen.slice(), setting: fakeSvc.setting("audioOutput", "?"),
                              watched: fakeSvc.watched.slice(), flash: panel.flash }
                done()
              })
            },
            // The bridge moved the sound: the chip names the speaker; a click on it opens the menu by it, on the Sonos.
            function (done) {
              fakeSvc.audio = Object.assign({}, fakeSvc.audio, { chosen: scene.salon.key, current: scene.salon.name, latencyMs: 1750 })
              win.after(function () {
                st.chip = { text: win.chipText(chip) }
                tc.mouseClick(chip, chip.width / 2, chip.height / 2)
                var box = win.find(stage, "outputPickerBox")
                var bp = box.mapToItem(stage, 0, 0)
                st.chip.click = { shown: picker.shown, hasAnchor: picker.hasAnchor, cursor: picker.cursor, chosenRow: picker.rows[picker.cursor].label,
                                  inside: bp.x >= 0 && bp.x + box.width <= stage.width && bp.y >= 0 && bp.y + box.height <= stage.height }
                win.grab(Quickshell.env("SOLFA_PICKER_OUT"), function () {
                  win.key(Qt.Key_Escape, "")
                  st.chip.esc = { shown: picker.shown, chosen: fakeSvc.chosen.length, watched: fakeSvc.watched.slice(-1)[0] }
                  done()
                })
              })
            },
            // The notes: speaker away, AirPlay support missing, no sound server.
            function (done) {
              var note = win.find(stage, "outputPickerNote")
              win.key(0, "O")
              fakeSvc.audio = Object.assign({}, fakeSvc.audio, { outputs: [scene.speaker], found: false, current: scene.speaker.name, latencyMs: 0 })
              st.notes = { away: note.text }
              fakeSvc.audio = Object.assign({}, fakeSvc.audio, { found: true, chosen: "", airplay: "missing" })
              st.notes.missing = note.text
              fakeSvc.audio = { available: false, outputs: [], chosen: "", found: true, current: "", default: "", latencyMs: 0, airplay: "off" }
              st.notes.none = { text: note.text, labels: win.labels(picker), chip: chip.visible }
              win.key(Qt.Key_Escape, "")
              done()
            },
            // Lyrics: the line sent at 42 s is heard 1.75 s later on the speaker.
            function (done) {
              panel.showTab("lyrics")
              win.after(function () {
                var lyr = win.findAny(stage, function (c) { return c.hasOwnProperty("forVideo") && c.hasOwnProperty("timed") })
                st.lyrics = { here: lyr.line }
                fakeSvc.audio = Object.assign({}, fakeSvc.audio, { available: true, latencyMs: 1750 })
                st.lyrics.speaker = lyr.line
                console.log("STATE " + JSON.stringify(st))
                Qt.quit()
                done()
              })
            }
          ])
        })
      }
    }
  }
}
