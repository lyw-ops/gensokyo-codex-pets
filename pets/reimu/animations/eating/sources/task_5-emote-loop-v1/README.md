# task_5 emote-loop native source

This package replaces the one-frame `task_5-static-v1` hold at runtime with a 24-frame,
10 fps, 2.4 s loop. The approved `task_5` image was split losslessly into its detached
alpha components; only the emote symbols (sweat drops, hearts, sparkles) move. Reimu, the
food, the table and the tatami are a single static layer and never change.

Frames 0 and 23 are byte-identical to the approved base, so reduced motion and every tier
switch still show exactly the approved still. This is symbol motion, not an eating animation:
the mouth, hands and chopsticks do not move. Built with Sprite Harness 0.8.0 from
`build/reimu-tier-emote-loops-v2`; the motion was approved from review GIFs on 2026-11-10.
