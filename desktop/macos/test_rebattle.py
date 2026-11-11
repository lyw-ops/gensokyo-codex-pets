"""Verify the optional rebattle pose table and its fail-safe fallback."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


binary = Path(sys.argv[1]).resolve()
source = binary.parent.parent / "Resources/Rebattle"
checks = []


def validate(root=source):
    run = subprocess.run(
        [str(binary), "--validate-assets", "--rebattle-root", str(root)],
        capture_output=True,
        text=True,
        check=True,
    )
    return json.loads(run.stdout)


def others_intact(result):
    return (result["standing_frames"] == 140 and result["frames"] == 40
            and result["yawn_reason"] == "none" and result["droop_reason"] == "none"
            and all(result[f"work_tier_{tier}_reason"] == "none" for tier in range(1, 6)))


result = validate()
assert result["rebattle_frames"] == 5 and result["rebattle_reason"] == "none"
checks.append("native loader accepts the pinned five-slot rebattle table")

with tempfile.TemporaryDirectory(prefix="reimu-rebattle-qa-") as temp:
    root = Path(temp) / "Rebattle"
    for label, damage in [
        ("damaged pose", lambda: (root / "frames/frame_002.png").write_bytes(b"damaged frame")),
        ("manifest identity or digest mismatch", lambda: (root / "source.json").write_text("{}")),
        ("missing base", lambda: (root / "base.png").unlink()),
    ]:
        shutil.rmtree(root, ignore_errors=True)
        shutil.copytree(source, root)
        damage()
        result = validate(root)
        assert result["rebattle_frames"] == 1 and result["rebattle_reason"] != "none", label
        assert others_intact(result), label
        checks.append(f"{label} disables only the rebattle")

print(json.dumps({"status": "pass", "count": len(checks), "checks": checks}, indent=2))
