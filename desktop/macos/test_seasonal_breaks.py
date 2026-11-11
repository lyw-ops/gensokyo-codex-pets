"""Verify the optional break packages (dango, ice, potato and the evening sake) and their fail-safe fallback to the tea break."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

binary = Path(sys.argv[1]).resolve()
checks = []


def validate(name, root):
    run = subprocess.run([str(binary), "--validate-assets", f"--break-{name}-root", str(root)], capture_output=True, text=True, check=True)
    return json.loads(run.stdout)


def others_intact(result, name):
    return (result["standing_frames"] == 140 and result["frames"] == 40 and result["tea_break_reason"] == "none"
            and all(result[f"{other}_reason"] == "none" for other in ("dango", "ice", "potato", "sake", "kotatsu") if other != name)
            and all(result[f"work_tier_{tier}_reason"] == "none" for tier in range(1, 6)))


for name, folder in (("dango", "BreakDango"), ("ice", "BreakIce"), ("potato", "BreakPotato"), ("sake", "BreakSake")):
    source = binary.parent.parent / "Resources" / folder
    result = validate(name, source)
    assert result[f"{name}_frames"] == 48 and result[f"{name}_reason"] == "none", name
    checks.append(f"native loader accepts the pinned 48-frame {name}_break package")
    with tempfile.TemporaryDirectory(prefix=f"reimu-{name}-qa-") as temp:
        root = Path(temp) / folder
        for label, damage in [
            ("damaged first frame", lambda: (root / "frames/frame_000.png").write_bytes(b"damaged frame")),
            ("damaged mid-loop frame", lambda: (root / "frames/frame_020.png").write_bytes(b"damaged frame")),
            ("manifest identity or digest mismatch", lambda: (root / "source.json").write_text("{}")),
            ("missing base", lambda: (root / "base.png").unlink()),
        ]:
            shutil.rmtree(root, ignore_errors=True)
            shutil.copytree(source, root)
            damage()
            result = validate(name, root)
            assert result[f"{name}_frames"] == 1 and result[f"{name}_reason"] != "none", (name, label)
            assert others_intact(result, name), (name, label)
            checks.append(f"{name}: {label} degrades only that break, back to the tea")

print(json.dumps({"status": "pass", "count": len(checks), "checks": checks}, indent=2))
