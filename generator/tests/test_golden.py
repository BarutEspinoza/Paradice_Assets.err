# © 2026 Byleem Codex.
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))

from generator.tests import make_golden                   # noqa: E402


def _tree(root):
    out = {}
    for d, _, fs in os.walk(root):
        for fn in fs:
            p = os.path.join(d, fn)
            with open(p, "rb") as f:
                out[os.path.relpath(p, root)] = f.read()
    return out


class TestGolden(unittest.TestCase):
    def test_pcg32_reference_vector(self):
        from generator.archetypes import PCG32
        r = PCG32(42, 54)
        self.assertEqual([r.next_u32() for _ in range(6)],
                         [0xa15c02b7, 0x7b47f409, 0xba1d3330, 0x83d2f293, 0xbfa4784b, 0xcbed606e])

    def test_golden_reproduces(self):
        with tempfile.TemporaryDirectory() as d:
            dest = os.path.join(d, "g")
            make_golden.generate(dest)
            new, old = _tree(dest), _tree(make_golden.GOLDEN)
            self.assertEqual(sorted(new), sorted(old))
            for k in old:
                self.assertEqual(new[k], old[k], f"golden distinto: {k}")


if __name__ == "__main__":
    unittest.main()
