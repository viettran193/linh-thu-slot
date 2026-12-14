# Linh Thu Slot relic pixel icons

An Hoa, Tran Do, Linh Dan: 128x128 transparent PNG, hard alpha, shared 40-color palette.

Stored as `.png.b64` because the GitHub connector cannot upload binary files. After pulling:

```bash
python3 tools/decode_relic_sprites.py
```

Godot import: Filter = Nearest, Mipmaps = off. Scale by whole numbers only; keep Tran Do aspect ratio.
