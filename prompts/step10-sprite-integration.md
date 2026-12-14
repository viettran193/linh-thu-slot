# Prompt Bước 10 v3 — Linh Thú Slot: thay toàn bộ emoji bằng sprite pixel art (gồm Pháp Bảo)

Đưa prompt này cho omp agent trên MacBook, project tại `/Users/eddie/linh-thu-slot` (Godot 4.4). Bản v3 này thay thế prompt Bước 10 v2: nay đã có đủ sprite cho 5 symbol, 3 quái + boss và 3 icon Pháp Bảo, tích hợp một lượt, không còn emoji nào trong trận hay màn chọn Pháp Bảo.

## Chuẩn bị (chạy trước, trong thư mục project)

```bash
git pull
python3 tools/decode_symbol_sprites.py
python3 tools/decode_monster_sprites.py
python3 tools/decode_relic_sprites.py
```

Ba script giải mã các file `.png.b64` trên repo thành PNG thật và kiểm tra SHA-256. Sau khi chạy phải có:

- `assets/sprites/symbols_pixel/` — 5 sprite 128×128: `thanh-long.png`, `huyen-vu.png`, `chu-tuoc.png`, `ky-lan.png`, `linh-chau.png` (+ `palette.txt`, palette chung 38 màu)
- `assets/sprites/monsters_pixel/` — `tieu-yeu.png`, `ho-ly.png`, `thach-tinh.png` (128×128) và `nien-thu.png` (192×192, boss khổ lớn hơn) (+ `palette.txt`, palette chung 36 màu)
- `assets/sprites/relics_pixel/` — 3 icon Pháp Bảo 128×128: `an-hoa.png`, `tran-do.png`, `linh-dan.png` (+ `palette.txt`, palette chung 40 màu)

Tất cả nền trong suốt, alpha cứng (chỉ 0 hoặc 255), đã chuẩn hoá pixel art thật. Không vẽ lại, không mua thêm asset. Lưu ý đã biết và chấp nhận: Hồ Ly chưa đủ 9 đuôi, Thạch Tinh quay thẳng mặt, Trận Đồ khổ ngang (nội dung 120×80 trong ô 128), viên Linh Đan nhỏ so với hộp, Ấn Hỏa có đầu lửa nhỏ trên đỉnh — giữ nguyên, không tự sửa art.

## Việc cần làm

1. **Import đúng kiểu pixel art:** Filter = Nearest cho cả 12 texture (hoặc `texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST` trên node hiển thị), tắt Mipmaps, không dùng Linear. Ưu tiên hiển thị ở scale nguyên lần (×1, ×2, ×3); tránh scale lẻ làm pixel chỗ dày chỗ mỏng. Nếu layout hiện tại buộc phải scale lẻ, giữ Nearest và báo lại chỗ đó.
2. **Ô slot:** mỗi ô hiển thị sprite symbol theo symbol của ô, thay emoji + ô màu. Giữ nền ô tối để Huyền Vũ (xám, viền sáng) đọc rõ.
3. **Đội hình trong arena phóng to hơn mock:** linh thú trong đội (board cap 6) dùng cùng sprite symbol theo loại, thay emoji, nhưng hiển thị lớn hơn khổ 128 gốc trong arena — mục tiêu chiều cao hiển thị khoảng 160–192px mỗi con (khoảng 1,25–1,5× sprite), sao cho mỗi linh thú đạt khoảng 75–85% chiều cao quái thường và boss vẫn to hơn rõ rệt khoảng 1,5× một linh thú. Ưu tiên scale nguyên lần nếu layout cho phép; nếu buộc scale lẻ để vừa 6 con, giữ Nearest, không méo tỷ lệ, không chồng lấn che máu/cấp/Imprint và báo lại hệ số đã dùng. Neo đáy đội hình thẳng hàng. Huyền Vũ chìm nhất trên nền tối: thêm bóng/đế sáng nhẹ dưới chân linh thú trong arena để tách khỏi nền, không sửa art sprite. Máu/cấp/Imprint hiển thị như cũ.
4. **Quái thường:** Tiểu Yêu / Hồ Ly / Thạch Tinh hiển thị sprite tương ứng trong `monsters_pixel/`, thay emoji. Sprite quái đã căn đáy với lề 4px — neo theo đáy (bottom-center) để khi đổi quái qua các wave, chân quái không nhảy vị trí.
5. **Boss Niên Thú:** dùng `nien-thu.png` 192×192. Kiểm tra cách game đang phóng to boss hiện tại (hiệu ứng boss 2x size): sprite boss đã lớn sẵn 1,5× quái thường, nên chỉnh scale hiển thị sao cho boss cuối cùng to hơn quái thường rõ rệt (khoảng 1,5–2× chiều cao) nhưng không tràn khung/che thanh máu boss; đừng nhân chồng 1,5× của sprite với 2× cũ thành quá khổ. Giữ nguyên BOSS HP bar, banner/flash/shake khi boss xuất hiện, Roar và Enrage.
6. **Giữ nguyên mọi luật chơi:** không sửa trọng số symbol (Thanh Long/Huyền Vũ/Chu Tước .25, Kỳ Lân .23, Linh Châu .02), hidden luck, pity, sát thương, máu, giá nâng cấp, Pháp Bảo, kỹ năng, cấu trúc save. Đây là bước thay hình, không đổi cân bằng.
7. **Animation hiện có chạy trên sprite:** cuộn quay, highlight đường thắng, lao lên đánh, chớp/rung khi trúng đòn, số sát thương bay (nếu Bước 9 đã làm) — áp lên node sprite thay vì emoji, kể cả phía quái/boss. Tránh xoay sprite bằng tween (phá lưới pixel); lao lên đánh chỉ dịch chuyển vị trí.
8. **Màn chọn Pháp Bảo sau boss:** thẻ chọn hiển thị icon tương ứng trong `relics_pixel/` (Ấn Hỏa = burn Chu Tước ×2, Trận Đồ = thắng chéo gọi thêm linh thú, Linh Đan = mỗi 10 lượt 1 lượt quay miễn phí), thay emoji/text cũ. Giữ nguyên tên, mô tả hiệu ứng, luật chọn 1 trong 2, không trùng và +200 coins khi đã đủ 3 Pháp Bảo. Icon hiển thị nguyên tỷ lệ, không kéo giãn Trận Đồ cho vuông.
9. Sprite nào không load được thì fallback về emoji cũ của nó, không crash.

## Kiểm tra sau khi build

- Mở game: 5 symbol đúng hình trong ô slot, pixel sắc nét không nhòe, Huyền Vũ đọc rõ trên nền tối.
- Quay vài lượt: sprite cuộn và dừng đúng ô, không méo tỷ lệ, các con cùng cỡ nhìn.
- Thắng 1 đường: highlight đúng ô thắng, ô còn lại mờ như cũ.
- Đội hình có linh thú: sprite thay emoji và lớn hơn khổ 128 trong arena, đủ 6 con không chồng lấn, máu/cấp đúng, Huyền Vũ tách rõ khỏi nền tối.
- Đánh qua ít nhất 3 wave để thấy đủ Tiểu Yêu, Hồ Ly, Thạch Tinh bằng sprite, chân quái đứng yên một chỗ khi đổi quái.
- Tới wave boss (wave 5): Niên Thú hiện sprite lớn, không tràn khung, HP bar/banner/Roar/Enrage vẫn chạy.
- Thắng boss: màn chọn Pháp Bảo hiện đúng icon Ấn Hỏa/Trận Đồ/Linh Đan, chọn được, hiệu ứng áp đúng như cũ.
- Không hồi quy: tỉ lệ thắng Wild 2% tắt hidden-luck vẫn khoảng 45–47%; `tests/rules.gd` và `tests/save.gd` đều đạt; save cũ load được, Continue giữ nguyên wave/coins/relics/đội hình.
- Export lại bản web vào `web/` + copy sang `docs/`, commit + push lên `main` để GitHub Pages cập nhật, báo lại commit hash và bất kỳ chỗ nào phải scale lẻ.
