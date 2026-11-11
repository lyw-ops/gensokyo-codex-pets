# sweep native source

A pose table on the standing canvas (1254×1254) for sweeping the grounds: she holds a bamboo broom with both hands and sweeps
it from one side to the other. The native action `idle_sweep` alternates the two poses.

The two poses are image-model edits of the approved standing still. Only the regions that really changed inside the measured
rectangle (`motion.take_rectangles_exclusive` in `source.json`: everything below her neck) are taken, feathered 16 px;
the head, hair and bow are the approved still. Frames 0 and 3 and `base.png` are the approved standing bytes.
Built with Sprite Harness 0.8.0 from `build/reimu-standing-sweep-v1`.

The maintainer asked for the action and approved it on 2026-11-11 from the review GIF, before installation; see `approval` in `source.json`.
