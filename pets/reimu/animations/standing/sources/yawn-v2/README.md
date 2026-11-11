# standing yawn native source

A pose table on the standing canvas (1254×1254) for a yawn: hand rising with drowsy eyes, then hand over the mouth with closed
eyes and a small tear. The native action `react_yawn` picks the poses by index; it is not played as a loop.

The two poses are image-model edits of the approved standing still. Only the regions that really changed inside the measured
rectangles (`motion.take_rectangles_exclusive` in `source.json`: the face, and the half of the body with the raised arm) are
taken, feathered 16 px; everything else is the approved still, so the figure's scale, the other sleeve, the hem and the
shoe line are unchanged. Frames 0 and 4 and `base.png` are the approved standing bytes.
Built with Sprite Harness 0.8.0 from `build/reimu-standing-yawn-v1`.

The maintainer approved all three poses on 2026-11-11 from review GIFs, before installation; see `approval` in `source.json`.
