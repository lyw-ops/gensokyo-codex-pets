#!/usr/bin/env bash
set -euo pipefail

required_files=(
  README.md
  HANDOFF.md
  LICENSE-or-NOTICE.md
  AGENTS.md
  docs/vision.md
  docs/codex-pet-format.md
  docs/reimu-design.md
  docs/reimu-action-system.md
  docs/workload-food-system.md
  docs/references.md
  docs/roadmap.md
  pets/reimu/README.md
  pets/reimu/design/visual-spec.md
  pets/reimu/sprites/README.md
  pets/reimu/metadata/README.md
  pets/reimu/metadata/pet.v2.example.json
  pets/reimu/metadata/actions.json
  docs/reference/reimu/eating_set_v1/README.md
  docs/reference/reimu/eating_set_v1/eating-set-v1-sheet.png
  assets/reimu/eating/README.md
  app/index.html
  app/main.js
  app/characters.js
  app/animations.js
  app/task-state-mapping.js
  app/README.md
  tools/split_eating_sheet.py
  tools/build_reimu_animations.py
  tools/check_reimu_layer_assets.py
  tools/check_reimu_pose_geometry.py
  tools/test_build_reimu_animations.py
  tools/test_app_runtime.mjs
  tools/import_reimu_chew_v7_running.py
  tools/build_reimu_codex_running_row.py
  tools/test_build_reimu_codex_running_row.py
  tools/import_reimu_idle_v1.py
  tools/build_reimu_codex_idle_row.py
  tools/test_build_reimu_codex_idle_row.py
  tools/import_reimu_waiting_v1.py
  tools/build_reimu_codex_waiting_row.py
  tools/test_build_reimu_codex_waiting_row.py
  tools/import_reimu_review_v1.py
  tools/build_reimu_codex_review_row.py
  tools/test_build_reimu_codex_review_row.py
  tools/import_reimu_task2_chew_v7.py
  tools/test_import_reimu_task2_chew_v7.py
  tools/import_reimu_task2_chew_v9.py
  tools/test_import_reimu_task2_chew_v9.py
  desktop/macos/test_work_tier2.py
  desktop/macos/test_work_tier1.py
  desktop/macos/test_work_tier3.py
  desktop/macos/test_work_tier4.py
  desktop/macos/test_work_tier5.py
  pets/reimu/animations/eating/animation-set.json
  pets/reimu/animations/eating/sources/task_1-static-v1/source.json
  pets/reimu/animations/eating/sources/task_1-static-v1/README.md
  pets/reimu/animations/eating/sources/task_1-static-v1/base.png
  pets/reimu/animations/eating/sources/task_1-static-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_1-emote-loop-v1/source.json
  pets/reimu/animations/eating/sources/task_1-emote-loop-v1/README.md
  pets/reimu/animations/eating/sources/task_1-emote-loop-v1/base.png
  pets/reimu/animations/eating/sources/task_1-emote-loop-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_1-emote-loop-v1/frames/frame_023.png
  pets/reimu/animations/eating/sources/task_3-emote-loop-v1/source.json
  pets/reimu/animations/eating/sources/task_3-emote-loop-v1/README.md
  pets/reimu/animations/eating/sources/task_3-emote-loop-v1/base.png
  pets/reimu/animations/eating/sources/task_3-emote-loop-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_3-emote-loop-v1/frames/frame_023.png
  pets/reimu/animations/eating/sources/task_4-emote-loop-v1/source.json
  pets/reimu/animations/eating/sources/task_4-emote-loop-v1/README.md
  pets/reimu/animations/eating/sources/task_4-emote-loop-v1/base.png
  pets/reimu/animations/eating/sources/task_4-emote-loop-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_4-emote-loop-v1/frames/frame_023.png
  pets/reimu/animations/eating/sources/task_5-emote-loop-v1/source.json
  pets/reimu/animations/eating/sources/task_5-emote-loop-v1/README.md
  pets/reimu/animations/eating/sources/task_5-emote-loop-v1/base.png
  pets/reimu/animations/eating/sources/task_5-emote-loop-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_5-emote-loop-v1/frames/frame_023.png
  pets/reimu/animations/eating/sources/task_3-face-loop-v1/source.json
  pets/reimu/animations/eating/sources/task_3-face-loop-v1/README.md
  pets/reimu/animations/eating/sources/task_3-face-loop-v1/base.png
  pets/reimu/animations/eating/sources/task_3-face-loop-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_3-face-loop-v1/frames/frame_023.png
  pets/reimu/animations/eating/sources/task_1-eating-keyframes-v1/source.json
  pets/reimu/animations/eating/sources/task_1-eating-keyframes-v1/README.md
  pets/reimu/animations/eating/sources/task_1-eating-keyframes-v1/base.png
  pets/reimu/animations/eating/sources/task_1-eating-keyframes-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_1-eating-keyframes-v1/frames/frame_023.png
  pets/reimu/animations/eating/sources/task_2-eating-keyframes-v1/source.json
  pets/reimu/animations/eating/sources/task_2-eating-keyframes-v1/README.md
  pets/reimu/animations/eating/sources/task_2-eating-keyframes-v1/base.png
  pets/reimu/animations/eating/sources/task_2-eating-keyframes-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_2-eating-keyframes-v1/frames/frame_015.png
  pets/reimu/animations/eating/sources/task_4-eating-keyframes-v1/source.json
  pets/reimu/animations/eating/sources/task_4-eating-keyframes-v1/README.md
  pets/reimu/animations/eating/sources/task_4-eating-keyframes-v1/base.png
  pets/reimu/animations/eating/sources/task_4-eating-keyframes-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_4-eating-keyframes-v1/frames/frame_023.png
  pets/reimu/animations/eating/sources/task_5-eating-keyframes-v1/source.json
  pets/reimu/animations/eating/sources/task_5-eating-keyframes-v1/README.md
  pets/reimu/animations/eating/sources/task_5-eating-keyframes-v1/base.png
  pets/reimu/animations/eating/sources/task_5-eating-keyframes-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_5-eating-keyframes-v1/frames/frame_023.png
  pets/reimu/animations/tea/sources/tea_break-v1/source.json
  pets/reimu/animations/tea/sources/tea_break-v1/README.md
  pets/reimu/animations/tea/sources/tea_break-v1/base.png
  pets/reimu/animations/tea/sources/tea_break-v1/frames/frame_000.png
  pets/reimu/animations/tea/sources/tea_break-v1/frames/frame_047.png
  desktop/macos/SpeechBalloon.swift
  desktop/macos/test_tea_break.py
  pets/reimu/animations/tea/sources/kotatsu_break-v1/source.json
  pets/reimu/animations/tea/sources/kotatsu_break-v1/README.md
  pets/reimu/animations/tea/sources/kotatsu_break-v1/base.png
  pets/reimu/animations/tea/sources/kotatsu_break-v1/frames/frame_000.png
  pets/reimu/animations/tea/sources/kotatsu_break-v1/frames/frame_047.png
  desktop/macos/SpeechBalloon.swift
  desktop/macos/test_kotatsu.py
  pets/reimu/animations/tea/sources/dango_break-v1/source.json
  pets/reimu/animations/tea/sources/dango_break-v1/README.md
  pets/reimu/animations/tea/sources/dango_break-v1/base.png
  pets/reimu/animations/tea/sources/dango_break-v1/frames/frame_000.png
  pets/reimu/animations/tea/sources/dango_break-v1/frames/frame_047.png
  desktop/macos/SpeechBalloon.swift
  pets/reimu/animations/tea/sources/ice_break-v1/source.json
  pets/reimu/animations/tea/sources/ice_break-v1/README.md
  pets/reimu/animations/tea/sources/ice_break-v1/base.png
  pets/reimu/animations/tea/sources/ice_break-v1/frames/frame_000.png
  pets/reimu/animations/tea/sources/ice_break-v1/frames/frame_047.png
  desktop/macos/SpeechBalloon.swift
  pets/reimu/animations/tea/sources/potato_break-v1/source.json
  pets/reimu/animations/tea/sources/potato_break-v1/README.md
  pets/reimu/animations/tea/sources/potato_break-v1/base.png
  pets/reimu/animations/tea/sources/potato_break-v1/frames/frame_000.png
  pets/reimu/animations/tea/sources/potato_break-v1/frames/frame_047.png
  pets/reimu/animations/tea/sources/sake_break-v1/source.json
  pets/reimu/animations/tea/sources/sake_break-v1/README.md
  pets/reimu/animations/tea/sources/sake_break-v1/base.png
  pets/reimu/animations/tea/sources/sake_break-v1/frames/frame_000.png
  pets/reimu/animations/tea/sources/sake_break-v1/frames/frame_047.png
  pets/reimu/animations/eating/sources/yinyang_orbs-v1/source.json
  pets/reimu/animations/eating/sources/yinyang_orbs-v1/README.md
  pets/reimu/animations/eating/sources/yinyang_orbs-v1/base.png
  pets/reimu/animations/eating/sources/yinyang_orbs-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/yinyang_orbs-v1/frames/frame_048.png
  desktop/macos/test_orbs.py
  pets/reimu/animations/guests/sources/marisa_flyby-v1/source.json
  pets/reimu/animations/guests/sources/marisa_flyby-v1/README.md
  pets/reimu/animations/guests/sources/marisa_flyby-v1/base.png
  pets/reimu/animations/guests/sources/marisa_flyby-v1/frames/frame_000.png
  pets/reimu/animations/guests/sources/marisa_flyby-v1/frames/frame_042.png
  pets/reimu/animations/guests/sources/marisa_tea-v1/source.json
  pets/reimu/animations/guests/sources/marisa_tea-v1/README.md
  pets/reimu/animations/guests/sources/marisa_tea-v1/base.png
  pets/reimu/animations/guests/sources/marisa_tea-v1/frames/frame_000.png
  pets/reimu/animations/guests/sources/marisa_tea-v1/frames/frame_052.png
  pets/reimu/animations/eating/sources/work_interludes-v1/source.json
  pets/reimu/animations/eating/sources/work_interludes-v1/README.md
  pets/reimu/animations/eating/sources/work_interludes-v1/base.png
  pets/reimu/animations/eating/sources/work_interludes-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/work_interludes-v1/frames/frame_010.png
  desktop/macos/test_work_interlude.py
  desktop/macos/test_guest.py
  desktop/macos/SpeechBalloon.swift
  desktop/macos/test_seasonal_breaks.py
  desktop/macos/test_yawn.py
  desktop/macos/test_poof.py
  desktop/macos/test_droop.py
  desktop/macos/test_night_sleep.py
  desktop/macos/test_gohei.py
  pets/reimu/animations/standing/sources/gohei-v2/source.json
  pets/reimu/animations/standing/sources/gohei-v2/README.md
  pets/reimu/animations/standing/sources/gohei-v2/base.png
  pets/reimu/animations/standing/sources/gohei-v2/frames/frame_000.png
  pets/reimu/animations/standing/sources/gohei-v2/frames/frame_003.png
  pets/reimu/animations/standing/sources/gohei-v2/frames/frame_004.png
  desktop/macos/test_stretch.py
  pets/reimu/animations/standing/sources/stretch-v1/source.json
  pets/reimu/animations/standing/sources/stretch-v1/README.md
  pets/reimu/animations/standing/sources/stretch-v1/base.png
  pets/reimu/animations/standing/sources/stretch-v1/frames/frame_000.png
  pets/reimu/animations/standing/sources/stretch-v1/frames/frame_003.png
  pets/reimu/animations/standing/sources/stretch-v1/frames/frame_004.png
  desktop/macos/test_delight.py
  pets/reimu/animations/standing/sources/delight-v1/source.json
  pets/reimu/animations/standing/sources/delight-v1/README.md
  pets/reimu/animations/standing/sources/delight-v1/base.png
  pets/reimu/animations/standing/sources/delight-v1/frames/frame_000.png
  pets/reimu/animations/standing/sources/delight-v1/frames/frame_003.png
  pets/reimu/animations/standing/sources/delight-v1/frames/frame_004.png
  desktop/macos/test_omikuji.py
  pets/reimu/animations/standing/sources/omikuji-v1/source.json
  pets/reimu/animations/standing/sources/omikuji-v1/README.md
  pets/reimu/animations/standing/sources/omikuji-v1/base.png
  pets/reimu/animations/standing/sources/omikuji-v1/frames/frame_000.png
  pets/reimu/animations/standing/sources/omikuji-v1/frames/frame_003.png
  pets/reimu/animations/standing/sources/omikuji-v1/frames/frame_004.png
  desktop/macos/test_rebattle.py
  pets/reimu/animations/standing/sources/rebattle-v1/source.json
  pets/reimu/animations/standing/sources/rebattle-v1/README.md
  pets/reimu/animations/standing/sources/rebattle-v1/base.png
  pets/reimu/animations/standing/sources/rebattle-v1/frames/frame_000.png
  pets/reimu/animations/standing/sources/rebattle-v1/frames/frame_003.png
  pets/reimu/animations/standing/sources/rebattle-v1/frames/frame_004.png
  desktop/macos/test_execution.py
  pets/reimu/animations/standing/sources/execution-v1/source.json
  pets/reimu/animations/standing/sources/execution-v1/README.md
  pets/reimu/animations/standing/sources/execution-v1/base.png
  pets/reimu/animations/standing/sources/execution-v1/frames/frame_000.png
  pets/reimu/animations/standing/sources/execution-v1/frames/frame_004.png
  pets/reimu/animations/standing/sources/execution-v1/frames/frame_006.png
  pets/reimu/animations/standing/sources/execution-v1/frames/frame_007.png
  desktop/macos/test_float.py
  pets/reimu/animations/standing/sources/float-v1/source.json
  pets/reimu/animations/standing/sources/float-v1/README.md
  pets/reimu/animations/standing/sources/float-v1/base.png
  pets/reimu/animations/standing/sources/float-v1/frames/frame_000.png
  pets/reimu/animations/standing/sources/float-v1/frames/frame_003.png
  desktop/macos/test_sweep.py
  desktop/macos/test_sit.py
  workflow/tasks.json
  workflow/update.py
  workflow/README.md
  workflow/STATUS.md
  workflow/TREE.mmd
  docs/decisions/README.md
  docs/handoff-archive-from-harness.md
  pets/reimu/animations/standing/sources/sit-v2/source.json
  pets/reimu/animations/standing/sources/sit-v2/README.md
  pets/reimu/animations/standing/sources/sit-v2/base.png
  pets/reimu/animations/standing/sources/sit-v2/frames/frame_000.png
  pets/reimu/animations/standing/sources/sit-v2/frames/frame_003.png
  pets/reimu/animations/standing/sources/sit-v2/frames/frame_004.png
  pets/reimu/animations/standing/sources/sweep-v1/source.json
  pets/reimu/animations/standing/sources/sweep-v1/README.md
  pets/reimu/animations/standing/sources/sweep-v1/base.png
  pets/reimu/animations/standing/sources/sweep-v1/frames/frame_000.png
  pets/reimu/animations/standing/sources/sweep-v1/frames/frame_003.png
  pets/reimu/animations/sleep/sources/night_sleep-v2/source.json
  pets/reimu/animations/sleep/sources/night_sleep-v2/README.md
  pets/reimu/animations/sleep/sources/night_sleep-v2/base.png
  pets/reimu/animations/sleep/sources/night_sleep-v2/poses/awake.png
  pets/reimu/animations/sleep/sources/night_sleep-v2/poses/yawn.png
  pets/reimu/animations/sleep/sources/night_sleep-v2/poses/drowsy.png
  pets/reimu/animations/sleep/sources/night_sleep-v2/poses/breath.png
  pets/reimu/animations/standing/sources/droop-v2/source.json
  pets/reimu/animations/standing/sources/droop-v2/README.md
  pets/reimu/animations/standing/sources/droop-v2/base.png
  pets/reimu/animations/standing/sources/droop-v2/frames/frame_000.png
  pets/reimu/animations/standing/sources/droop-v2/frames/frame_003.png
  pets/reimu/animations/standing/sources/droop-v2/frames/frame_004.png
  pets/reimu/effects/poof-v1/source.json
  pets/reimu/effects/poof-v1/README.md
  pets/reimu/effects/poof-v1/frames/puff_0.png
  pets/reimu/effects/poof-v1/frames/puff_3.png
  pets/reimu/animations/standing/sources/yawn-v2/source.json
  pets/reimu/animations/standing/sources/yawn-v2/README.md
  pets/reimu/animations/standing/sources/yawn-v2/base.png
  pets/reimu/animations/standing/sources/yawn-v2/frames/frame_000.png
  pets/reimu/animations/standing/sources/yawn-v2/frames/frame_003.png
  pets/reimu/animations/standing/sources/yawn-v2/frames/frame_004.png
  pets/reimu/animations/eating/sources/task_3-eating-keyframes-v1/source.json
  pets/reimu/animations/eating/sources/task_3-eating-keyframes-v1/README.md
  pets/reimu/animations/eating/sources/task_3-eating-keyframes-v1/base.png
  pets/reimu/animations/eating/sources/task_3-eating-keyframes-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_3-eating-keyframes-v1/frames/frame_023.png
  pets/reimu/animations/eating/sources/task_4-face-loop-v1/source.json
  pets/reimu/animations/eating/sources/task_4-face-loop-v1/README.md
  pets/reimu/animations/eating/sources/task_4-face-loop-v1/base.png
  pets/reimu/animations/eating/sources/task_4-face-loop-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_4-face-loop-v1/frames/frame_023.png
  pets/reimu/animations/eating/sources/task_5-face-loop-v1/source.json
  pets/reimu/animations/eating/sources/task_5-face-loop-v1/README.md
  pets/reimu/animations/eating/sources/task_5-face-loop-v1/base.png
  pets/reimu/animations/eating/sources/task_5-face-loop-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_5-face-loop-v1/frames/frame_023.png
  pets/reimu/animations/eating/sources/task_2-chew-v7/source.json
  pets/reimu/animations/eating/sources/task_2-chew-v7/base.png
  pets/reimu/animations/eating/sources/task_2-chew-v9/source.json
  pets/reimu/animations/eating/sources/task_2-chew-v9/base.png
  pets/reimu/animations/eating/sources/task_3-static-v1/source.json
  pets/reimu/animations/eating/sources/task_3-static-v1/README.md
  pets/reimu/animations/eating/sources/task_3-static-v1/base.png
  pets/reimu/animations/eating/sources/task_3-static-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_4-static-v1/source.json
  pets/reimu/animations/eating/sources/task_4-static-v1/README.md
  pets/reimu/animations/eating/sources/task_4-static-v1/base.png
  pets/reimu/animations/eating/sources/task_4-static-v1/frames/frame_000.png
  pets/reimu/animations/eating/sources/task_5-static-v1/source.json
  pets/reimu/animations/eating/sources/task_5-static-v1/README.md
  pets/reimu/animations/eating/sources/task_5-static-v1/base.png
  pets/reimu/animations/eating/sources/task_5-static-v1/frames/frame_000.png
  docs/sprite-harness-integration.md
  docs/reimu-layered-assets-v1.md
  docs/task-2-layer-asset-intake.md
  pets/reimu/layers/eating/layer-set.json
  pets/reimu/layers/slouch/layer-set.json
  pets/reimu/animations/slouch/animation-set.json
  assets/reimu/layered/slouch/shared/tatami.png
  assets/reimu/layered/slouch/shared/table.png
  assets/reimu/layered/eating/README.md
  assets/reimu/eating/task_2/legacy-assets.json
  pets/reimu/sprites/codex-v2/README.md
  pets/reimu/sprites/codex-v2/rows/idle/source.json
  pets/reimu/sprites/codex-v2/rows/waiting/source.json
  pets/reimu/sprites/codex-v2/rows/running/source.json
  pets/reimu/sprites/codex-v2/rows/review/source.json
)

for frame in 000 001 002 003 004 005; do
  required_files+=("pets/reimu/sprites/codex-v2/rows/idle/frame_${frame}.png")
  required_files+=("pets/reimu/sprites/codex-v2/rows/waiting/frame_${frame}.png")
  required_files+=("pets/reimu/sprites/codex-v2/rows/running/frame_${frame}.png")
  required_files+=("pets/reimu/sprites/codex-v2/rows/review/frame_${frame}.png")
done

for frame in 000 001 002 003 004 005 006 007 008 009 010 011 012 013 014 015; do
  required_files+=("pets/reimu/animations/eating/sources/task_2-chew-v7/frames/frame_${frame}.png")
  required_files+=("pets/reimu/animations/eating/sources/task_2-chew-v9/frames/frame_${frame}.png")
done

for state in idle task_1 task_2 task_3 task_4 task_5; do
  required_files+=("assets/reimu/eating/${state}/base.png")
  required_files+=("assets/reimu/eating/${state}/animation.json")
  required_files+=("assets/reimu/eating/${state}/frames/frame_000.png")
done

for path in "${required_files[@]}"; do
  if [[ ! -s "$path" ]]; then
    echo "missing or empty required file: $path" >&2
    exit 1
  fi
done

# The task ledger and its generated views must agree, and every evidence file it names must exist.
python3 workflow/update.py --check >/dev/null
python3 -m json.tool pets/reimu/metadata/pet.v2.example.json >/dev/null
python3 -m json.tool pets/reimu/metadata/actions.json >/dev/null

if ! grep -q "project-internal behavior specification" pets/reimu/metadata/actions.json; then
  echo "actions.json must declare itself a project-internal behavior specification" >&2
  exit 1
fi

# The reviewed Codex atlas source tree currently contains exactly four approved
# row sources. No full atlas or installable package may appear before every row
# passes its visual gate.
python3 - <<'PY'
import pathlib, sys

root = pathlib.Path("pets/reimu/sprites")
allowed = {
    root / "README.md",
    root / "codex-v2/README.md",
    root / "codex-v2/rows/idle/source.json",
    *(root / f"codex-v2/rows/idle/frame_{index:03d}.png" for index in range(6)),
    root / "codex-v2/rows/waiting/source.json",
    *(root / f"codex-v2/rows/waiting/frame_{index:03d}.png" for index in range(6)),
    root / "codex-v2/rows/running/source.json",
    *(root / f"codex-v2/rows/running/frame_{index:03d}.png" for index in range(6)),
    root / "codex-v2/rows/review/source.json",
    *(root / f"codex-v2/rows/review/frame_{index:03d}.png" for index in range(6)),
}
actual = {path for path in root.rglob("*") if path.is_file()}
failures = []
if actual != allowed:
    failures.append(f"unexpected/missing reviewed sprite source files: {sorted(map(str, actual ^ allowed))}")
for forbidden in (pathlib.Path("pets/reimu/pet.json"), pathlib.Path("pets/reimu/spritesheet.webp")):
    if forbidden.exists():
        failures.append(f"installable pet artifact is premature: {forbidden}")
for failure in failures:
    print(f"Codex v2 source check failed: {failure}", file=sys.stderr)
sys.exit(1 if failures else 0)
PY

python3 tools/build_reimu_codex_running_row.py --check-only >/dev/null
python3 tools/build_reimu_codex_idle_row.py --check-only >/dev/null
python3 tools/build_reimu_codex_waiting_row.py --check-only >/dev/null
python3 tools/build_reimu_codex_review_row.py --check-only >/dev/null

# Eating Set v1 runtime sprites and published animation frames: 596x596 RGBA PNGs.
for state in idle task_1 task_2 task_3 task_4 task_5; do
  for png in "assets/reimu/eating/${state}/base.png" assets/reimu/eating/${state}/frames/*.png; do
    header=$(python3 - "$png" <<'PY'
import struct, sys
with open(sys.argv[1], 'rb') as f:
    data = f.read(33)
w, h = struct.unpack('>II', data[16:24])
color_type = data[25]
print(w, h, color_type)
PY
)
    if [[ "$header" != "596 596 6" ]]; then
      echo "unexpected sprite format for ${png}: ${header} (want 596 596 6 = RGBA)" >&2
      exit 1
    fi
  done
done

# Consumer animation spec, layered-source contract, and published runtime
# manifests must be valid JSON.
python3 -m json.tool pets/reimu/animations/eating/animation-set.json >/dev/null
python3 -m json.tool pets/reimu/layers/eating/layer-set.json >/dev/null
python3 -m json.tool assets/reimu/eating/task_2/legacy-assets.json >/dev/null

# The retired pre-chew-v7 fallback has one canonical, named copy. Its former
# Finder-style duplicate alias must not reappear in the runtime frame set.
python3 - <<'PY'
import hashlib, json, pathlib

state_dir = pathlib.Path("assets/reimu/eating/task_2")
manifest = json.loads((state_dir / "legacy-assets.json").read_text())
if manifest.get("legacy_assets_version") != 1:
    raise SystemExit("unsupported task_2 legacy_assets_version")
assets = manifest.get("assets") or []
if len(assets) != 1:
    raise SystemExit("task_2 legacy manifest must declare exactly one canonical asset")
entry = assets[0]
path = state_dir / entry.get("file", "")
if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != entry.get("sha256"):
    raise SystemExit("task_2 canonical legacy base is missing or digest-mismatched")
alias = state_dir / entry.get("archived_alias", "")
if alias.exists():
    raise SystemExit(f"retired task_2 legacy alias reappeared in runtime frames: {alias}")
PY

# The approved task_2 exact sequence is the published consumer source. Reuse
# the builder's fail-closed loader so digest, binding, numbering, endpoint and
# undeclared-file checks cannot drift from the production configuration.
python3 - <<'PY'
import json
from pathlib import Path
from tools import build_reimu_animations as build

config = build.load_config(Path("pets/reimu/animations/eating/animation-set.json"))
if build.state_source_mode(config, "task_2") != "exact_frames":
    raise SystemExit("production task_2 must use the approved exact_frames source")
exact = build.load_exact_frame_source(config, "task_2")
runtime = json.loads(Path("assets/reimu/eating/task_2/animation.json").read_text())
provenance = runtime.get("provenance") or {}
configured = config["states"]["task_2"]["frame_source"]
if provenance.get("source_mode") != "approved_exact_frames":
    raise SystemExit("published task_2 runtime is not bound to approved exact frames")
if provenance.get("frame_source") != configured:
    raise SystemExit("published task_2 runtime does not match the configured exact source")
if provenance.get("frame_source_sha256") != exact["manifest_sha256"]:
    raise SystemExit("published task_2 runtime exact-source manifest digest is stale")
runtime_frames = runtime.get("frames") or []
source_frames = exact["manifest"].get("frames") or []
if [frame.get("sha256") for frame in runtime_frames] != [
        frame.get("sha256") for frame in source_frames]:
    raise SystemExit("published task_2 runtime frames do not match the configured exact source")
PY

# Tier 3 is intentionally a byte-exact static source. It is a distinct native
# workload identity, not a claim that a multi-frame task_3 animation exists.
python3 - <<'PY'
import hashlib, json
from pathlib import Path

root = Path("pets/reimu/animations/eating/sources/task_3-static-v1")
manifest = json.loads((root / "source.json").read_text())
expected = "45c212c88bd39053bb351d5f7bdf8da5d1a95ca743c532232290288927a2a9ff"
if manifest.get("state_set") != "eating" or manifest.get("state") != "task_3":
    raise SystemExit("task_3 static source identity mismatch")
if manifest.get("playback") != {"fps": 8, "frame_count": 1, "loop": True}:
    raise SystemExit("task_3 static source playback mismatch")
for relative in ("base.png", "frames/frame_000.png"):
    if hashlib.sha256((root / relative).read_bytes()).hexdigest() != expected:
        raise SystemExit(f"task_3 static source digest mismatch: {relative}")
if hashlib.sha256(Path("assets/reimu/eating/task_3/base.png").read_bytes()).hexdigest() != expected:
    raise SystemExit("task_3 static source drifted from the existing Eating Set asset")
PY

# Tiers 1/3/4/5 also ship a 24-frame emote loop. Only detached emote symbols move; the
# first and last frames must be the byte-exact approved still that the static source pins.
python3 - <<'PY'
import hashlib, json
from pathlib import Path

sha = lambda path: hashlib.sha256(path.read_bytes()).hexdigest()
# Tiers 3/4/5 additionally ship face-loop packages, kept as provenance.
# All five tiers ship the eating-keyframes packages that the native shell uses: the hands and mouth move.
# Tier 2 keeps its 16-frame contract and pins the same approved still as task_2-chew-v9.
for tier, kind in [(t, "emote-loop") for t in (1, 3, 4, 5)] + [(t, "face-loop") for t in (3, 4, 5)] + [(t, "eating-keyframes") for t in (1, 2, 3, 4, 5)]:
    root = Path(f"pets/reimu/animations/eating/sources/task_{tier}-{kind}-v1")
    manifest = json.loads((root / "source.json").read_text())
    count = 16 if tier == 2 else 24
    still = sha(Path("pets/reimu/animations/eating/sources/task_2-chew-v9/base.png" if tier == 2 else f"pets/reimu/animations/eating/sources/task_{tier}-static-v1/base.png"))
    if manifest.get("state_set") != "eating" or manifest.get("state") != f"task_{tier}":
        raise SystemExit(f"task_{tier} {kind} loop identity mismatch")
    if manifest.get("playback") != {"fps": 10, "frame_count": count, "loop": True}:
        raise SystemExit(f"task_{tier} {kind} loop playback mismatch")
    frames = manifest.get("frames", [])
    if len(frames) != count or manifest["base"] != {"file": "base.png", "sha256": still} or sha(root / "base.png") != still:
        raise SystemExit(f"task_{tier} {kind} loop base drifted from the approved still")
    for index, frame in enumerate(frames):
        if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
            raise SystemExit(f"task_{tier} {kind} loop frame {index} declaration mismatch")
        if sha(root / frame["file"]) != frame["sha256"]:
            raise SystemExit(f"task_{tier} {kind} loop frame {index} digest mismatch")
    if frames[0]["sha256"] != still or frames[-1]["sha256"] != still:
        raise SystemExit(f"task_{tier} {kind} loop does not start and end on the approved still")

# The tea break shown after a round of work: 48 frames that start and end on their own rest
# pose, which is derived from (and records the digest of) the approved task_3 still.
root = Path("pets/reimu/animations/tea/sources/tea_break-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "tea" or manifest.get("state") != "tea_break":
    raise SystemExit("tea_break identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 48, "loop": True}:
    raise SystemExit("tea_break playback mismatch")
rest = sha(root / "base.png")
frames = manifest.get("frames", [])
if len(frames) != 48 or manifest["base"] != {"file": "base.png", "sha256": rest}:
    raise SystemExit("tea_break base binding mismatch")
if manifest["provenance"]["derived_from_sha256"] != sha(Path("pets/reimu/animations/eating/sources/task_3-static-v1/base.png")):
    raise SystemExit("tea_break is not derived from the approved task_3 still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"tea_break frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"tea_break frame {index} digest mismatch")
if frames[0]["sha256"] != rest or frames[-1]["sha256"] != rest:
    raise SystemExit("tea_break does not start and end on its rest pose")
# The winter kotatsu shown instead of the tea break: 48 frames that start and end on their own
# rest pose, which is derived from (and records the digest of) the tea break's rest pose.
root = Path("pets/reimu/animations/tea/sources/kotatsu_break-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "tea" or manifest.get("state") != "kotatsu_break":
    raise SystemExit("kotatsu_break identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 48, "loop": True}:
    raise SystemExit("kotatsu_break playback mismatch")
rest = sha(root / "base.png")
frames = manifest.get("frames", [])
if len(frames) != 48 or manifest["base"] != {"file": "base.png", "sha256": rest}:
    raise SystemExit("kotatsu_break base binding mismatch")
if manifest["provenance"]["derived_from_sha256"] != sha(Path("pets/reimu/animations/tea/sources/tea_break-v1/base.png")):
    raise SystemExit("kotatsu_break is not derived from the tea break rest pose")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"kotatsu_break frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"kotatsu_break frame {index} digest mismatch")
if frames[0]["sha256"] != rest or frames[-1]["sha256"] != rest:
    raise SystemExit("kotatsu_break does not start and end on its rest pose")
# The dango break shown by chance instead of the tea break in its season: 48 frames that start and end on their own
# rest pose, which is derived from (and records the digest of) the tea break's rest pose.
root = Path("pets/reimu/animations/tea/sources/dango_break-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "tea" or manifest.get("state") != "dango_break":
    raise SystemExit("dango_break identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 48, "loop": True}:
    raise SystemExit("dango_break playback mismatch")
rest = sha(root / "base.png")
frames = manifest.get("frames", [])
if len(frames) != 48 or manifest["base"] != {"file": "base.png", "sha256": rest}:
    raise SystemExit("dango_break base binding mismatch")
if manifest["provenance"]["derived_from_sha256"] != sha(Path("pets/reimu/animations/tea/sources/tea_break-v1/base.png")):
    raise SystemExit("dango_break is not derived from the tea break rest pose")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"dango_break frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"dango_break frame {index} digest mismatch")
if frames[0]["sha256"] != rest or frames[-1]["sha256"] != rest:
    raise SystemExit("dango_break does not start and end on its rest pose")
# The ice break shown by chance instead of the tea break in its season: 48 frames that start and end on their own
# rest pose, which is derived from (and records the digest of) the tea break's rest pose.
root = Path("pets/reimu/animations/tea/sources/ice_break-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "tea" or manifest.get("state") != "ice_break":
    raise SystemExit("ice_break identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 48, "loop": True}:
    raise SystemExit("ice_break playback mismatch")
rest = sha(root / "base.png")
frames = manifest.get("frames", [])
if len(frames) != 48 or manifest["base"] != {"file": "base.png", "sha256": rest}:
    raise SystemExit("ice_break base binding mismatch")
if manifest["provenance"]["derived_from_sha256"] != sha(Path("pets/reimu/animations/tea/sources/tea_break-v1/base.png")):
    raise SystemExit("ice_break is not derived from the tea break rest pose")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"ice_break frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"ice_break frame {index} digest mismatch")
if frames[0]["sha256"] != rest or frames[-1]["sha256"] != rest:
    raise SystemExit("ice_break does not start and end on its rest pose")
# The potato break shown by chance instead of the tea break in its season: 48 frames that start and end on their own
# rest pose, which is derived from (and records the digest of) the tea break's rest pose.
root = Path("pets/reimu/animations/tea/sources/potato_break-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "tea" or manifest.get("state") != "potato_break":
    raise SystemExit("potato_break identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 48, "loop": True}:
    raise SystemExit("potato_break playback mismatch")
rest = sha(root / "base.png")
frames = manifest.get("frames", [])
if len(frames) != 48 or manifest["base"] != {"file": "base.png", "sha256": rest}:
    raise SystemExit("potato_break base binding mismatch")
if manifest["provenance"]["derived_from_sha256"] != sha(Path("pets/reimu/animations/tea/sources/tea_break-v1/base.png")):
    raise SystemExit("potato_break is not derived from the tea break rest pose")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"potato_break frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"potato_break frame {index} digest mismatch")
if frames[0]["sha256"] != rest or frames[-1]["sha256"] != rest:
    raise SystemExit("potato_break does not start and end on its rest pose")
# The evening sake shown by chance instead of the tea break from seven until midnight: 48 frames that start and end on their own
# rest pose, which is derived from (and records the digest of) the tea break's rest pose.
root = Path("pets/reimu/animations/tea/sources/sake_break-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "tea" or manifest.get("state") != "sake_break":
    raise SystemExit("sake_break identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 48, "loop": True}:
    raise SystemExit("sake_break playback mismatch")
rest = sha(root / "base.png")
frames = manifest.get("frames", [])
if len(frames) != 48 or manifest["base"] != {"file": "base.png", "sha256": rest}:
    raise SystemExit("sake_break base binding mismatch")
if manifest["provenance"]["derived_from_sha256"] != sha(Path("pets/reimu/animations/tea/sources/tea_break-v1/base.png")):
    raise SystemExit("sake_break is not derived from the tea break rest pose")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"sake_break frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"sake_break frame {index} digest mismatch")
if frames[0]["sha256"] != rest or frames[-1]["sha256"] != rest:
    raise SystemExit("sake_break does not start and end on its rest pose")

# The yin-yang orbs drawn over the two busiest work tables: 49 frames that end on the first, on a transparent canvas,
# and whose recorded work tables are the packaged ones.
root = Path("pets/reimu/animations/eating/sources/yinyang_orbs-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "work_overlays" or manifest.get("state") != "yinyang_orbs":
    raise SystemExit("yinyang_orbs identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 49, "loop": True}:
    raise SystemExit("yinyang_orbs playback mismatch")
rest = sha(root / "base.png")
frames = manifest.get("frames", [])
if len(frames) != 49 or manifest["base"] != {"file": "base.png", "sha256": rest}:
    raise SystemExit("yinyang_orbs base binding mismatch")
gates = manifest["provenance"]["gates"]
if gates["pixels_overlapping_any_frame_of_the_work_tables"] != {"4": 0, "5": 0}:
    raise SystemExit("yinyang_orbs overlap the work tables")
for tier in ("4", "5"):
    if gates["work_table_sha256"][tier] != sha(Path(f"pets/reimu/animations/eating/sources/task_{tier}-eating-keyframes-v1/base.png")):
        raise SystemExit(f"yinyang_orbs were not checked against the packaged task_{tier} table")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"yinyang_orbs frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"yinyang_orbs frame {index} digest mismatch")
if frames[0]["sha256"] != rest or frames[-1]["sha256"] != rest:
    raise SystemExit("yinyang_orbs does not end on its first frame")

# The first guest, Marisa flying past the break after work: 43 frames on a transparent canvas whose first and last are the
# hold pose (the base); the visit is frames 1..41. While she hovers she never covers Reimu's face.
root = Path("pets/reimu/animations/guests/sources/marisa_flyby-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "guests" or manifest.get("state") != "marisa_flyby":
    raise SystemExit("marisa_flyby identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 43, "loop": True}:
    raise SystemExit("marisa_flyby playback mismatch")
rest = sha(root / "base.png")
frames = manifest.get("frames", [])
if len(frames) != 43 or manifest["base"] != {"file": "base.png", "sha256": rest}:
    raise SystemExit("marisa_flyby base binding mismatch")
if manifest["motion"]["visit_frames"] != [1, 41] or manifest["provenance"]["gates"]["max_face_px_covered_while_hovering"] != 0:
    raise SystemExit("marisa_flyby visit or face gate mismatch")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"marisa_flyby frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"marisa_flyby frame {index} digest mismatch")
if frames[0]["sha256"] != rest or frames[-1]["sha256"] != rest:
    raise SystemExit("marisa_flyby does not end on its first frame")

# The guest's second version, Marisa dropping in on the tea: 53 frames whose first, seated (25) and last are the seated
# scene (the base). No flight frame covers Reimu's face, no puff her eyes, and outside what the edits redrew the seated
# scene is the approved tea still.
root = Path("pets/reimu/animations/guests/sources/marisa_tea-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "guests" or manifest.get("state") != "marisa_tea":
    raise SystemExit("marisa_tea identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 53, "loop": True}:
    raise SystemExit("marisa_tea playback mismatch")
rest = sha(root / "base.png")
frames = manifest.get("frames", [])
if len(frames) != 53 or manifest["base"] != {"file": "base.png", "sha256": rest}:
    raise SystemExit("marisa_tea base binding mismatch")
gates = manifest["provenance"]["gates"]
if (manifest["motion"]["frames"]["seat"] != [0, 25, 52] or gates["max_face_px_covered_in_flight"] != 0
        or manifest["motion"]["whole_scene_frames"] != [0, 22, 23, 24, 25, 26, 27, 28, 52]
        or any(gates["eye_px_covered_by_each_puff"].values()) or gates["seat_px_changed_outside_mask"] != 0):
    raise SystemExit("marisa_tea seat, face, eye or lock gate mismatch")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"marisa_tea frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"marisa_tea frame {index} digest mismatch")
if frames[0]["sha256"] != rest or frames[25]["sha256"] != rest or frames[-1]["sha256"] != rest:
    raise SystemExit("marisa_tea does not sit on and end with its first frame")

# The work interludes: an 11-pose table (0 and 10 the base, 1-3 talisman, 4-6 offerings, 7-9 doze), nine distinct poses,
# each the approved tea still outside her upper body and the table top.
root = Path("pets/reimu/animations/eating/sources/work_interludes-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "work_actions" or manifest.get("state") != "work_interludes":
    raise SystemExit("work_interludes identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 11, "loop": True}:
    raise SystemExit("work_interludes playback mismatch")
rest = sha(root / "base.png")
frames = manifest.get("frames", [])
if len(frames) != 11 or manifest["base"] != {"file": "base.png", "sha256": rest}:
    raise SystemExit("work_interludes base binding mismatch")
gates = manifest["provenance"]["gates"]
if gates["distinct_frames"] != 9 or any(gates["px_changed_outside_upper_body_and_table_top"].values()):
    raise SystemExit("work_interludes pose or lock gate mismatch")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"work_interludes frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"work_interludes frame {index} digest mismatch")
if frames[0]["sha256"] != rest or frames[-1]["sha256"] != rest:
    raise SystemExit("work_interludes does not end on its first frame")

# The standing yawn: a four-pose table whose base and outer frames are the approved standing still.
root = Path("pets/reimu/animations/standing/sources/yawn-v2")
manifest = json.loads((root / "source.json").read_text())
standing = "4b390982469cedbc3b1a0b3792c49a686e2b87b7dda6e5ab12d7bc73cd3e75e7"
if manifest.get("state_set") != "standing_actions" or manifest.get("state") != "yawn":
    raise SystemExit("yawn identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 5, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("yawn playback or canvas mismatch")
frames = manifest.get("frames", [])
if len(frames) != 5 or manifest["base"] != {"file": "base.png", "sha256": standing} or sha(root / "base.png") != standing:
    raise SystemExit("yawn base is not the approved standing still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"yawn frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"yawn frame {index} digest mismatch")
if frames[0]["sha256"] != standing or frames[-1]["sha256"] != standing or len({f["sha256"] for f in frames}) != 4:
    raise SystemExit("yawn does not start and end on the approved standing still with three distinct poses between")

# The failure droop: the same kind of four-pose table on the approved standing still.
root = Path("pets/reimu/animations/standing/sources/droop-v2")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "standing_actions" or manifest.get("state") != "droop":
    raise SystemExit("droop identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 5, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("droop playback or canvas mismatch")
frames = manifest.get("frames", [])
if len(frames) != 5 or manifest["base"] != {"file": "base.png", "sha256": standing} or sha(root / "base.png") != standing:
    raise SystemExit("droop base is not the approved standing still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"droop frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"droop frame {index} digest mismatch")
if frames[0]["sha256"] != standing or frames[-1]["sha256"] != standing or len({f["sha256"] for f in frames}) != 4:
    raise SystemExit("droop does not start and end on the approved standing still with three distinct poses between")

# The gohei: the same kind of four-pose table on the approved standing still.
root = Path("pets/reimu/animations/standing/sources/gohei-v2")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "standing_actions" or manifest.get("state") != "gohei":
    raise SystemExit("gohei identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 5, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("gohei playback or canvas mismatch")
frames = manifest.get("frames", [])
if len(frames) != 5 or manifest["base"] != {"file": "base.png", "sha256": standing} or sha(root / "base.png") != standing:
    raise SystemExit("gohei base is not the approved standing still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"gohei frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"gohei frame {index} digest mismatch")
if frames[0]["sha256"] != standing or frames[-1]["sha256"] != standing or len({f["sha256"] for f in frames}) != 4:
    raise SystemExit("gohei does not start and end on the approved standing still with three distinct poses between")
# The stretch after work: the same kind of pose table on the approved standing still.
root = Path("pets/reimu/animations/standing/sources/stretch-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "standing_actions" or manifest.get("state") != "stretch":
    raise SystemExit("stretch identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 5, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("stretch playback or canvas mismatch")
frames = manifest.get("frames", [])
if len(frames) != 5 or manifest["base"] != {"file": "base.png", "sha256": standing} or sha(root / "base.png") != standing:
    raise SystemExit("stretch base is not the approved standing still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"stretch frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"stretch frame {index} digest mismatch")
if frames[0]["sha256"] != standing or frames[-1]["sha256"] != standing or len({f["sha256"] for f in frames}) != 4:
    raise SystemExit("stretch does not start and end on the approved standing still with three distinct poses between")
# The delight at a milestone visitor: the same kind of pose table on the approved standing still.
root = Path("pets/reimu/animations/standing/sources/delight-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "standing_actions" or manifest.get("state") != "delight":
    raise SystemExit("delight identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 5, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("delight playback or canvas mismatch")
frames = manifest.get("frames", [])
if len(frames) != 5 or manifest["base"] != {"file": "base.png", "sha256": standing} or sha(root / "base.png") != standing:
    raise SystemExit("delight base is not the approved standing still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"delight frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"delight frame {index} digest mismatch")
if frames[0]["sha256"] != standing or frames[-1]["sha256"] != standing or len({f["sha256"] for f in frames}) != 4:
    raise SystemExit("delight does not start and end on the approved standing still with three distinct poses between")
# The day's fortune (omikuji): the same kind of pose table on the approved standing still.
root = Path("pets/reimu/animations/standing/sources/omikuji-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "standing_actions" or manifest.get("state") != "omikuji":
    raise SystemExit("omikuji identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 5, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("omikuji playback or canvas mismatch")
frames = manifest.get("frames", [])
if len(frames) != 5 or manifest["base"] != {"file": "base.png", "sha256": standing} or sha(root / "base.png") != standing:
    raise SystemExit("omikuji base is not the approved standing still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"omikuji frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"omikuji frame {index} digest mismatch")
if frames[0]["sha256"] != standing or frames[-1]["sha256"] != standing or len({f["sha256"] for f in frames}) != 4:
    raise SystemExit("omikuji does not start and end on the approved standing still with three distinct poses between")
# Trying again after a failure (rebattle): the same kind of pose table on the approved standing still.
root = Path("pets/reimu/animations/standing/sources/rebattle-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "standing_actions" or manifest.get("state") != "rebattle":
    raise SystemExit("rebattle identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 5, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("rebattle playback or canvas mismatch")
frames = manifest.get("frames", [])
if len(frames) != 5 or manifest["base"] != {"file": "base.png", "sha256": standing} or sha(root / "base.png") != standing:
    raise SystemExit("rebattle base is not the approved standing still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"rebattle frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"rebattle frame {index} digest mismatch")
if frames[0]["sha256"] != standing or frames[-1]["sha256"] != standing or len({f["sha256"] for f in frames}) != 4:
    raise SystemExit("rebattle does not start and end on the approved standing still with three distinct poses between")
# The execution (Fantasy Seal): an eight-slot table whose poses 1-3 are the approved gohei poses.
root = Path("pets/reimu/animations/standing/sources/execution-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "standing_actions" or manifest.get("state") != "execution":
    raise SystemExit("execution identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 8, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("execution playback or canvas mismatch")
frames = manifest.get("frames", [])
if len(frames) != 8 or manifest["base"] != {"file": "base.png", "sha256": standing} or sha(root / "base.png") != standing:
    raise SystemExit("execution base is not the approved standing still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"execution frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"execution frame {index} digest mismatch")
gohei_frames = json.loads(Path("pets/reimu/animations/standing/sources/gohei-v2/source.json").read_text())["frames"]
if [f["sha256"] for f in frames[1:4]] != [f["sha256"] for f in gohei_frames[1:4]]:
    raise SystemExit("execution poses 1-3 are not the approved gohei poses")
if frames[0]["sha256"] != standing or frames[-1]["sha256"] != standing or len({f["sha256"] for f in frames}) < 6:
    raise SystemExit("execution does not start and end on the approved standing still with its poses between")

# The float: the same kind of four-pose table on the approved standing still.
root = Path("pets/reimu/animations/standing/sources/float-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "standing_actions" or manifest.get("state") != "float":
    raise SystemExit("float identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 4, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("float playback or canvas mismatch")
frames = manifest.get("frames", [])
if len(frames) != 4 or manifest["base"] != {"file": "base.png", "sha256": standing} or sha(root / "base.png") != standing:
    raise SystemExit("float base is not the approved standing still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"float frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"float frame {index} digest mismatch")
if frames[0]["sha256"] != standing or frames[-1]["sha256"] != standing or len({f["sha256"] for f in frames}) != 3:
    raise SystemExit("float does not start and end on the approved standing still with two distinct poses between")

# The sweep: the same kind of four-pose table on the approved standing still.
root = Path("pets/reimu/animations/standing/sources/sweep-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "standing_actions" or manifest.get("state") != "sweep":
    raise SystemExit("sweep identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 4, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("sweep playback or canvas mismatch")
frames = manifest.get("frames", [])
if len(frames) != 4 or manifest["base"] != {"file": "base.png", "sha256": standing} or sha(root / "base.png") != standing:
    raise SystemExit("sweep base is not the approved standing still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"sweep frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"sweep frame {index} digest mismatch")
if frames[0]["sha256"] != standing or frames[-1]["sha256"] != standing or len({f["sha256"] for f in frames}) != 3:
    raise SystemExit("sweep does not start and end on the approved standing still with two distinct poses between")

# The sit poses: the same kind of four-pose table on the approved standing still.
root = Path("pets/reimu/animations/standing/sources/sit-v2")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("state_set") != "standing_actions" or manifest.get("state") != "sit":
    raise SystemExit("sit identity mismatch")
if manifest.get("playback") != {"fps": 10, "frame_count": 5, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("sit playback or canvas mismatch")
frames = manifest.get("frames", [])
if len(frames) != 5 or manifest["base"] != {"file": "base.png", "sha256": standing} or sha(root / "base.png") != standing:
    raise SystemExit("sit base is not the approved standing still")
for index, frame in enumerate(frames):
    if frame["file"] != f"frames/frame_{index:03d}.png" or frame["duration_ms"] != 100:
        raise SystemExit(f"sit frame {index} declaration mismatch")
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"sit frame {index} digest mismatch")
if frames[0]["sha256"] != standing or frames[-1]["sha256"] != standing or len({f["sha256"] for f in frames}) != 4:
    raise SystemExit("sit does not start and end on the approved standing still with three distinct poses between")

# The night sleep: the selected sleep drawing and its three transition poses, as five pose slots.
root = Path("pets/reimu/animations/sleep/sources/night_sleep-v2")
manifest = json.loads((root / "source.json").read_text())
selected = "b05094adf0232c544f741408b7d6e969e49a6ea2c98fd60afa49244e96ecdb5a"
if manifest.get("state_set") != "night_sleep" or manifest.get("state") != "relay":
    raise SystemExit("night sleep identity mismatch")
if manifest.get("playback") != {"fps": 5, "frame_count": 6, "loop": True} or manifest.get("canvas") != {"width": 1254, "height": 1254}:
    raise SystemExit("night sleep playback or canvas mismatch")
if manifest["base"] != {"file": "base.png", "sha256": selected} or sha(root / "base.png") != selected:
    raise SystemExit("night sleep base is not the selected sleep drawing")
slots = ["base.png", "poses/awake.png", "poses/yawn.png", "poses/drowsy.png", "poses/breath.png", "base.png"]
frames = manifest.get("frames", [])
if [frame["file"] for frame in frames] != slots or any(frame["duration_ms"] != 200 for frame in frames):
    raise SystemExit("night sleep pose slots mismatch")
for frame in frames:
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"night sleep {frame['file']} digest mismatch")
if len({frame["sha256"] for frame in frames}) != 5:
    raise SystemExit("night sleep needs five distinct drawings")

# The display-bridge smoke: four digest-pinned drawings, labelled as a display bridge.
root = Path("pets/reimu/effects/poof-v1")
manifest = json.loads((root / "source.json").read_text())
if manifest.get("kind") != "display_bridge" or manifest.get("name") != "poof" or manifest.get("canvas") != 596:
    raise SystemExit("poof identity mismatch")
if [f["file"] for f in manifest.get("frames", [])] != [f"frames/puff_{i}.png" for i in range(4)]:
    raise SystemExit("poof frame declaration mismatch")
for frame in manifest["frames"]:
    if sha(root / frame["file"]) != frame["sha256"]:
        raise SystemExit(f"poof {frame['file']} digest mismatch")
PY

node --experimental-default-type=module tools/test_app_runtime.mjs >/dev/null
python3 -m unittest tools.test_import_reimu_task2_chew_v7 >/dev/null
python3 -m unittest tools.test_import_reimu_task2_chew_v9 >/dev/null

# Layered sources are authored, never generated at runtime: the layered tree
# may contain only PNGs (plus documentation), and layer-set layer ids must be
# unique with unique z-order.
python3 - <<'PY'
import json, pathlib, sys

layer_set = json.loads(pathlib.Path("pets/reimu/layers/eating/layer-set.json").read_text())
ids = [layer["id"] for layer in layer_set["layers"]]
zs = [layer["z"] for layer in layer_set["layers"]]
failures = []
if len(set(ids)) != len(ids):
    failures.append("layer-set has duplicate layer ids")
if len(set(zs)) != len(zs):
    failures.append("layer-set has duplicate z-order values")
if layer_set.get("reference_canvas") != {"width": 596, "height": 596}:
    failures.append("layer-set reference_canvas must stay 596x596")
for path in pathlib.Path("assets/reimu/layered").rglob("*"):
    if path.is_file() and path.suffix not in (".png",) and path.name not in ("README.md", ".gitkeep"):
        failures.append(f"unexpected file in layered source tree: {path}")
for failure in failures:
    print(f"layered contract check failed: {failure}", file=sys.stderr)
sys.exit(1 if failures else 0)
PY

# Runtime manifest integrity: version, contiguous frame numbering, frame files
# present with matching digests, reduced-motion frame declared, and the
# immutable source binding (base.png or the state's authored layer PNGs).
python3 - <<'PY'
import hashlib, json, pathlib, sys
from tools.check_reimu_layer_assets import validate_runtime_source

def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

failures = []
for state in ["idle", "task_1", "task_2", "task_3", "task_4", "task_5"]:
    state_dir = pathlib.Path("assets/reimu/eating") / state
    manifest = json.loads((state_dir / "animation.json").read_text())
    if manifest.get("manifest_version") != 1:
        failures.append(f"{state}: unsupported manifest_version")
        continue
    if manifest.get("state") != state:
        failures.append(f"{state}: manifest state mismatch: {manifest.get('state')}")
    if manifest.get("character") != "reimu" or manifest.get("state_set") != "eating":
        failures.append(f"{state}: manifest character/state_set binding mismatch")
    if (state_dir / ".publish-recovery.json").exists():
        failures.append(f"{state}: unresolved publish recovery marker present")
    frames = manifest.get("frames") or []
    if not frames:
        failures.append(f"{state}: manifest declares no frames")
        continue
    for index, frame in enumerate(frames):
        expected_name = f"frames/frame_{index:03d}.png"
        if frame.get("file") != expected_name:
            failures.append(f"{state}: frame {index} is {frame.get('file')!r}, want {expected_name!r}")
            continue
        frame_path = state_dir / frame["file"]
        if not frame_path.is_file():
            failures.append(f"{state}: missing frame file {frame['file']}")
        elif sha256(frame_path) != frame.get("sha256"):
            failures.append(f"{state}: frame digest mismatch for {frame['file']}")
        if not isinstance(frame.get("duration_ms"), int) or frame["duration_ms"] <= 0:
            failures.append(f"{state}: frame {index} has invalid duration_ms")
    declared = {frame.get("file") for frame in frames}
    actual = {f"frames/{p.name}" for p in (state_dir / "frames").glob("*.png")}
    if actual - declared:
        failures.append(f"{state}: undeclared frame files: {sorted(actual - declared)}")
    reduced = (manifest.get("reduced_motion") or {}).get("frame")
    if reduced not in declared:
        failures.append(f"{state}: reduced_motion.frame not among declared frames")
    source = manifest.get("source") or {}
    failures.extend(f"{state}: {error}" for error in
                    validate_runtime_source(source, state, pathlib.Path.cwd()))

for failure in failures:
    print(f"animation manifest check failed: {failure}", file=sys.stderr)
sys.exit(1 if failures else 0)
PY

echo "repository scaffold checks passed"
