"""Verify the optional kotatsu native package and its fail-safe fallback."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


binary = Path(sys.argv[1]).resolve()
source = binary.parent.parent / "Resources/Kotatsu"
checks = []


def validate(root=source):
    run = subprocess.run(
        [str(binary), "--validate-assets", "--kotatsu-root", str(root)],
        capture_output=True,
        text=True,
        check=True,
    )
    return json.loads(run.stdout)


def others_intact(result):
    return (result["standing_frames"] == 140 and result["frames"] == 40
            and result["tea_break_reason"] == "none"
            and all(result[f"work_tier_{tier}_reason"] == "none" for tier in range(1, 6)))


result = validate()
assert result["kotatsu_frames"] == 48
assert abs(result["kotatsu_duration"] - 4.8) < 1e-9
assert result["kotatsu_reason"] == "none"
checks.append("native loader accepts the pinned 48-frame kotatsu_break package")

with tempfile.TemporaryDirectory(prefix="reimu-kotatsu-qa-") as temp:
    root = Path(temp) / "Kotatsu"
    for label, damage in [
        ("damaged first frame", lambda: (root / "frames/frame_000.png").write_bytes(b"damaged frame")),
        ("damaged mid-loop frame", lambda: (root / "frames/frame_020.png").write_bytes(b"damaged frame")),
        ("manifest identity or digest mismatch", lambda: (root / "source.json").write_text("{}")),
        ("missing base", lambda: (root / "base.png").unlink()),
    ]:
        shutil.rmtree(root, ignore_errors=True)
        shutil.copytree(source, root)
        damage()
        result = validate(root)
        assert result["kotatsu_frames"] == 1 and result["kotatsu_reason"] != "none", label
        assert others_intact(result), label
        checks.append(f"{label} degrades only the kotatsu, back to the tea break")

print(json.dumps({"status": "pass", "count": len(checks), "checks": checks}, indent=2))
