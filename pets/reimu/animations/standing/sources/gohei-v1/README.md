# gohei native source

A pose table on the standing canvas (1254×1254) for the fourth quick click on her standing pose: she draws her gohei with a
cross frown, then raises it beside her head and scolds. The native action `react_gohei` picks the poses by index.

The two poses are image-model edits of the approved standing still. Only the regions that really changed inside the measured
rectangles (`motion.take_rectangles_exclusive` in `source.json`) are taken, feathered 16 px; everything else is the
approved still. Frames 0 and 3 and `base.png` are the approved standing bytes.
Built with Sprite Harness 0.8.0 from `build/reimu-standing-gohei-v1`.

The maintainer asked for the action and approved it on 2026-11-11 from the review GIF, before installation; see `approval` in `source.json`.
