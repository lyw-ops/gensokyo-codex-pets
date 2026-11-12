# marisa_tea native source

The first guest, second version: Marisa drops in on Reimu's tea after work and gets a cup poured. Not a pose of hers but an
overlay the app draws over the tea break in the same rectangle, while the tea underneath holds its first frame. 53 frames:
1-20 she flies in from the right edge on her broom, 21-24 she lands in her seat in a puff of smoke, 25 she kneels at the table
holding out an empty cup while Reimu glances at her, 26 Reimu pours, 27 both sip, 28-31 she takes off in a puff, 32-51 she
flies off up to the right. The app holds the seated scenes for seconds (`GuestVisit` in `PetBehavior.swift`); frames 0 and
52 are byte-identical to `base.png`, the seated scene, as the loader wants.

The seated scenes are image-model edits of the approved tea still, locked to it outside what the edits redrew, so they are the
tea still pixel for pixel everywhere else; the smoke is the approved display-bridge puff. No flight frame covers Reimu's face
and no puff covers her eyes (`provenance.gates`). Built with Sprite Harness 0.8.0 from `build/reimu-guest-marisa-v2`.
Replaces `marisa_flyby-v1` (too small, and she only flew past).

Candidate. The maintainer has not reviewed the visit yet; see `approval` in `source.json`.
