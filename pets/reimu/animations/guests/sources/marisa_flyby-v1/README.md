# marisa_flyby native source

The first guest. Not a pose of hers but an overlay: Marisa flies past on her broom while Reimu has her break after work.
The app draws these frames over the tea break (or its seasonal form) in the same rectangle. 43 frames, 10 fps: frames 1 to
41 are the visit (she glides in from the right edge, hovers beside the top of the scene and waves, then leaves past
the upper left) and are played once; frames 0 and 42 are byte-identical to `base.png`, the hovering hold pose, which is
only there because the loader wants a package that starts and ends on its base.

Two image-model drawings (flying, and waving made by editing the first, then locked to it outside the arm and face), cropped
and scaled uniformly; the Harness places and moves them and nothing is repainted. While she hovers no Marisa pixel covers
Reimu's face (`provenance.gates.max_face_px_covered_while_hovering`). Built with Sprite Harness 0.8.0 from
`build/reimu-guest-marisa-v1`.

Candidate. The maintainer has not reviewed the fly-by yet; see `approval` in `source.json`.
