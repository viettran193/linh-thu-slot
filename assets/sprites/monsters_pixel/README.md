# Linh Thu Slot monster/boss pixel sprites

Tieu Yeu, Ho Ly, Thach Tinh: 128x128. Nien Thu boss: 192x192. Transparent PNG, hard alpha, shared 36-color palette.

Stored as `.png.b64` because the GitHub connector cannot upload binary files. After pulling:

```bash
python3 tools/decode_monster_sprites.py
```

Godot import: Filter = Nearest, Mipmaps = off. Scale by whole numbers only.
