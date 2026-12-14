import unittest
from integrate_lotus026 import adapt_swift,adapt_make,SWIFT_FILES

class TestAdapter(unittest.TestCase):
    def test_swift(self):
        src='''    private func installMenu(){
        item.target=self;menu.addItem(item)
    }
    @objc private func showConfiguration(){
    }
'''
        out=adapt_swift(src)
        self.assertIn('Graphics Studio — SAGA',out)
        self.assertIn('SagaPreferencesDialog.run(defaults:defaults,capabilities:.currentLotus)',out)
        self.assertIn('if resume {togglePause()}',out)
        self.assertIn('if !closing && resume && paused {togglePause()}',out)
        self.assertIn('@objc private func showConfiguration(){',out)
        with self.assertRaises(ValueError):adapt_swift(src+src)
        with self.assertRaises(ValueError):adapt_swift('')
    def test_make(self):
        src='''$(BUILD)/InteractivePreview: preview/InteractivePreview.swift preview/HostPCMOutput.swift foo.o
\t$(SWIFTC) -import-objc-header preview/PreviewBridge.h $< preview/HostPCMOutput.swift foo.o -o $@
$(BUILD)/InteractivePreviewHybrid: preview/InteractivePreview.swift preview/HostPCMOutput.swift foo.o
\t$(SWIFTC) -D LOTUS_HYBRID_PREVIEW -import-objc-header preview/PreviewBridge.h $< preview/HostPCMOutput.swift foo.o -o $@
'''
        out=adapt_make(src)
        for f in SWIFT_FILES:self.assertEqual(out.count(f),4)
        self.assertEqual(out.replace(' '+' '.join(SWIFT_FILES),''),src)
        with self.assertRaises(ValueError):adapt_make(src.splitlines()[0])

if __name__=='__main__':unittest.main()
