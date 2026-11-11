# failure droop native source

A pose table on the standing canvas (1254×1254) for the moment the observed work fails: her head tips forward and sinks, then
hangs lower with closed eyes, a small breath puff and a wilted bow. The native shell shows it once per failure by picking
the poses by index; it is not played as a loop.

The two poses are image-model edits of the approved standing still. Only the regions that really changed inside the measured
rectangle (`motion.take_rectangles_exclusive` in `source.json`: the whole head with bow, hair and hair tubes) are taken,
feathered 16 px; everything else is the approved still, so the figure's scale, both sleeves, the dress, the hem and
the shoe line are unchanged. Frames 0 and 3 and `base.png` are the approved standing bytes.
Built with Sprite Harness 0.8.0 from `build/reimu-standing-droop-v1`.

The maintainer asked for the action and approved it on 2026-11-11 from the review GIF, before installation; see `approval` in
`source.json`.
