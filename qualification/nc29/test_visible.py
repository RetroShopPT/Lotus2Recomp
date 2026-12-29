"""Verify the unlock gate and single-run policy without opening an app."""
import hashlib
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import visible


class WatchTests(unittest.TestCase):
    def setUp(self):
        temp=tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root=Path(temp.name)
        self.disk=self.root/"fixture"
        self.disk.touch()
        files={}
        for version in ("28","29"):
            exe=self.root/("pkg"+version)/"Ultimate Lotus 2 Faithful.app/Contents/MacOS/InteractivePreview"
            exe.parent.mkdir(parents=True)
            exe.write_bytes(version.encode())
            files[version]=hashlib.sha256(exe.read_bytes()).hexdigest()
        (self.root/"packages.json").write_text(json.dumps(files))
        self.state=lambda:json.loads((self.root/"visible.json").read_text())

    def exercise(self, availability, exitcode=0):
        launches=[]
        def launch(args,**kwargs):
            if args[0]=="/usr/bin/codesign":
                return SimpleNamespace(returncode=0)
            launches.append(args[2])
            if exitcode in (0,8):
                kwargs["stdout"].write(b"STAGE_RESULT ok\n")
            return SimpleNamespace(returncode=exitcode)
        with patch.object(visible,"available",side_effect=availability), \
                patch.object(visible.time,"sleep"),patch.object(visible.subprocess,"run",launch), \
                patch.object(visible,"windowed",side_effect=lambda log,v:dict(version=v,flow_ms={})):
            visible.run(self.root,self.disk,False)
        return launches

    def test_preflight(self):
        samples="CPU usage: 97% user, 2% sys, 1% idle\nCPU usage: 32% user, 8% sys, 60% idle\n"
        with patch.object(visible.subprocess,"check_output",return_value=samples):
            self.assertEqual(visible.idle_percent(),60)
        with patch.object(visible.subprocess,"check_output",return_value="CPU usage: 89% idle"):
            with self.assertRaises(ValueError):
                visible.idle_percent()

    def test_headroom_and_lock_during_sampling(self):
        with patch.object(visible,"available",side_effect=[True,True,False,True,True]), \
                patch.object(visible,"idle_percent",side_effect=[29,80,30]):
            self.assertFalse(visible.can_start(30))
            self.assertFalse(visible.can_start(30))
            self.assertTrue(visible.can_start(30))

    def test_locked_or_brief_unlock(self):
        self.assertEqual(self.exercise([False]),[])
        self.assertEqual(self.exercise([True,False]),[])
        self.assertEqual(self.state()["state"],"waiting")

    def test_relock_and_resume_without_duplication(self):
        self.assertEqual(len(self.exercise([True,True,False])),1)
        self.assertEqual(self.state()["version"],"29")
        self.assertEqual(len(self.exercise([True,True],8)),1)
        self.assertEqual(self.state()["state"],"finished")
        self.assertEqual(self.state()["results"]["29"]["exit"],8)
        self.assertEqual(self.exercise([]),[])

    def test_closed(self):
        self.assertEqual(len(self.exercise([True,True],1)),1)
        self.assertEqual(self.state()["state"],"stopped")
        self.assertEqual(self.exercise([]),[])

    def test_modified_binary(self):
        (self.root/"packages.json").write_text('{"28":"wrong"}')
        with self.assertRaises(RuntimeError):
            self.exercise([True,True])
        self.assertEqual(self.state()["state"],"error")


if __name__=="__main__":
    unittest.main()
