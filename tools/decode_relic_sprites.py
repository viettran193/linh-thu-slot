#!/usr/bin/env python3
"""Decode Linh Thu Slot relic pixel icons from .b64 to PNG. Verifies all checksums before writing."""
import base64, hashlib, pathlib, sys
ROOT = pathlib.Path(__file__).resolve().parents[1]
DIR = ROOT / "assets/sprites/relics_pixel"
EXPECTED = {'an-hoa': 'd7da5e4718d92f8f221b5400041d9f592bd8a46a23f2aec59bf2dbee872452d6', 'tran-do': 'a85b0ae1f5d4e205a1844a2519d43ed0f0edffc3ac401f4e303593f238c582cc', 'linh-dan': '5e0590410d9e19cb99bbf5ae78880d6b1a633ae1a129c18c107f58fe75e7219a'}
decoded = {}
for name, sha in EXPECTED.items():
    data = base64.b64decode((DIR / f"{name}.png.b64").read_text())
    actual = hashlib.sha256(data).hexdigest()
    if actual != sha:
        sys.exit(f"SHA256 mismatch for {name}: {actual} != {sha}")
    decoded[name] = data
for name, data in decoded.items():
    (DIR / f"{name}.png").write_bytes(data)
    print(f"OK {name}.png {len(data)} bytes")
