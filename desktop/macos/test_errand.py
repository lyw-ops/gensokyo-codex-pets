"""Compile and run the 「帮我办事」 handoff rules against a scripted Skydive. No UI, no accessibility call, no pasteboard."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parent
with tempfile.TemporaryDirectory(prefix='reimu-errand-tests-') as tmp:
    tmp = Path(tmp)
    (tmp / 'main.swift').write_bytes((root / 'test_errand.swift').read_bytes())
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', str(root / 'Errand.swift'),
                    str(tmp / 'main.swift'), '-o', str(tmp / 'tests')], check=True)
    subprocess.run([str(tmp / 'tests')], check=True)
