# yinyang_orbs native source

Not a pose of hers but an overlay: two yin-yang orbs that float beside her while four or more tasks run. The app draws these
frames over the `task_4` and `task_5` work tables, in the same rectangle. 49 frames, 10 fps; frames 0 to 47 are one full turn
(the orbs turn in opposite directions and bob out of phase) and frame 48 repeats frame 0, so the app loops over the first 48.

The orb is one image-model drawing, cropped to its alpha box and scaled uniformly; the Harness places, turns and moves two
copies and nothing is repainted. No orb pixel of any frame overlaps any frame of either work table
(`provenance.gates.pixels_overlapping_any_frame_of_the_work_tables` in `source.json`), so they never cover her or her emotes.
Frames 0 and 48 are byte-identical to `base.png`, so reduced motion shows the orbs still.
Built with Sprite Harness 0.8.0 from `build/reimu-work-orbs-v1`.

Installed without the maintainer's visual review (overnight, on the designer's call); see `approval` in `source.json`.
