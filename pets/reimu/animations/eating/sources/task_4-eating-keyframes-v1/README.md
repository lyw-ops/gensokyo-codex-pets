# task_4 eating-keyframes native source

Runtime source for Tier 4 since 2026-11-11: the first loop in which the hands and the mouth really move
(the noodle strand is slurped up to the lips, then she chews with puffed cheeks while the chopsticks dip back into the bowl for more), on top of the `task_4-emote-loop-v1` symbol motion. 24 frames, 10 fps, 2.4 s.
It replaces `task_4-face-loop-v1`, whose warps of approved pixels were too slight to read at 160 px.

The two poses are image-model edits of the approved still. Only the pixels inside the measured rectangles
(`motion.keyframe_rectangles_exclusive` in `source.json`) are taken from them, feathered 8 px at the border;
everything else is the approved still, so eyes, hair, table and background cannot drift.
Frames 0 and 23 are byte-identical to the approved base, so reduced motion and every tier switch
still show exactly the approved still. Built with Sprite Harness 0.8.0 from
`build/reimu-eating-keyframes-v1`; approved from review GIFs on 2026-11-11.
