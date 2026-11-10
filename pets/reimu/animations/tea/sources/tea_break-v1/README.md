# tea_break native source

The tea break shown after a round of work ends (2026-11-11): at the same low table as the work meals she holds a cup of tea,
sips, sets it down and picks it up again. 48 frames, 10 fps, 4.8 s; the steam puffs keep the `task_3-emote-loop-v1` motion.

The three poses are image-model edits of the approved `task_3` still. Only the blobs that really changed inside the measured
rectangle (`motion.take_rectangle_exclusive` in `source.json`) are taken, feathered 8 px; every other pixel is the approved
`task_3` still, so the head, hair, bow, table legs, tatami and the support edge are unchanged and the scale matches the work meals.
Frames 0 and 47 are byte-identical to `base.png`, so reduced motion shows exactly the rest pose.
Built with Sprite Harness 0.8.0 from `build/reimu-tea-break-v1`.

The maintainer asked for this action but has not reviewed the drawings or the motion; see `approval` in `source.json`.
