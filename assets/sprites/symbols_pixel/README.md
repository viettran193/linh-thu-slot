# Linh Thu Slot pixel symbols

128x128 transparent PNG symbols, shared 38-color palette, hard alpha.

The PNGs are stored as `.png.b64` because the GitHub connector used to push them cannot upload binary files. After pulling, run:

```bash
python3 tools/decode_symbol_sprites.py
```

This writes thanh-long.png, huyen-vu.png, chu-tuoc.png, ky-lan.png and linh-chau.png in this directory and verifies SHA-256.

Godot import: Filter = Nearest, Mipmaps = off. Scale by whole numbers only.
