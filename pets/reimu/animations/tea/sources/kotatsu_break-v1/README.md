# kotatsu_break native source

The winter form of the break after a round of work (December to February): the tea break's table becomes a kotatsu with a
deep blue dotted quilt, a basket of mandarin oranges stands on it, and she eats a peeled one. 48 frames, 10 fps, 4.8 s;
the puffs keep the `task_3-emote-loop-v1` motion.

The three poses are image-model edits of the tea break's rest pose (`tea_break-v1/base.png`). Only the blobs that really
changed inside the measured rectangle (`motion.take_rectangle_exclusive` in `source.json`) are taken, feathered 8 px; every
other pixel is the tea rest pose, so her head, hair and bow are unchanged and the scale and placement match the tea break.
The quilt and the mat are redrawn, so the mat is a few pixels wider than in the tea break.
Frames 0 and 47 are byte-identical to `base.png`, so reduced motion shows exactly the rest pose.
Built with Sprite Harness 0.8.0 from `build/reimu-kotatsu-v1`.

The maintainer approved the three poses on 2026-11-11 from review GIFs, before installation; see `approval` in `source.json`.
