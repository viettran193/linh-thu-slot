# Slot Linh Thú — MVP Độ Kiếp

Mở **project.godot bằng Godot 4.4**, nhấn **F5**. Khung dọc **720×1280**,
cửa sổ mặc định 360×640; giữ tỷ lệ khi đổi kích thước. Không xu, save hay tài nguyên
ảnh/âm thanh ngoài; bốn linh thú và Wild vẫn là hình khối WebGL Compatibility.

## Hai pha mỗi màn

- **Dựng Đội Hình**: đúng 3 lượt mới mỗi màn/lần thử lại. QUAY chỉ triệu hồi/gộp
  bản sao, không chạy đồng hồ, đòn đánh hoặc thiêu đốt. Không tự xuất trận.
- **XUẤT TRẬN**: có quân thì có thể xuất sớm, bỏ lượt chưa dùng. Khóa cả hai nút
  khi đang giải lượt quay hoặc giao chiến. Hết lượt thì nút xuất trận nổi bật.
- **Đội trống, hết lượt**: vẫn được xuất trận; tính thua bình thường, mất 50 HP,
  thử lại cùng màn với 3 lượt. Đội trống còn lượt không xuất được; không tặng quân.
- **Giao Chiến**: tự đánh mỗi 0,8 giây, không tiếp viện. Quái đánh quân sống gần
  nhất theo vị trí cố định (hòa khoảng cách thì ô nhỏ hơn), không đánh người chơi
  theo thời gian. Quân ngã giữ ô, ngừng đánh, không được Kỳ Lân hồi sinh giữa trận.
- **Thắng màn**: hồi đầy **toàn bộ roster**, kể cả quân đã ngã; giữ ID/ô, số bản sao,
  sao, phúc và buff. Chờ 0,9 giây rồi màn tiếp theo với 3 lượt. Hạ **Niên Thú màn
  4/4** là thắng ván ngay; không màn 5.
- **Thua trận**: trừ đúng 50 HP một lần (HP kẹp 0..160). Còn HP: hồi đầy roster,
  reset quái, lửa và đồng hồ; thử lại **cùng màn**, 3 lượt. Hết HP: THUA.
  CHƠI LẠI trên màn thắng/thua xóa mọi tiến trình.

## Đội hình, trận pháp và Độ Kiếp

- Có đúng 5 ô: 3 trước ưu tiên Huyền Vũ/Thanh Long, 2 sau ưu tiên Chu Tước/Kỳ Lân.
  Chọn ô ưu tiên trống rồi ô trống còn lại theo thứ tự cố định. Quân không đi
  trong model; động tác lao tới chỉ là hiệu ứng hiển thị, không đổi mục tiêu.
- Cùng loài luôn gộp, nên bình thường 4 loài dùng tối đa 4/5 ô. Nếu roster đầy
  và không có loài trùng: từ chối bản sao mới, hiện thông báo, không sinh quân thứ 6.
- **1★ Sơ Cấp**: bản sao đầu tiên. **2★ Linh Thú**: tổng 3 bản sao, HP/ATK ×1,8,
  hình ×1,2. **3★ Thần Thú**: tổng 6 bản sao, HP/ATK ×3,2, hình ×1,35.
  Bản sao thứ 6 chỉ lên sao; từ bản thứ 7 mỗi bản thêm **+15% HP/ATK vĩnh viễn**.
- Công thức mỗi chỉ số = gốc × hệ số sao × `(1 + 0,15 × số phúc)` × buff trận pháp.
  Không nhân lặp lên chỉ số đã scale. Mỗi lần gộp trong prep hồi đầy quân đó.
- Đúng 5 paylines: trên (Thiên +50% ATK), giữa (Nhân **2 bản sao tuần tự**),
  dưới (Địa +50% HP), hai chéo (+30% cả hai); không tính cột.
  Buff **giữ hệ số cao nhất riêng cho ATK và HP**, không cộng dồn đường lặp,
  không xóa buff cũ khi gộp. Thiên rồi Địa cho ×1,5 cả hai; chéo sau đó không giảm.
- Tất cả đường thắng xử lý theo thứ tự trên, giữa, dưới, chéo xuống, chéo lên.
  Wild thay một loài; không nối hai loài khác nhau. Ba Wild luôn là Thanh Long.
  Mỗi ô độc lập, năm biểu tượng cùng xác suất 20%, không pity hay sửa kết quả.
- Thanh Long: tam giác xanh L, gốc 40 HP / 25 ATK; Huyền Vũ: vuông xanh V, 120/10;
  Chu Tước: thoi đỏ T, 50/15; Kỳ Lân: tròn vàng K, 60/10.
- Kỳ Lân hồi tối đa 15 HP cho mỗi quân sống khi nhận bản sao và mỗi đòn đánh;
  số xanh là lượng **thực hồi**, không vượt max HP. Nhân kích hoạt hai lần nhận.
- Chu Tước gây 3 nhịp lửa, mỗi nhịp bằng `ATK × 4/15`, cách 0,8 giây.
  Đòn mới làm mới số nhịp, không cộng dồn nguồn. Lửa còn sau khi Chu Tước ngã
  nếu còn đồng đội; wipe/chuyển màn xóa lửa. Prep không chạy lửa.
- Quái 1..4 (HP/ATK): Tiểu Yêu **100/8**, Hồ Ly **260/20**, Thạch Tinh **650/40**,
  Niên Thú **1400/65**. Đội chưa tiến hóa khó qua màn 3; không bảo đảm mọi seed thắng.

## Hình ảnh và phản hồi

2★ có viền sáng, vòng Polygon2D trong suốt/additive và Tween nhịp scale/alpha.
3★ có ba lớp vòng, đúng ba chấm sáng quay và Tween bùng tiến hóa, không dùng HDR
bloom. Sao vẽ bằng đa giác (không phụ thuộc glyph của font Web); tiến độ bản sao/phúc,
HP/ATK và buff vĩnh viễn hiện ngay trên sân.
Tên/thanh HP không scale theo aura. Quân đánh lao tới rồi về; quái lóe trắng/rung,
có số sát thương/hồi máu. Đội hình giữ khoảng trống kể cả ở 3★.
Màn thắng/thua có nền tối bán trong suốt; nút QUAY/XUẤT TRẬN/CHƠI LẠI cao 96
đơn vị (48 CSS px tại 360×640).

## Dự án trong bản clone

Giữ `project.godot`, scene vào game `main.tscn`, preset xuất và cấu trúc Godot
của bản clone `viettran193/linh-thu-slot`. Scene chính nay dùng `scripts/main.gd`;
quy tắc MVP tách khỏi hiển thị trong `scripts/game_data.gd`, `slot_machine.gd`,
`unit.gd`, `enemy.gd`, `battle_manager.gd`. Các scene ở `scenes/` dùng chung
hiển thị hình khối; thay renderer không phải sửa luật.

Mã phiên bản trước ở thư mục gốc, bộ kiểm thử cũ, `audio/`, `web/`, `docs/`
được giữ nguyên để không mất công việc có sẵn; **MVP không tải ảnh/âm thanh đó
và không dùng luật xu, save, nâng cấp, pháp bảo của phiên bản cũ**.
`web/` và `docs/` vẫn là bản cũ. **`web-mvp/` là bản Web MVP dọc**,
không lưu ván, xu hay âm thanh. Preset Web chỉ đóng gói scene chính và dependency
MVP; không mang mã game cũ, tests, audio hay các bản Web vào gói game.

## Chạy Web local

```sh
# Dùng Godot 4.4.stable và export templates 4.4.stable:
godot --headless --path . --export-release Web web-mvp/index.html
python3 -m http.server 8765 --bind 127.0.0.1 --directory web-mvp
```

Mở `http://127.0.0.1:8765/` trong trình duyệt hỗ trợ WebGL 2.
Không mở `index.html` bằng `file://`. Build không dùng threads nên không cần
header COOP/COEP. Trên màn hình 360×640, hai nút có vùng chạm 162×48 và 166×48 px;
khung cao hơn có khoảng đen giữ tỷ lệ. Chưa triển khai công khai.
Thêm `?seed=42` vào URL để tái lập RNG; native dùng `godot --path . -- --seed=42`.
Seed chỉ khởi tạo RNG, không ép kết quả, HP hoặc chuyển màn; CHƠI LẠI tạo ván ngẫu nhiên.

## Kiểm tra

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script tests/mvp_rules.gd
godot --headless --path . --quit-after 120
xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --resolution 720x1280 --audio-driver Dummy --max-fps 120 --script tests/mvp_surface.gd
```

`mvp_rules.gd` kiểm tra 125 bộ ba Wild, mọi payline, gộp/sao/phúc/buff,
prep bất động, 3 lượt, khóa input, 5 ô, hồi/burn, wipe/thử lại, roster và full run
seed 42 bằng lượt quay hợp lệ. So sánh nhỏ cùng đội hình không buff ở 1/2/3★
cho bằng chứng tăng sức mạnh, không phải đánh giá cân bằng trên mọi seed.
`mvp_surface.gd` bấm nút thật qua bốn màn, kiểm tra next-prep/persistence/overlay,
sau đó dùng fixture native riêng cho aura 2/3★, khoảng cách, empty-board và thanh HP.
Native test chạy thời gian thật tới đạn Chu Tước đầu, rồi tăng tốc 20× (game giới hạn delta); không ép grid/HP trong full run.
Ảnh/log item 4 nằm tại `/tmp/linh-thu-item4/`; browser kiểm chứng riêng bản Web đã xuất.
