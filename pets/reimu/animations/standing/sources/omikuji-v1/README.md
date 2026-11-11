# omikuji native source

A pose table on the standing canvas (1254×1254) for the day's paper fortune: on the first click of the day she holds up the
hexagonal fortune box, shakes it, and shows a slip. The slip and the box carry no writing; the result is said in her balloon.

The three poses are image-model edits of the approved standing still. Only the regions that really changed inside the take
rectangles (`motion.take_rectangles_exclusive`) come from those drawings; the bow and the top of her hair, the skirt hem, legs
and shoes and every unchanged pixel are the approved still. Frames 0 and 4 and `base.png` are the approved standing bytes.
Built with Sprite Harness 0.8.0 from `build/reimu-standing-omikuji-v1`.

The maintainer approved all three poses on 2026-11-12 from review images, before installation; see `approval` in `source.json`.
