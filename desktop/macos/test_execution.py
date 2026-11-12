"""Verify the optional execution pose table and its fail-safe fallback."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


binary = Path(sys.argv[1]).resolve()
source = binary.parent.parent / "Resources/Execution"
checks = []


def validate(root=source):
    run = subprocess.run(
        [str(binary), "--validate-assets", "--execution-root", str(root)],
        capture_output=True,
        text=True,
        check=True,
    )
    return json.loads(run.stdout)


def others_intact(result):
    return (result["standing_frames"] == 140 and result["frames"] == 40
            and result["yawn_reason"] == "none" and result["droop_reason"] == "none" and result["gohei_reason"] == "none"
            and all(result[f"work_tier_{tier}_reason"] == "none" for tier in range(1, 6)))


result = validate()
assert result["execution_frames"] == 8 and result["execution_reason"] == "none"
checks.append("native loader accepts the pinned eight-slot execution table")

with tempfile.TemporaryDirectory(prefix="reimu-execution-qa-") as temp:
    root = Path(temp) / "Execution"
    for label, damage in [
        ("damaged pose", lambda: (root / "frames/frame_005.png").write_bytes(b"damaged frame")),
        ("manifest identity or digest mismatch", lambda: (root / "source.json").write_text("{}")),
        ("missing base", lambda: (root / "base.png").unlink()),
    ]:
        shutil.rmtree(root, ignore_errors=True)
        shutil.copytree(source, root)
        damage()
        result = validate(root)
        assert result["execution_frames"] == 1 and result["execution_reason"] != "none", label
        assert others_intact(result), label
        checks.append(f"{label} disables only the execution")

print(json.dumps({"status": "pass", "count": len(checks), "checks": checks}, indent=2))
