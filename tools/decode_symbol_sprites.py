#!/usr/bin/env python3
"""Decode the 5 Linh Thu Slot pixel symbols from .b64 to PNG (GitHub connector cannot push binary)."""
import base64, hashlib, pathlib, sys
ROOT = pathlib.Path(__file__).resolve().parents[2]
DIR = ROOT / "assets/sprites/symbols_pixel"
EXPECTED = {'thanh-long': '3c9a27d0d2686a7a59bd81c0a1cf63c2f5c0eb938e1892a488f241ff0889a711', 'huyen-vu': '514085400f5da20a4d32d3d8aa3d2ae1ffad70aa9aafb7c35fa501ff8470436b', 'chu-tuoc': '88a7cf3e26f59caac2b232e0348636e466b40748fe122b1c17c7d7488510d8e1', 'ky-lan': 'fdc1d7fdb35307f402af047e094fd4fd98fa22e9c641093d7729614182873d06', 'linh-chau': '10dfb4626557f01e6afd9346a85bdedabfd54eb883b978a7a05638ffa458fc8e'}
for name, sha in EXPECTED.items():
    data = base64.b64decode((DIR / f"{name}.png.b64").read_text())
    actual = hashlib.sha256(data).hexdigest()
    if actual != sha:
        sys.exit(f"SHA256 mismatch for {name}: {actual} != {sha}")
    (DIR / f"{name}.png").write_bytes(data)
    print(f"OK {name}.png {len(data)} bytes")
