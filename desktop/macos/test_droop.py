"""Verify the optional failure-droop pose table and its fail-safe fallback."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


binary = Path(sys.argv[1]).resolve()
source = binary.parent.parent / "Resources/Droop"
checks = []


def validate(root=source):
    run = subprocess.run(
        [str(binary), "--validate-assets", "--droop-root", str(root)],
        capture_output=True,
        text=True,
        check=True,
    )
    return json.loads(run.stdout)


def others_intact(result):
    return (result["standing_frames"] == 140 and result["frames"] == 40
            and result["yawn_reason"] == "none"
            and all(result[f"work_tier_{tier}_reason"] == "none" for tier in range(1, 6)))


result = validate()
assert result["droop_frames"] == 5 and result["droop_reason"] == "none"
checks.append("native loader accepts the pinned five-slot droop table")

with tempfile.TemporaryDirectory(prefix="reimu-droop-qa-") as temp:
    root = Path(temp) / "Droop"
    for label, damage in [
        ("damaged pose", lambda: (root / "frames/frame_002.png").write_bytes(b"damaged frame")),
        ("manifest identity or digest mismatch", lambda: (root / "source.json").write_text("{}")),
        ("missing base", lambda: (root / "base.png").unlink()),
    ]:
        shutil.rmtree(root, ignore_errors=True)
        shutil.copytree(source, root)
        damage()
        result = validate(root)
        assert result["droop_frames"] == 1 and result["droop_reason"] != "none", label
        assert others_intact(result), label
        checks.append(f"{label} disables only the droop")

print(json.dumps({"status": "pass", "count": len(checks), "checks": checks}, indent=2))
