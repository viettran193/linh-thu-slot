#!/usr/bin/env python3
"""Decode Linh Thu Slot monster/boss pixel sprites from .b64 to PNG."""
import base64, hashlib, pathlib, sys
ROOT = pathlib.Path(__file__).resolve().parents[2]
DIR = ROOT / "assets/sprites/monsters_pixel"
EXPECTED = {'tieu-yeu': 'e6e73dcd93ec07d2978323372b7139c975574f27c3645fd2779cbff11c358be1', 'ho-ly': '38e169a5b89f80e743fe388de499ab5bdb01bfecba84ed0d11a6b3c64fdb02f5', 'thach-tinh': 'e0cc6a7275d3fd1ac3785d4e0fc73a38f1f3c228d5a3cbc044056e1d0d396c8a', 'nien-thu': '9f25ced3e40a823031d5a8367e26e946a8be6d8f4067ecbf3815aaf0d586d831'}
for name, sha in EXPECTED.items():
    data = base64.b64decode((DIR / f"{name}.png.b64").read_text())
    actual = hashlib.sha256(data).hexdigest()
    if actual != sha:
        sys.exit(f"SHA256 mismatch for {name}: {actual} != {sha}")
    (DIR / f"{name}.png").write_bytes(data)
    print(f"OK {name}.png {len(data)} bytes")
