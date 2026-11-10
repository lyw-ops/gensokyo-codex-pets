# task_3 face-loop native source

Runtime source for Tier 3 since 2026-11-10: the `task_3-emote-loop-v1` loop plus face motion
(chewing: the mouth lifts and the closed happy eyes squeeze slightly, three beats per loop). 24 frames, 10 fps, 2.4 s.

The face poses are continuous warps of the approved pixels inside small measured boxes
(`motion.face_boxes_exclusive` in `source.json`); nothing was painted in and nothing outside the boxes
and emote layers changes. Unlike the emote layers this does create new pixel values inside the boxes.
Frames 0 and 23 are byte-identical to the approved base, so reduced motion and every tier switch
still show exactly the approved still. Built with Sprite Harness 0.8.0 from
`build/reimu-tier-face-loops-v1`; approved from review GIFs on 2026-11-10.
