# task_2 eating-keyframes native source

Runtime source for Tier 2 since 2026-11-11: the first loop in which the hands and the mouth really move
(both hands lift the rice ball over her mouth (bite), then bring it back with a bite missing while she chews with a puffed cheek). 16 frames, 10 fps, 1.6 s.
It replaces `task_2-chew-v9`, a closed-mouth cheek chew with static hands.

The two poses are image-model edits of the approved still. Only the pixels inside the measured rectangles
(`motion.keyframe_rectangles_exclusive` in `source.json`) are taken from them, feathered 8 px at the border;
everything else is the approved still, so eyes, hair, table and background cannot drift.
Frames 0 and 15 are byte-identical to the approved base, so reduced motion and every tier switch
still show exactly the approved still. Built with Sprite Harness 0.8.0 from
`build/reimu-eating-keyframes-v1`; approved from review GIFs on 2026-11-11.
