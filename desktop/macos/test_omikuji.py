"""Verify the optional omikuji pose table and its fail-safe fallback."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


binary = Path(sys.argv[1]).resolve()
source = binary.parent.parent / "Resources/Omikuji"
checks = []


def validate(root=source):
    run = subprocess.run(
        [str(binary), "--validate-assets", "--omikuji-root", str(root)],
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
assert result["omikuji_frames"] == 5 and result["omikuji_reason"] == "none"
checks.append("native loader accepts the pinned five-slot omikuji table")

with tempfile.TemporaryDirectory(prefix="reimu-omikuji-qa-") as temp:
    root = Path(temp) / "Omikuji"
    for label, damage in [
        ("damaged pose", lambda: (root / "frames/frame_002.png").write_bytes(b"damaged frame")),
        ("manifest identity or digest mismatch", lambda: (root / "source.json").write_text("{}")),
        ("missing base", lambda: (root / "base.png").unlink()),
    ]:
        shutil.rmtree(root, ignore_errors=True)
        shutil.copytree(source, root)
        damage()
        result = validate(root)
        assert result["omikuji_frames"] == 1 and result["omikuji_reason"] != "none", label
        assert others_intact(result), label
        checks.append(f"{label} disables only the omikuji")

print(json.dumps({"status": "pass", "count": len(checks), "checks": checks}, indent=2))
