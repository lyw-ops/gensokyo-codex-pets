# sake_break native source

The evening drink after a round of work (from seven until midnight, in any month): at the tea break's table the teapot gives way to a white sake flask and a second red cup, and she drinks from a wide red lacquer sake cup. When a round ends in those hours
the app picks this break by chance before the season's own break and the plain tea. 48 frames, 10 fps, 4.8 s; the puffs keep the `task_3-emote-loop-v1` motion.

The three poses are image-model edits of the tea break's rest pose (`tea_break-v1/base.png`). Only the blobs that really
changed inside the measured rectangle (`motion.take_rectangle_exclusive` in `source.json`) are taken, feathered 8 px; every
other pixel is the tea rest pose, so her head, hair, bow, the table legs and the tatami are unchanged and the scale and
placement match the tea break. Frames 0 and 47 are byte-identical to `base.png`, so reduced motion shows exactly the rest pose.
Built with Sprite Harness 0.8.0 from `build/reimu-seasonal-breaks-v1/sake`.

The maintainer approved the three poses on 2026-11-12 from review images, before installation; see `approval` in `source.json`.
