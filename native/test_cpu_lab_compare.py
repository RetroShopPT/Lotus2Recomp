"""Synthetic CPU Lab fixture; does not require game content."""
import unittest
from cpu_lab_compare import Mmio, analyze, parse_line


class CpuLabTraceTest(unittest.TestCase):
    def test_old_and_new_formats(self):
        legacy = parse_line("MMIO 413 58616282 096 1 0002")
        tagged = parse_line("MMIO 413 58616282 096 1 0002 pc=001234 sr=2700 irq=3 step=42")
        self.assertEqual(legacy.semantic, tagged.semantic)
        self.assertEqual(tagged.pc, 0x1234)
        self.assertEqual(tagged.sr, 0x2700)
        self.assertEqual(tagged.irq, 3)
        self.assertEqual(tagged.step, 42)
        self.assertIsNone(parse_line("IRQ 413 58616282 3"))

    def test_missing_and_invalid_tags(self):
        with self.assertRaises(ValueError):
            parse_line("MMIO 0 1 096 1 0002 pc=12 sr=20 irq=3")
        with self.assertRaises(ValueError):
            parse_line("MMIO 0 1 096 2 0002")
        with self.assertRaises(ValueError):
            parse_line("MMIO 0 1 201 1 0002")

    def test_insert_and_aligned_cycles(self):
        def e(reg, tick):
            return Mmio(413, tick, reg, 1, 0)
        a = [e(0x9c, 100), e(0x96, 130), e(0xa6, 150)]
        b = [e(0x9c, 90), e(0xa6, 140)]
        result = analyze(a, b)
        self.assertEqual(result["common_ordered"], 2)
        self.assertEqual(result["only_a"], 1)
        self.assertEqual(result["only_b"], 0)
        self.assertEqual(result["first"], ("delete", 1, 2, 1, 1))
        self.assertEqual(result["matched_tick_delta_range"], (10, 10))


if __name__ == "__main__":
    unittest.main()
