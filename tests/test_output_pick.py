#!/usr/bin/env python3
"""Play on another output: O and the chip under the volume open a menu of PipeWire outputs.

Renders tests/qml/OutputPickScene.qml (the real Panel.qml, its real views, a fake
service) in a private Quickshell, offscreen, like test_artist_pick.py. Checks that the
menu opens on the chosen output and asks for AirPlay speakers while open, that a
speaker found meanwhile can be picked (the setting is written, the panel says so), that
the chip then names it and opens the menu by it, the notes for a speaker away, AirPlay
support missing and no sound server, and that synced lyrics wait for a late output.
"""
import testenv  # noqa: F401 - isolates HOME/XDG_*/SOLFA_* before anything else runs
import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SHELL_DIR = os.path.join(os.environ.get("OMARCHY_PATH", "/usr/share/omarchy"), "shell")
QS = shutil.which(os.environ.get("QS_TOOL", "qs"))


def render(workdir, scale="1", picker_out=None):
    cfg = os.path.join(workdir, "scene")
    ui = os.path.join(cfg, "Ui")
    os.makedirs(ui)
    # The shell's Ui module, file by file, with KeyboardPanel.qml swapped.
    shell_ui = os.path.join(SHELL_DIR, "Ui")
    for name in os.listdir(shell_ui):
        src = os.path.join(HERE, "qml", "stub", name) if name == "KeyboardPanel.qml" else os.path.join(shell_ui, name)
        os.symlink(src, os.path.join(ui, name))
    for name, target in (("Commons", os.path.join(SHELL_DIR, "Commons")),
                         ("views", os.path.join(ROOT, "views")), ("lib", os.path.join(ROOT, "lib")),
                         ("SolfaPanel.qml", os.path.join(ROOT, "Panel.qml")),
                         ("shell.qml", os.path.join(HERE, "qml", "OutputPickScene.qml"))):
        os.symlink(target, os.path.join(cfg, name))
    env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_SCALE_FACTOR=scale, XDG_RUNTIME_DIR=workdir)
    env.pop("SOLFA_PICKER_OUT", None)
    if picker_out:
        env["SOLFA_PICKER_OUT"] = picker_out
    runtime = os.environ.get("XDG_RUNTIME_DIR", "")
    display = os.environ.get("WAYLAND_DISPLAY", "")
    if runtime and display and not os.path.isabs(display):
        env["WAYLAND_DISPLAY"] = os.path.join(runtime, display)
    run = subprocess.run([QS, "-p", os.path.join(cfg, "shell.qml"), "--no-color"], env=env,
                         capture_output=True, text=True, timeout=60)
    m = re.search(r"STATE (\{.*\})", run.stdout + run.stderr)
    return {"STATE": json.loads(m.group(1)) if m else None, "log": (run.stdout + run.stderr)[-3000:]}


@unittest.skipUnless(QS and os.path.isdir(os.path.join(SHELL_DIR, "Ui")) and os.environ.get("WAYLAND_DISPLAY"),
                     "Quickshell, the Omarchy shell or a desktop session is missing")
class OutputPick(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.workdir = tempfile.mkdtemp(prefix="solfa-output-pick-")
        cls.found = render(cls.workdir, os.environ.get("SOLFA_SCENE_SCALE", "1"), os.environ.get("SOLFA_PICKER_OUT"))
        cls.state = cls.found["STATE"]

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.workdir, ignore_errors=True)

    def setUp(self):
        self.assertIsNotNone(self.state, "the scene did not render:\n" + self.found["log"])

    def test_o_opens_on_the_chosen_output_and_looks_for_speakers(self):
        self.assertEqual(self.state["chipAtRest"], {"visible": True, "text": "", "mark": "airplay"},
                         "on the default output the pill is the AirPlay / cast mark alone")
        o = self.state["open"]
        self.assertTrue(o["shown"])
        self.assertEqual(o["labels"], ["System default", "Speaker", "WH-1000XM4"])
        self.assertEqual(o["detail"], "Speaker", "the default row names the output it follows")
        self.assertEqual(o["cursor"], 0)
        self.assertEqual(o["watched"], [True])
        self.assertEqual(o["note"], "Looking for AirPlay speakers…")

    def test_a_speaker_found_while_open_can_be_picked(self):
        f = self.state["found"]
        self.assertEqual(f["labels"], ["System default", "Speaker", "WH-1000XM4", "Salon"])
        self.assertFalse(f["note"])
        self.assertEqual(f["cursor"], 3)
        p = self.state["picked"]
        self.assertFalse(p["shown"])
        self.assertEqual(p["chosen"], ["raop_sink.Sonos-F0F6.local.192.168.1.214.7000"])
        self.assertEqual(p["setting"], "raop_sink.Sonos-F0F6.local.192.168.1.214.7000")
        self.assertEqual(p["watched"], [True, False], "closing the menu stops the search")
        self.assertEqual(p["flash"], "Playing on Salon")

    def test_the_chip_names_the_speaker_and_opens_the_menu_by_it(self):
        c = self.state["chip"]
        self.assertEqual(c["text"], "Salon")
        k = c["click"]
        self.assertTrue(k["shown"])
        self.assertTrue(k["hasAnchor"])
        self.assertTrue(k["inside"], "the menu stays inside the card")
        self.assertEqual(k["chosenRow"], "Salon", "it opens on the output the sound goes to")
        self.assertEqual(c["esc"], {"shown": False, "chosen": 1, "watched": False}, "Esc closes and picks nothing")

    def test_the_notes_say_why_a_speaker_is_missing(self):
        n = self.state["notes"]
        self.assertEqual(n["away"], "Your speaker is not on the network: playing on the default output")
        self.assertIn("pipewire-zeroconf", n["missing"])
        self.assertEqual(n["none"], {"text": "No PipeWire sound server found", "labels": ["System default"], "chip": False})

    def test_synced_lyrics_wait_for_a_late_output(self):
        self.assertEqual(self.state["lyrics"], {"here": 2, "speaker": 1})


if __name__ == "__main__":
    unittest.main()
