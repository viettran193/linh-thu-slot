# Prompt Bước 10 (bản cập nhật) — Linh Thú Slot: thay toàn bộ emoji bằng sprite pixel art

Đưa prompt này cho omp agent trên MacBook, project tại `/Users/eddie/linh-thu-slot` (Godot 4.4). Bản này thay thế prompt Bước 10 cũ: nay đã có đủ sprite cho cả 5 symbol lẫn 3 quái + boss, tích hợp một lượt, không còn emoji nào trong trận.

## Chuẩn bị (chạy trước, trong thư mục project)

```bash
git pull
python3 tools/decode_symbol_sprites.py
python3 tools/decode_monster_sprites.py
```

Hai script giải mã các file `.png.b64` trên repo thành PNG thật và kiểm tra SHA-256. Sau khi chạy phải có:

- `assets/sprites/symbols_pixel/` — 5 sprite 128×128: `thanh-long.png`, `huyen-vu.png`, `chu-tuoc.png`, `ky-lan.png`, `linh-chau.png` (+ `palette.txt`, palette chung 38 màu)
- `assets/sprites/monsters_pixel/` — `tieu-yeu.png`, `ho-ly.png`, `thach-tinh.png` (128×128) và `nien-thu.png` (192×192, boss khổ lớn hơn) (+ `palette.txt`, palette chung 36 màu)

Tất cả nền trong suốt, alpha cứng (chỉ 0 hoặc 255), đã chuẩn hoá pixel art thật. Không vẽ lại, không mua thêm asset. Lưu ý đã biết và chấp nhận: Hồ Ly chưa đủ 9 đuôi, Thạch Tinh quay thẳng mặt — giữ nguyên, không tự sửa art.

## Việc cần làm

1. **Import đúng kiểu pixel art:** Filter = Nearest cho cả 9 texture (hoặc `texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST` trên node hiển thị), tắt Mipmaps, không dùng Linear. Ưu tiên hiển thị ở scale nguyên lần (×1, ×2, ×3); tránh scale lẻ làm pixel chỗ dày chỗ mỏng. Nếu layout hiện tại buộc phải scale lẻ, giữ Nearest và báo lại chỗ đó.
2. **Ô slot:** mỗi ô hiển thị sprite symbol theo symbol của ô, thay emoji + ô màu. Giữ nền ô tối để Huyền Vũ (xám, viền sáng) đọc rõ.
3. **Đội hình:** linh thú trong đội (board cap 6) dùng cùng sprite symbol theo loại, thay emoji. Máu/cấp/Imprint hiển thị như cũ.
4. **Quái thường:** Tiểu Yêu / Hồ Ly / Thạch Tinh hiển thị sprite tương ứng trong `monsters_pixel/`, thay emoji. Sprite quái đã căn đáy với lề 4px — neo theo đáy (bottom-center) để khi đổi quái qua các wave, chân quái không nhảy vị trí.
5. **Boss Niên Thú:** dùng `nien-thu.png` 192×192. Kiểm tra cách game đang phóng to boss hiện tại (hiệu ứng boss 2x size): sprite boss đã lớn sẵn 1,5× quái thường, nên chỉnh scale hiển thị sao cho boss cuối cùng to hơn quái thường rõ rệt (khoảng 1,5–2× chiều cao) nhưng không tràn khung/che thanh máu boss; đừng nhân chồng 1,5× của sprite với 2× cũ thành quá khổ. Giữ nguyên BOSS HP bar, banner/flash/shake khi boss xuất hiện, Roar và Enrage.
6. **Giữ nguyên mọi luật chơi:** không sửa trọng số symbol (Thanh Long/Huyền Vũ/Chu Tước .25, Kỳ Lân .23, Linh Châu .02), hidden luck, pity, sát thương, máu, giá nâng cấp, Pháp Bảo, kỹ năng, cấu trúc save. Đây là bước thay hình, không đổi cân bằng.
7. **Animation hiện có chạy trên sprite:** cuộn quay, highlight đường thắng, lao lên đánh, chớp/rung khi trúng đòn, số sát thương bay (nếu Bước 9 đã làm) — áp lên node sprite thay vì emoji, kể cả phía quái/boss. Tránh xoay sprite bằng tween (phá lưới pixel); lao lên đánh chỉ dịch chuyển vị trí.
8. Sprite nào không load được thì fallback về emoji cũ của nó, không crash.

## Kiểm tra sau khi build

- Mở game: 5 symbol đúng hình trong ô slot, pixel sắc nét không nhòe, Huyền Vũ đọc rõ trên nền tối.
- Quay vài lượt: sprite cuộn và dừng đúng ô, không méo tỷ lệ, các con cùng cỡ nhìn.
- Thắng 1 đường: highlight đúng ô thắng, ô còn lại mờ như cũ.
- Đội hình có linh thú: sprite thay emoji, máu/cấp đúng.
- Đánh qua ít nhất 3 wave để thấy đủ Tiểu Yêu, Hồ Ly, Thạch Tinh bằng sprite, chân quái đứng yên một chỗ khi đổi quái.
- Tới wave boss (wave 5): Niên Thú hiện sprite lớn, không tràn khung, HP bar/banner/Roar/Enrage vẫn chạy.
- Không hồi quy: tỉ lệ thắng Wild 2% tắt hidden-luck vẫn khoảng 45–47%; `tests/rules.gd` và `tests/save.gd` đều đạt; save cũ load được, Continue giữ nguyên wave/coins/relics/đội hình.
- Export lại bản web vào `web/` + copy sang `docs/`, commit + push lên `main` để GitHub Pages cập nhật, báo lại commit hash và bất kỳ chỗ nào phải scale lẻ.
