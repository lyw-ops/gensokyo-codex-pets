# Gensokyo Codex Pets

Gensokyo Codex Pets is a fan-made collection of Touhou Project desktop pets for OpenAI Codex and compatible ChatGPT interfaces. The project explores small, character-specific animations that make task activity feel like everyday life in Gensokyo.

Phase 1 focuses only on Hakurei Reimu / 博丽灵梦. Later phases may add Marisa, Sakuya, Youmu, Cirno, Remilia, Flandre, Koishi, and other characters, but only after the Reimu pipeline and compatibility contract are stable.

## What the desktop pet does today

The native macOS desktop pet in [`desktop/macos`](desktop/macos) watches what Codex and Claude Code are doing and lets Reimu react. She eats at a low table while work is running, with a richer meal the more tasks are active, and otherwise stands, drinks tea, dozes off, or tells you off in a manga speech balloon.

<table>
<tr>
<td align="center"><img src="docs/media/sit-down-and-work.gif" width="200" alt="Reimu sits down in a puff of smoke, eats a rice ball at a low table, and stands up again"><br>Work starts: she sits down and eats;<br>work ends: she gets up</td>
<td align="center"><img src="docs/media/tea-break.gif" width="200" alt="Reimu drinks tea at the low table"><br>A round of work ends:<br>tea at the low table</td>
<td align="center"><img src="docs/media/night-sleep.gif" width="200" alt="Reimu yawns, falls asleep at the table, breathes, and is woken up"><br>Late at night with nothing to do:<br>she falls asleep, and a click wakes her</td>
<td align="center"><img src="docs/media/droop.gif" width="200" alt="Reimu hangs her head and sighs"><br>The work fails:<br>a droop and a sigh</td>
</tr>
<tr>
<td align="center"><img src="docs/media/yawn.gif" width="200" alt="Reimu yawns behind her hand"><br>Clicked after standing around<br>for twenty minutes</td>
<td align="center"><img src="docs/media/gohei.gif" width="200" alt="Reimu raises her gohei with a frown"><br>Clicked four times in a row</td>
<td align="center"><img src="docs/media/float.gif" width="200" alt="Reimu floats with her skirt and sleeves fluttering"><br>Dragged across the screen</td>
<td align="center"><img src="docs/media/sweep.gif" width="200" alt="Reimu sweeps with a bamboo broom"><br>A morning launch, or idle time<br>with idle activities switched on</td>
</tr>
</table>

The clips above are composited offline from the shipped drawings and the app's own frame tables; they are not screen recordings. The drawings are original chibi artwork; new poses are image-model edits of the maintainer-approved base drawings, and each package records which pixels came from where. Build and run instructions are in [`desktop/README.md`](desktop/README.md); the decisions behind each behaviour are in [`docs/decisions/`](docs/decisions/) and the task ledger in [`workflow/`](workflow/).

## The Reimu idea

Reimu sits at a low table and snacks while Codex works. Her proposed food display is a direct, capped visualization of active tasks:

- tier `0` means no active tasks and uses a nearly empty, tea-only table;
- tiers `1` through `4` mean exactly one through four active tasks and use progressively richer meal compositions;
- tier `5` is the maximum table-filling feast and represents five or more active tasks.

The six visual tiers are identified by number, not by broad workload labels. The tier number selects an overall composition; it is not a requirement to show the same number of onigiri or dishes. Tea provides a recurring anchor, food variety and table occupancy rise with the tier, and the highest tier becomes a cute, tearful banquet.

The character art will use an original, manually controlled chibi system. Recognizability comes from Reimu's black hair, large red bow, red-and-white shrine maiden outfit, clean proportions, and economical expressions—not from a generic highly rendered anime face.

## Current status

**Sprite Harness pipeline stage (task_2 chew-v9 exact loop published; four Codex v2 rows approved).** The maintainer-approved **Eating Set v1** concept sheet is committed under `docs/reference/reimu/eating_set_v1/`, its six derived runtime states live under `assets/reimu/eating/`, and the [Sprite Harness](https://github.com/lyw-ops/Spirite-harness) production pipeline is in place. The confirmed 16-frame, 10 fps `chew-v9-asymmetric-cheeks` fixed-pose loop is pinned as a consumer exact-frame source, passed three identical no-publish preflights, and is now the validated `task_2` runtime animation. Its approved neutral is the static fallback; chew-v7 remains pinned as legacy and the preceding Eating Set v1 fallback is retained byte-exactly as `base-eating-set-v1-legacy.png` with provenance in `legacy-assets.json`. Separately, reviewed local Codex v2 row sources now live under `pets/reimu/sprites/codex-v2/`: `idle-v1-mother-locked-hair-settle` supplies row 0 (`idle`), `waiting-v1-mother-locked-attentive-brow` supplies row 6 (`waiting`), `chew-v7-mother-locked` still supplies row 7 (`running`), and `review-v1-mother-locked-focused-brow` supplies row 8 (`review`), each as six 192×208 cells. Their guarded builders validate exact source frames and use Harness M5 to export and independently revalidate 1536×208 row strips.

The published eating runtime now contains one animated vertical slice: `task_2` has 16 validated frames, while `idle`, `task_1`, and `task_3` through `task_5` remain deliberate one-frame identity holds in the eating set. (The native macOS shell additionally plays a 24-frame emote-symbol loop for tiers 1, 3, 4, and 5; see `HANDOFF.md`.) The approved Codex rows are separate atlas inputs and do not imply that Codex can select `task_2`, because the current custom-pet manifest exposes no active-task count. There is still no complete 1536×2288 atlas, installable pet package, or real workload integration; the preview's task count remains a manual debug input.

The current Codex desktop app supports a local v2 pet atlas with 8 columns, 11 rows, 192×208 pixel cells, and a 1536×2288 final image. The public web-upload documentation currently describes a separate 1536×1872 sheet. See [the format research](docs/codex-pet-format.md) before making assets.

## Architecture

The project keeps three concerns separate:

1. **Visual asset layer** — original character art, palettes, poses, and animation frames.
2. **Codex compatibility layer** — atlas assembly, manifest generation, validation, and installation.
3. **Dynamic workload layer** — a future adapter that converts a supported active-task count into `ReimuFoodTier = 0 | 1 | 2 | 3 | 4 | 5`.

A fixed sprite sheet must not be presented as live workload integration. Current findings show that a custom pet receives app-selected animation states, but its manifest has no task-count or custom state-logic hook.

## Repository map

```text
app/                  State-switching preview app with frames[] playback (debug task provider)
assets/reimu/eating/  Eating Set v1 runtime states: base.png + animation.json + frames/
docs/                 Project vision, format research, design, references, and roadmap
docs/reference/       Approved concept/reference art (never loaded at runtime)
pets/reimu/           Reimu-specific design, animation specs, future Codex atlas sprites, metadata
scripts/              Deterministic project checks
tools/                Asset derivation and the Sprite Harness build entry point
build/                Disposable Sprite Harness build output (gitignored)
```

Start with [the project vision](docs/vision.md), [Reimu's design brief](docs/reimu-design.md), [the workload/food model](docs/workload-food-system.md), and [the Sprite Harness integration contract](docs/sprite-harness-integration.md).

## GPT handoff

[`HANDOFF.md`](HANDOFF.md) is the canonical project handoff for both GPT and human maintainers. It records the current milestone, decisions, open questions, validation status, and next actions. Every repository update must refresh the handoff in the same commit and be pushed to GitHub so a new GPT can resume from the remote state.

## Fan-work notice

This is an unofficial Touhou Project fan work. It is not affiliated with or endorsed by Team Shanghai Alice, ZUN, OpenAI, or the creators and publishers of referenced Touhou fan games. Project assets are intended to be original fan-made work; commercial sprites and third-party fan art must not be extracted, copied, or redistributed here. See [LICENSE-or-NOTICE.md](LICENSE-or-NOTICE.md).
