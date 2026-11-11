"""Verify the optional display-bridge smoke package and its fail-safe fallback."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


binary = Path(sys.argv[1]).resolve()
source = binary.parent.parent / "Resources/Poof"
checks = []


def validate(root=source):
    run = subprocess.run(
        [str(binary), "--validate-assets", "--poof-root", str(root)],
        capture_output=True,
        text=True,
        check=True,
    )
    return json.loads(run.stdout)


def others_intact(result):
    return (result["standing_frames"] == 140 and result["frames"] == 40 and result["tea_break_reason"] == "none"
            and all(result[f"work_tier_{tier}_reason"] == "none" for tier in range(1, 6)))


result = validate()
assert result["poof_frames"] == 4 and result["poof_reason"] == "none"
checks.append("native loader accepts the pinned four-drawing smoke package")

with tempfile.TemporaryDirectory(prefix="reimu-poof-qa-") as temp:
    root = Path(temp) / "Poof"
    for label, damage in [
        ("damaged drawing", lambda: (root / "frames/puff_1.png").write_bytes(b"damaged frame")),
        ("manifest digest mismatch", lambda: (root / "source.json").write_text("{}")),
        ("missing drawing", lambda: (root / "frames/puff_3.png").unlink()),
    ]:
        shutil.rmtree(root, ignore_errors=True)
        shutil.copytree(source, root)
        damage()
        result = validate(root)
        assert result["poof_frames"] == 0 and result["poof_reason"] != "none", label
        assert others_intact(result), label
        checks.append(f"{label} disables only the smoke bridge")

print(json.dumps({"status": "pass", "count": len(checks), "checks": checks}, indent=2))
