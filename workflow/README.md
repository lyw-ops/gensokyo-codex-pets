# Gensokyo Codex Pets progress

This directory is the generated project view. The canonical task source is
[`tasks.json`](tasks.json); the lifecycle and evidence rules are those of the Sprite Harness
workflow ([`docs/workflow.md`](https://github.com/lyw-ops/Spirite-harness/blob/3a21a15db4ece60623a63727e14567059af0a9a2/docs/workflow.md)), and [`update.py`](update.py) is a copy of
that repository's generator. Do not hand-edit generated blocks, [`STATUS.md`](STATUS.md), or
[`TREE.mmd`](TREE.mmd).

Use `python3 workflow/update.py` while editing. Before publication, stage the
intended canonical inputs, run `python3 workflow/update.py --index`, stage the
generated views, and finish with `python3 workflow/update.py --index --check`.
That keeps unrelated unstaged work out of the published status view.

Symbols and text are both present: `✓` complete, `◐` active, `!` blocked. Color
is supplementary and never the only status signal.

The tasks were kept in the Sprite Harness repository until 2026-11-11 and were moved here with
their decision records ([`docs/decisions/`](../docs/decisions/)).

## Current summary

<!-- BEGIN GENERATED SUMMARY -->
**2 blocked** · **34 complete** · **9 consumer integration** · **2 implementation** · **8 visual review**
<!-- END GENERATED SUMMARY -->

## Task register

<!-- BEGIN GENERATED TASKS -->
| Task | Derived stage | Next unsatisfied required gate |
| --- | --- | --- |
| [`REIMU-ACTIONS-001`](STATUS.md#reimu-actions-001) | **implementation** | implementation |
| [`REIMU-CHANCE-TABLE-001`](STATUS.md#reimu-chance-table-001) | **visual review** | visual review |
| [`REIMU-CUTER-STANDING-INTAKE-001`](STATUS.md#reimu-cuter-standing-intake-001) | **blocked** | blocked |
| [`REIMU-DIALOGUE-ACTIONS-001`](STATUS.md#reimu-dialogue-actions-001) | **complete** | — |
| [`REIMU-DOT-INBOX-001`](STATUS.md#reimu-dot-inbox-001) | **consumer integration** | consumer integration |
| [`REIMU-EATING-KEYFRAMES-INTAKE-001`](STATUS.md#reimu-eating-keyframes-intake-001) | **complete** | — |
| [`REIMU-EATING-KEYFRAMES-RUNTIME-001`](STATUS.md#reimu-eating-keyframes-runtime-001) | **complete** | — |
| [`REIMU-EVENING-SAKE-001`](STATUS.md#reimu-evening-sake-001) | **consumer integration** | consumer integration |
| [`REIMU-EXECUTION-001`](STATUS.md#reimu-execution-001) | **consumer integration** | consumer integration |
| [`REIMU-FAILURE-DROOP-001`](STATUS.md#reimu-failure-droop-001) | **complete** | — |
| [`REIMU-GOHEI-FLOAT-SWEEP-001`](STATUS.md#reimu-gohei-float-sweep-001) | **complete** | — |
| [`REIMU-GUEST-MARISA-001`](STATUS.md#reimu-guest-marisa-001) | **visual review** | visual review |
| [`REIMU-GUEST-SWITCH-001`](STATUS.md#reimu-guest-switch-001) | **visual review** | visual review |
| [`REIMU-GUEST-TEA-001`](STATUS.md#reimu-guest-tea-001) | **consumer integration** | consumer integration |
| [`REIMU-INBETWEENS-BREATH-001`](STATUS.md#reimu-inbetweens-breath-001) | **complete** | — |
| [`REIMU-KOTATSU-001`](STATUS.md#reimu-kotatsu-001) | **complete** | — |
| [`REIMU-LINE-REVIEW-2-001`](STATUS.md#reimu-line-review-2-001) | **visual review** | visual review |
| [`REIMU-MACOPS-001`](STATUS.md#reimu-macops-001) | **complete** | — |
| [`REIMU-MACOPS-OPEN-001`](STATUS.md#reimu-macops-open-001) | **consumer integration** | consumer integration |
| [`REIMU-MANGA-BALLOONS-001`](STATUS.md#reimu-manga-balloons-001) | **complete** | — |
| [`REIMU-NIGHT-SLEEP-001`](STATUS.md#reimu-night-sleep-001) | **complete** | — |
| [`REIMU-OMIKUJI-001`](STATUS.md#reimu-omikuji-001) | **consumer integration** | consumer integration |
| [`REIMU-PENDING-CONVERSATIONS-001`](STATUS.md#reimu-pending-conversations-001) | **complete** | — |
| [`REIMU-POOF-BRIDGE-001`](STATUS.md#reimu-poof-bridge-001) | **complete** | — |
| [`REIMU-PROPS-OFFERING-BOX-INTAKE-001`](STATUS.md#reimu-props-offering-box-intake-001) | **blocked** | blocked |
| [`REIMU-REBATTLE-FLIGHT-001`](STATUS.md#reimu-rebattle-flight-001) | **consumer integration** | consumer integration |
| [`REIMU-SCENE-REACTIONS-001`](STATUS.md#reimu-scene-reactions-001) | **complete** | — |
| [`REIMU-SEASONAL-BREAKS-001`](STATUS.md#reimu-seasonal-breaks-001) | **consumer integration** | consumer integration |
| [`REIMU-SELF-FORTUNE-001`](STATUS.md#reimu-self-fortune-001) | **visual review** | visual review |
| [`REIMU-SHORT-MENU-001`](STATUS.md#reimu-short-menu-001) | **complete** | — |
| [`REIMU-SILENT-SESSION-001`](STATUS.md#reimu-silent-session-001) | **complete** | — |
| [`REIMU-SIT-BRIDGE-001`](STATUS.md#reimu-sit-bridge-001) | **complete** | — |
| [`REIMU-SKYDIVE-ERRAND-001`](STATUS.md#reimu-skydive-errand-001) | **visual review** | visual review |
| [`REIMU-SLIM-FRAMES-001`](STATUS.md#reimu-slim-frames-001) | **complete** | — |
| [`REIMU-STANDING-YAWN-001`](STATUS.md#reimu-standing-yawn-001) | **complete** | — |
| [`REIMU-STRETCH-NAG-OCCASIONS-001`](STATUS.md#reimu-stretch-nag-occasions-001) | **complete** | — |
| [`REIMU-TALLY-DELIGHT-001`](STATUS.md#reimu-tally-delight-001) | **complete** | — |
| [`REIMU-TEA-BREAK-001`](STATUS.md#reimu-tea-break-001) | **complete** | — |
| [`REIMU-TIER-EMOTE-LOOPS-INTAKE-001`](STATUS.md#reimu-tier-emote-loops-intake-001) | **complete** | — |
| [`REIMU-TIER-EMOTE-LOOPS-RUNTIME-001`](STATUS.md#reimu-tier-emote-loops-runtime-001) | **complete** | — |
| [`REIMU-TIER-FACE-LOOPS-INTAKE-001`](STATUS.md#reimu-tier-face-loops-intake-001) | **complete** | — |
| [`REIMU-TIER-FACE-LOOPS-RUNTIME-001`](STATUS.md#reimu-tier-face-loops-runtime-001) | **complete** | — |
| [`REIMU-TIER1-INTAKE-001`](STATUS.md#reimu-tier1-intake-001) | **complete** | — |
| [`REIMU-TIER1-RUNTIME-001`](STATUS.md#reimu-tier1-runtime-001) | **complete** | — |
| [`REIMU-TIER2-RUNTIME-001`](STATUS.md#reimu-tier2-runtime-001) | **complete** | — |
| [`REIMU-TIER3-RUNTIME-001`](STATUS.md#reimu-tier3-runtime-001) | **complete** | — |
| [`REIMU-TIER4-INTAKE-001`](STATUS.md#reimu-tier4-intake-001) | **complete** | — |
| [`REIMU-TIER4-RUNTIME-001`](STATUS.md#reimu-tier4-runtime-001) | **complete** | — |
| [`REIMU-TIER5-INTAKE-001`](STATUS.md#reimu-tier5-intake-001) | **complete** | — |
| [`REIMU-TIER5-RUNTIME-001`](STATUS.md#reimu-tier5-runtime-001) | **complete** | — |
| [`REIMU-WAITING-SLOUCH-001`](STATUS.md#reimu-waiting-slouch-001) | **visual review** | visual review |
| [`REIMU-WORK-INTERLUDES-001`](STATUS.md#reimu-work-interludes-001) | **complete** | — |
| [`REIMU-WORK-START-VARIETY-001`](STATUS.md#reimu-work-start-variety-001) | **visual review** | visual review |
| [`REIMU-WORK-TRANSITIONS-001`](STATUS.md#reimu-work-transitions-001) | **implementation** | implementation |
| [`REIMU-YINYANG-ORBS-001`](STATUS.md#reimu-yinyang-orbs-001) | **consumer integration** | consumer integration |
<!-- END GENERATED TASKS -->

## Dependency view

Arrows point from a prerequisite to the task that depends on it. A dependency
edge does not claim that either endpoint passed its technical or visual gates.

<!-- BEGIN GENERATED TREE -->
```mermaid
flowchart LR
    N_REIMU_ACTIONS_001["◐ REIMU-ACTIONS-001<br/>Produce the six-tier work-eating, idle onigiri, and grabbed-drag action set<br/>stage: implementation"]
    N_REIMU_CHANCE_TABLE_001["◐ REIMU-CHANCE-TABLE-001<br/>One table for every chance, the day's fortune leaning on the pleasant surprises, and a sleepy stand-up<br/>stage: visual review"]
    N_REIMU_CUTER_STANDING_INTAKE_001["! REIMU-CUTER-STANDING-INTAKE-001<br/>Prepare a cuter, more chibi standing figure<br/>stage: blocked"]
    N_REIMU_DIALOGUE_ACTIONS_001["✓ REIMU-DIALOGUE-ACTIONS-001<br/>Event remarks, a deeper click ladder and eyelid beats from Reimu's persona<br/>stage: complete"]
    N_REIMU_DOT_INBOX_001["◐ REIMU-DOT-INBOX-001<br/>Reimu relays messages that Dot leaves in a local inbox<br/>stage: consumer integration"]
    N_REIMU_EATING_KEYFRAMES_INTAKE_001["✓ REIMU-EATING-KEYFRAMES-INTAKE-001<br/>Author hand and mouth eating keyframes for the work tiers<br/>stage: complete"]
    N_REIMU_EATING_KEYFRAMES_RUNTIME_001["✓ REIMU-EATING-KEYFRAMES-RUNTIME-001<br/>Play the eating keyframe loops in the native pet (all five work tiers)<br/>stage: complete"]
    N_REIMU_EVENING_SAKE_001["◐ REIMU-EVENING-SAKE-001<br/>An evening drink of sake as a break after work, and interruptions counted as setbacks for the talismans<br/>stage: consumer integration"]
    N_REIMU_EXECUTION_001["◐ REIMU-EXECUTION-001<br/>The Fantasy Seal now and then on the fourth quick click of her standing pose<br/>stage: consumer integration"]
    N_REIMU_FAILURE_DROOP_001["✓ REIMU-FAILURE-DROOP-001<br/>Hanging her head and sighing once when the observed work fails<br/>stage: complete"]
    N_REIMU_GOHEI_FLOAT_SWEEP_001["✓ REIMU-GOHEI-FLOAT-SWEEP-001<br/>Gohei on the fourth standing click, floating while dragged, sweeping; and the Codex review of every line<br/>stage: complete"]
    N_REIMU_GUEST_MARISA_001["◐ REIMU-GUEST-MARISA-001<br/>The first guest: Marisa flies past the break after work<br/>stage: visual review"]
    N_REIMU_GUEST_SWITCH_001["◐ REIMU-GUEST-SWITCH-001<br/>Menu switches for the guest and the yin-yang orbs, and a line saying Marisa came today<br/>stage: visual review"]
    N_REIMU_GUEST_TEA_001["◐ REIMU-GUEST-TEA-001<br/>Marisa sits down for tea: bigger, and Reimu pours her a cup<br/>stage: consumer integration"]
    N_REIMU_INBETWEENS_BREATH_001["✓ REIMU-INBETWEENS-BREATH-001<br/>In-between poses for four actions, a breathing pose for sleep, and README media<br/>stage: complete"]
    N_REIMU_KOTATSU_001["✓ REIMU-KOTATSU-001<br/>The winter kotatsu and mandarin orange in place of the tea break<br/>stage: complete"]
    N_REIMU_LINE_REVIEW_2_001["◐ REIMU-LINE-REVIEW-2-001<br/>Second line review: the 113 lines written since the 1.27 review, checked by Codex against Reimu's character<br/>stage: visual review"]
    N_REIMU_MACOPS_001["✓ REIMU-MACOPS-001<br/>Reimu announces MacOps events and shows its status panel<br/>stage: complete"]
    N_REIMU_MACOPS_OPEN_001["◐ REIMU-MACOPS-OPEN-001<br/>Open the conversation a MacOps reminder is about when it is clicked in the status panel<br/>stage: consumer integration"]
    N_REIMU_MANGA_BALLOONS_001["✓ REIMU-MANGA-BALLOONS-001<br/>Draw Reimu's lines as manga speech balloons<br/>stage: complete"]
    N_REIMU_NIGHT_SLEEP_001["✓ REIMU-NIGHT-SLEEP-001<br/>Sleeping at the low table late at night, with rules for falling asleep and waking<br/>stage: complete"]
    N_REIMU_OMIKUJI_001["◐ REIMU-OMIKUJI-001<br/>The day's paper fortune, drawn by the first click of the day<br/>stage: consumer integration"]
    N_REIMU_PENDING_CONVERSATIONS_001["✓ REIMU-PENDING-CONVERSATIONS-001<br/>Open waiting Codex and Claude conversations from Reimu or her status card<br/>stage: complete"]
    N_REIMU_POOF_BRIDGE_001["✓ REIMU-POOF-BRIDGE-001<br/>Smoke display bridge between pose families<br/>stage: complete"]
    N_REIMU_PROPS_OFFERING_BOX_INTAKE_001["! REIMU-PROPS-OFFERING-BOX-INTAKE-001<br/>Prepare the offering box and coin props for standing scenes<br/>stage: blocked"]
    N_REIMU_REBATTLE_FLIGHT_001["◐ REIMU-REBATTLE-FLIGHT-001<br/>Talismans out when work restarts after a failure, and flying back to her corner<br/>stage: consumer integration"]
    N_REIMU_SCENE_REACTIONS_001["✓ REIMU-SCENE-REACTIONS-001<br/>Scene-aware click reactions, Reimu-voiced lines, and plain standing idle<br/>stage: complete"]
    N_REIMU_SEASONAL_BREAKS_001["◐ REIMU-SEASONAL-BREAKS-001<br/>A break for each season chosen by chance, and night sleep that survives her own idle actions<br/>stage: consumer integration"]
    N_REIMU_SELF_FORTUNE_001["◐ REIMU-SELF-FORTUNE-001<br/>With no slip drawn today she draws her own fortune when she stands up after work<br/>stage: visual review"]
    N_REIMU_SHORT_MENU_001["✓ REIMU-SHORT-MENU-001<br/>Shorter context menu: status line, three actions, three submenus and Quit<br/>stage: complete"]
    N_REIMU_SILENT_SESSION_001["✓ REIMU-SILENT-SESSION-001<br/>A silent session must not mask a finished round<br/>stage: complete"]
    N_REIMU_SIT_BRIDGE_001["✓ REIMU-SIT-BRIDGE-001<br/>Drawn sit-down and stand-up poses inside the display bridge<br/>stage: complete"]
    N_REIMU_SKYDIVE_ERRAND_001["◐ REIMU-SKYDIVE-ERRAND-001<br/>Hand one typed instruction from Reimu to Skydive, with sending left to the user (1.60 standalone preview)<br/>stage: visual review"]
    N_REIMU_SLIM_FRAMES_001["✓ REIMU-SLIM-FRAMES-001<br/>Ship each frame as the rectangle that differs from its base so the app takes less disk space<br/>stage: complete"]
    N_REIMU_STANDING_YAWN_001["✓ REIMU-STANDING-YAWN-001<br/>Standing yawn for sleepy clicks and late greetings<br/>stage: complete"]
    N_REIMU_STRETCH_NAG_OCCASIONS_001["✓ REIMU-STRETCH-NAG-OCCASIONS-001<br/>A stretch after work, reminders while waiting, and dated occasion lines<br/>stage: complete"]
    N_REIMU_TALLY_DELIGHT_001["✓ REIMU-TALLY-DELIGHT-001<br/>The shrine's daily tally of visitors and her delight at a milestone<br/>stage: complete"]
    N_REIMU_TEA_BREAK_001["✓ REIMU-TEA-BREAK-001<br/>Tea break at the low table after a round of work<br/>stage: complete"]
    N_REIMU_TIER_EMOTE_LOOPS_INTAKE_001["✓ REIMU-TIER-EMOTE-LOOPS-INTAKE-001<br/>Prepare emote-layer life loops for the static Tier1/3/4/5 stills<br/>stage: complete"]
    N_REIMU_TIER_EMOTE_LOOPS_RUNTIME_001["✓ REIMU-TIER-EMOTE-LOOPS-RUNTIME-001<br/>Play the Tier1/3/4/5 emote loops in the native pet<br/>stage: complete"]
    N_REIMU_TIER_FACE_LOOPS_INTAKE_001["✓ REIMU-TIER-FACE-LOOPS-INTAKE-001<br/>Prepare face-motion candidates for the Tier3/4/5 loops<br/>stage: complete"]
    N_REIMU_TIER_FACE_LOOPS_RUNTIME_001["✓ REIMU-TIER-FACE-LOOPS-RUNTIME-001<br/>Play the Tier3/4/5 face loops in the native pet<br/>stage: complete"]
    N_REIMU_TIER1_INTAKE_001["✓ REIMU-TIER1-INTAKE-001<br/>Prepare and review the existing Tier1 onigiri still<br/>stage: complete"]
    N_REIMU_TIER1_RUNTIME_001["✓ REIMU-TIER1-RUNTIME-001<br/>Connect observed count one to the existing native Tier1 still<br/>stage: complete"]
    N_REIMU_TIER2_RUNTIME_001["✓ REIMU-TIER2-RUNTIME-001<br/>Connect observed count two to the approved native task_2 loop<br/>stage: complete"]
    N_REIMU_TIER3_RUNTIME_001["✓ REIMU-TIER3-RUNTIME-001<br/>Connect observed count three to the existing native task_3 still<br/>stage: complete"]
    N_REIMU_TIER4_INTAKE_001["✓ REIMU-TIER4-INTAKE-001<br/>Prepare and review the existing Tier4 ramen still<br/>stage: complete"]
    N_REIMU_TIER4_RUNTIME_001["✓ REIMU-TIER4-RUNTIME-001<br/>Connect observed count four to the existing native Tier4 still<br/>stage: complete"]
    N_REIMU_TIER5_INTAKE_001["✓ REIMU-TIER5-INTAKE-001<br/>Prepare and review the existing Tier5 meal still<br/>stage: complete"]
    N_REIMU_TIER5_RUNTIME_001["✓ REIMU-TIER5-RUNTIME-001<br/>Connect five or more observed tasks to the existing native Tier5 still<br/>stage: complete"]
    N_REIMU_WAITING_SLOUCH_001["◐ REIMU-WAITING-SLOUCH-001<br/>Slouch at the low table while the observed work waits for input<br/>stage: visual review"]
    N_REIMU_WORK_INTERLUDES_001["✓ REIMU-WORK-INTERLUDES-001<br/>Light-work interludes: writing talismans, counting the offerings, nodding off<br/>stage: complete"]
    N_REIMU_WORK_START_VARIETY_001["◐ REIMU-WORK-START-VARIETY-001<br/>More ways to say the most frequent remarks, and a night set for work that starts in the small hours<br/>stage: visual review"]
    N_REIMU_WORK_TRANSITIONS_001["◐ REIMU-WORK-TRANSITIONS-001<br/>Author transitions around native workload eating<br/>stage: implementation"]
    N_REIMU_YINYANG_ORBS_001["◐ REIMU-YINYANG-ORBS-001<br/>Yin-yang orbs floating beside her while four or more tasks run<br/>stage: consumer integration"]
    N_REIMU_GUEST_MARISA_001 --> N_REIMU_CHANCE_TABLE_001
    N_REIMU_SCENE_REACTIONS_001 --> N_REIMU_DIALOGUE_ACTIONS_001
    N_REIMU_MACOPS_001 --> N_REIMU_DOT_INBOX_001
    N_REIMU_TIER_FACE_LOOPS_RUNTIME_001 --> N_REIMU_EATING_KEYFRAMES_INTAKE_001
    N_REIMU_EATING_KEYFRAMES_INTAKE_001 --> N_REIMU_EATING_KEYFRAMES_RUNTIME_001
    N_REIMU_TIER_FACE_LOOPS_RUNTIME_001 --> N_REIMU_EATING_KEYFRAMES_RUNTIME_001
    N_REIMU_REBATTLE_FLIGHT_001 --> N_REIMU_EVENING_SAKE_001
    N_REIMU_WORK_INTERLUDES_001 --> N_REIMU_EXECUTION_001
    N_REIMU_STANDING_YAWN_001 --> N_REIMU_FAILURE_DROOP_001
    N_REIMU_FAILURE_DROOP_001 --> N_REIMU_GOHEI_FLOAT_SWEEP_001
    N_REIMU_NIGHT_SLEEP_001 --> N_REIMU_GOHEI_FLOAT_SWEEP_001
    N_REIMU_YINYANG_ORBS_001 --> N_REIMU_GUEST_MARISA_001
    N_REIMU_GUEST_MARISA_001 --> N_REIMU_GUEST_SWITCH_001
    N_REIMU_GUEST_MARISA_001 --> N_REIMU_GUEST_TEA_001
    N_REIMU_SIT_BRIDGE_001 --> N_REIMU_INBETWEENS_BREATH_001
    N_REIMU_NIGHT_SLEEP_001 --> N_REIMU_INBETWEENS_BREATH_001
    N_REIMU_GOHEI_FLOAT_SWEEP_001 --> N_REIMU_INBETWEENS_BREATH_001
    N_REIMU_STRETCH_NAG_OCCASIONS_001 --> N_REIMU_KOTATSU_001
    N_REIMU_CHANCE_TABLE_001 --> N_REIMU_LINE_REVIEW_2_001
    N_REIMU_EXECUTION_001 --> N_REIMU_MACOPS_001
    N_REIMU_DIALOGUE_ACTIONS_001 --> N_REIMU_MANGA_BALLOONS_001
    N_REIMU_POOF_BRIDGE_001 --> N_REIMU_NIGHT_SLEEP_001
    N_REIMU_STANDING_YAWN_001 --> N_REIMU_NIGHT_SLEEP_001
    N_REIMU_SEASONAL_BREAKS_001 --> N_REIMU_OMIKUJI_001
    N_REIMU_TEA_BREAK_001 --> N_REIMU_POOF_BRIDGE_001
    N_REIMU_SCENE_REACTIONS_001 --> N_REIMU_PROPS_OFFERING_BOX_INTAKE_001
    N_REIMU_OMIKUJI_001 --> N_REIMU_REBATTLE_FLIGHT_001
    N_REIMU_TIER_EMOTE_LOOPS_RUNTIME_001 --> N_REIMU_SCENE_REACTIONS_001
    N_REIMU_KOTATSU_001 --> N_REIMU_SEASONAL_BREAKS_001
    N_REIMU_SILENT_SESSION_001 --> N_REIMU_SEASONAL_BREAKS_001
    N_REIMU_CHANCE_TABLE_001 --> N_REIMU_SELF_FORTUNE_001
    N_REIMU_SIT_BRIDGE_001 --> N_REIMU_SHORT_MENU_001
    N_REIMU_TALLY_DELIGHT_001 --> N_REIMU_SILENT_SESSION_001
    N_REIMU_POOF_BRIDGE_001 --> N_REIMU_SIT_BRIDGE_001
    N_REIMU_GOHEI_FLOAT_SWEEP_001 --> N_REIMU_SIT_BRIDGE_001
    N_REIMU_DIALOGUE_ACTIONS_001 --> N_REIMU_STANDING_YAWN_001
    N_REIMU_INBETWEENS_BREATH_001 --> N_REIMU_STRETCH_NAG_OCCASIONS_001
    N_REIMU_KOTATSU_001 --> N_REIMU_TALLY_DELIGHT_001
    N_REIMU_DIALOGUE_ACTIONS_001 --> N_REIMU_TEA_BREAK_001
    N_REIMU_EATING_KEYFRAMES_RUNTIME_001 --> N_REIMU_TEA_BREAK_001
    N_REIMU_TIER1_INTAKE_001 --> N_REIMU_TIER_EMOTE_LOOPS_INTAKE_001
    N_REIMU_TIER4_INTAKE_001 --> N_REIMU_TIER_EMOTE_LOOPS_INTAKE_001
    N_REIMU_TIER5_INTAKE_001 --> N_REIMU_TIER_EMOTE_LOOPS_INTAKE_001
    N_REIMU_TIER3_RUNTIME_001 --> N_REIMU_TIER_EMOTE_LOOPS_INTAKE_001
    N_REIMU_TIER_EMOTE_LOOPS_INTAKE_001 --> N_REIMU_TIER_EMOTE_LOOPS_RUNTIME_001
    N_REIMU_TIER1_RUNTIME_001 --> N_REIMU_TIER_EMOTE_LOOPS_RUNTIME_001
    N_REIMU_TIER_EMOTE_LOOPS_INTAKE_001 --> N_REIMU_TIER_FACE_LOOPS_INTAKE_001
    N_REIMU_TIER_FACE_LOOPS_INTAKE_001 --> N_REIMU_TIER_FACE_LOOPS_RUNTIME_001
    N_REIMU_TIER_EMOTE_LOOPS_RUNTIME_001 --> N_REIMU_TIER_FACE_LOOPS_RUNTIME_001
    N_REIMU_TIER5_RUNTIME_001 --> N_REIMU_TIER1_RUNTIME_001
    N_REIMU_TIER1_INTAKE_001 --> N_REIMU_TIER1_RUNTIME_001
    N_REIMU_ACTIONS_001 --> N_REIMU_TIER2_RUNTIME_001
    N_REIMU_TIER2_RUNTIME_001 --> N_REIMU_TIER3_RUNTIME_001
    N_REIMU_TIER3_RUNTIME_001 --> N_REIMU_TIER4_RUNTIME_001
    N_REIMU_TIER4_INTAKE_001 --> N_REIMU_TIER4_RUNTIME_001
    N_REIMU_TIER4_RUNTIME_001 --> N_REIMU_TIER5_RUNTIME_001
    N_REIMU_TIER5_INTAKE_001 --> N_REIMU_TIER5_RUNTIME_001
    N_REIMU_DIALOGUE_ACTIONS_001 --> N_REIMU_WAITING_SLOUCH_001
    N_REIMU_POOF_BRIDGE_001 --> N_REIMU_WAITING_SLOUCH_001
    N_REIMU_GUEST_TEA_001 --> N_REIMU_WORK_INTERLUDES_001
    N_REIMU_LINE_REVIEW_2_001 --> N_REIMU_WORK_START_VARIETY_001
    N_REIMU_TIER2_RUNTIME_001 --> N_REIMU_WORK_TRANSITIONS_001
    N_REIMU_TIER3_RUNTIME_001 --> N_REIMU_WORK_TRANSITIONS_001
    N_REIMU_TIER4_RUNTIME_001 --> N_REIMU_WORK_TRANSITIONS_001
    N_REIMU_TIER5_RUNTIME_001 --> N_REIMU_WORK_TRANSITIONS_001
    N_REIMU_TIER1_RUNTIME_001 --> N_REIMU_WORK_TRANSITIONS_001
    N_REIMU_EVENING_SAKE_001 --> N_REIMU_YINYANG_ORBS_001
    classDef complete fill:#dbeafe,stroke:#1d4ed8,color:#172554;
    classDef active fill:#ffedd5,stroke:#c2410c,color:#431407;
    classDef blocked fill:#fee2e2,stroke:#b91c1c,color:#450a0a;
    class N_REIMU_DIALOGUE_ACTIONS_001,N_REIMU_EATING_KEYFRAMES_INTAKE_001,N_REIMU_EATING_KEYFRAMES_RUNTIME_001,N_REIMU_FAILURE_DROOP_001,N_REIMU_GOHEI_FLOAT_SWEEP_001,N_REIMU_INBETWEENS_BREATH_001,N_REIMU_KOTATSU_001,N_REIMU_MACOPS_001,N_REIMU_MANGA_BALLOONS_001,N_REIMU_NIGHT_SLEEP_001,N_REIMU_PENDING_CONVERSATIONS_001,N_REIMU_POOF_BRIDGE_001,N_REIMU_SCENE_REACTIONS_001,N_REIMU_SHORT_MENU_001,N_REIMU_SILENT_SESSION_001,N_REIMU_SIT_BRIDGE_001,N_REIMU_SLIM_FRAMES_001,N_REIMU_STANDING_YAWN_001,N_REIMU_STRETCH_NAG_OCCASIONS_001,N_REIMU_TALLY_DELIGHT_001,N_REIMU_TEA_BREAK_001,N_REIMU_TIER_EMOTE_LOOPS_INTAKE_001,N_REIMU_TIER_EMOTE_LOOPS_RUNTIME_001,N_REIMU_TIER_FACE_LOOPS_INTAKE_001,N_REIMU_TIER_FACE_LOOPS_RUNTIME_001,N_REIMU_TIER1_INTAKE_001,N_REIMU_TIER1_RUNTIME_001,N_REIMU_TIER2_RUNTIME_001,N_REIMU_TIER3_RUNTIME_001,N_REIMU_TIER4_INTAKE_001,N_REIMU_TIER4_RUNTIME_001,N_REIMU_TIER5_INTAKE_001,N_REIMU_TIER5_RUNTIME_001,N_REIMU_WORK_INTERLUDES_001 complete;
    class N_REIMU_ACTIONS_001,N_REIMU_CHANCE_TABLE_001,N_REIMU_DOT_INBOX_001,N_REIMU_EVENING_SAKE_001,N_REIMU_EXECUTION_001,N_REIMU_GUEST_MARISA_001,N_REIMU_GUEST_SWITCH_001,N_REIMU_GUEST_TEA_001,N_REIMU_LINE_REVIEW_2_001,N_REIMU_MACOPS_OPEN_001,N_REIMU_OMIKUJI_001,N_REIMU_REBATTLE_FLIGHT_001,N_REIMU_SEASONAL_BREAKS_001,N_REIMU_SELF_FORTUNE_001,N_REIMU_SKYDIVE_ERRAND_001,N_REIMU_WAITING_SLOUCH_001,N_REIMU_WORK_START_VARIETY_001,N_REIMU_WORK_TRANSITIONS_001,N_REIMU_YINYANG_ORBS_001 active;
    class N_REIMU_CUTER_STANDING_INTAKE_001,N_REIMU_PROPS_OFFERING_BOX_INTAKE_001 blocked;
```
<!-- END GENERATED TREE -->
