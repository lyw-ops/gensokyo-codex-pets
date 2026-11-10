# task_5 face-loop native source

Runtime source for Tier 5 since 2026-11-10: the `task_5-emote-loop-v1` loop plus face motion
(laughing: the jaw rises and the open mouth closes by up to 38 %, three beats per loop). 24 frames, 10 fps, 2.4 s.

The face poses are continuous warps of the approved pixels inside small measured boxes
(`motion.face_boxes_exclusive` in `source.json`); nothing was painted in and nothing outside the boxes
and emote layers changes. Unlike the emote layers this does create new pixel values inside the boxes.
Frames 0 and 23 are byte-identical to the approved base, so reduced motion and every tier switch
still show exactly the approved still. Built with Sprite Harness 0.8.0 from
`build/reimu-tier-face-loops-v1`; approved from review GIFs on 2026-11-10.
