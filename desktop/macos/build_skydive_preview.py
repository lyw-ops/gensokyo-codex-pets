#!/usr/bin/env python3
"""Build 「灵梦桌宠 1.60 预览.app」, the standalone Skydive 「帮我办事」 preview, into the ignored build/ directory.

The installed 1.59 app is only read: its already-packed Resources are copied byte for byte and its
Info.plist is the starting point, so the pinned PetFramePatches and every resource digest stay valid and
nothing is packed twice. Only the executable (compiled from this directory), the identity keys and the signature
are new. Nothing is installed; ~/Applications is never written.
"""
import argparse, hashlib, json, plistlib, shutil, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
INSTALLED = Path.home() / 'Applications/灵梦桌宠.app'
DEFAULT_OUT = HERE.parents[1] / 'build/reimu-1.60-skydive-preview'
EXECUTABLE = 'ReimuPetSkydivePreview'
BUNDLE_ID = 'local.reimu.onigiri.preview.skydive160'
SOURCES = ['main', 'WorkStatus', 'PendingRequests', 'PetBehavior', 'StatusBubble', 'SpeechBalloon', 'MacOps', 'Dot',
           'FramePatches', 'Errand', 'Skydive', 'ErrandPanel']


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def tree(root):
    """One digest over every file's relative path and bytes."""
    total = hashlib.sha256()
    for path in sorted(p for p in Path(root).rglob('*') if p.is_file()):
        total.update(str(path.relative_to(root)).encode() + b'\0' + bytes.fromhex(sha(path)))
    return total.hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--out', type=Path, default=DEFAULT_OUT, help='Directory the preview app is written to; never ~/Applications')
    out = parser.parse_args().out.resolve()
    assert Path.home() / 'Applications' not in [out, *out.parents], 'the preview is never built into ~/Applications'
    APP = out / '灵梦桌宠 1.60 预览.app'
    base = plistlib.loads((INSTALLED / 'Contents/Info.plist').read_bytes())
    assert (base['CFBundleShortVersionString'], base['CFBundleVersion']) == ('1.59', '61'), 'expected the installed 1.59 / build 61'
    assert 'PetFramePatches' in base, 'the installed app is not frame-packed'
    before = tree(INSTALLED)
    if APP.exists():
        # Quit a running preview first: this replaces its bundle.
        shutil.rmtree(APP)
    (APP / 'Contents/MacOS').mkdir(parents=True)
    shutil.copytree(INSTALLED / 'Contents/Resources', APP / 'Contents/Resources', copy_function=shutil.copyfile)
    info = dict(base)
    info.update(CFBundleIdentifier=BUNDLE_ID, CFBundleName='灵梦桌宠 1.60 预览', CFBundleDisplayName='灵梦桌宠 1.60 预览',
                CFBundleExecutable=EXECUTABLE, CFBundleShortVersionString='1.60', CFBundleVersion='62',
                PetPreviewBuild=True, PetSkydivePreview=True, PetLogDirectory='ReimuPetSkydivePreview')
    assert info['NSHumanReadableCopyright'] == '非官方东方同人，本地示例。'
    (APP / 'Contents/Info.plist').write_bytes(plistlib.dumps(info))
    binary = APP / 'Contents/MacOS' / EXECUTABLE
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-O', '-target', 'arm64-apple-macosx13.0',
                    *[str(HERE / (name + '.swift')) for name in SOURCES], '-o', str(binary),
                    '-framework', 'AppKit', '-framework', 'CryptoKit'], check=True)
    subprocess.run(['xattr', '-cr', str(APP)], check=True)
    subprocess.run(['codesign', '--force', '--sign', '-', '--timestamp=none', str(APP)], check=True)
    subprocess.run(['codesign', '--verify', '--deep', '--strict', str(APP)], check=True)
    assert tree(APP / 'Contents/Resources') == tree(INSTALLED / 'Contents/Resources'), 'resources differ from the installed app'
    assert tree(INSTALLED) == before, 'the installed app changed during the build'
    changed = sorted(k for k in set(base) | set(info) if base.get(k) != info.get(k))
    print(json.dumps({'app': str(APP), 'bundle_id': BUNDLE_ID, 'executable': EXECUTABLE, 'executable_sha256': sha(binary),
                      'resources_tree_sha256': tree(APP / 'Contents/Resources'), 'installed_tree_sha256': before,
                      'info_keys_changed': changed}, ensure_ascii=False, indent=1))


if __name__ == '__main__':
    sys.exit(main())
