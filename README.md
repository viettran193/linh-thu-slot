# Slot Linh Thú — MVP Độ Kiếp

[Chơi bản 21 màn có âm thanh trên điện thoại](https://viettran193.github.io/linh-thu-slot/web-mvp/)

Mở **project.godot bằng Godot 4.4.1**, nhấn **F5**. Khung dọc **720×1280**,
cửa sổ mặc định 360×640 và giữ tỷ lệ khi đổi kích thước.
Giao diện gồm HUD và nút `?` xem luật, chiến trường 5 ô, Hàng chờ 4 ô, bảng quay 3×3,
khay **Pháp Bảo** và thanh nút **Quay / EXP / Xuất Trận**. Dung Hợp và Đồ Giám
nằm trong chiến trường, nút chọn mức Linh Châu nằm cạnh bảng quay.

## Hai pha mỗi màn

- **Dựng Đội Hình**: bắt đầu ván với 30 Vàng. Mỗi lần QUAY tốn 10 Vàng và triệu hồi
  bản sao, không chạy đồng hồ, đòn đánh hoặc thiêu đốt. Không tự xuất trận.
- **XUẤT TRẬN**: có quân thì có thể xuất sớm và giữ lại Vàng. Khóa cả hai nút
  khi đang giải lượt quay hoặc giao chiến. Khi không thể quay nữa, nút xuất trận nổi bật.
- **Đội trống, thiếu Vàng**: mỗi lần thử có một lượt quay cứu trợ miễn phí, không dùng
  Linh Châu. Nếu vẫn trượt, có thể xuất trận để thử lại cùng màn với mức mất 50 HP.
- **Giao Chiến**: tự đánh mỗi 0,8 giây, không tiếp viện. Quái ưu tiên quân sống
  theo thứ tự ô cố định, không đánh người chơi
  theo thời gian. Quân ngã giữ ô, ngừng đánh, không được Kỳ Lân hồi sinh giữa trận.
- **Thắng màn**: hồi đầy **toàn bộ roster**, kể cả quân đã ngã; giữ ID/ô, số bản sao,
  sao, phúc và buff. Lãi tính từ Vàng trước thưởng (+1 mỗi 10, tối đa +5).
  Thắng màn khi người chơi chưa mất HP nhận thêm 2 Vàng. Boss màn 7 và 14 hồi 25% HP tối đa.
  Hạ Niên Thú màn 21 để thắng chiến dịch.
- **Thua trận**: trừ đúng 50 HP một lần (HP kẹp 0..160). Còn HP: hồi đầy roster,
  reset quái, lửa và đồng hồ; thử lại **cùng màn** với số Vàng đang có. Hết HP: THUA.
  CHƠI LẠI trên màn thắng/thua bắt đầu ván mới.

## Đội hình, trận pháp và Độ Kiếp

- Sân mở 3/4/5 ô tại cấp 1/3/5. Khi mở đủ có 3 trước ưu tiên Huyền Vũ/Thanh Long, 2 sau ưu tiên Chu Tước/Kỳ Lân.
  Chọn ô ưu tiên trống rồi ô trống còn lại theo thứ tự cố định. Quân không đi
  trong model; động tác lao tới chỉ là hiệu ứng hiển thị, không đổi mục tiêu.
- Quân mới vào Hàng chờ trước, rồi đến ô sân trống. Khi các ô khả dụng đều đầy, mỗi quân dư trả 1 Vàng.
  Trong pha dựng đội, kéo quân giữa các ô để di chuyển, đổi chỗ, gộp hoặc dung hợp.
  Thả vào vùng Bán để nhận Vàng. Chạm ngắn hoặc rê chuột để xem chỉ số.
- Ba quân cùng loài 1★ tạo một quân 2★. Ba quân cùng loài 2★ tạo một quân 3★.
  Gộp hai quân thuần 3★ cùng loại cho một tầng phúc. Hệ số HP/ATK theo sao là ×0,9 / ×1,8 / ×3,2.
- Mỗi lượt quay cho 1 EXP, qua màn cho 2 EXP, mua 4 EXP tốn 10 Vàng.
  Cấp 1–7 mở ở 0/6/14/26/40/62/82 EXP tích lũy. Tỷ lệ 2★ là 0/10/20/30/40/48/55%.
  Cấp 6 và 7 thêm 5% và 10% ra thẳng 3★. Hệ thuần 3★ trên sân hoặc Hàng chờ rời vòng quay.
  Khi đủ bốn hệ, mỗi đường thắng tăng một tầng phúc cho quân 3★ tương ứng và trả 1 Vàng.
  Giá bán tối đa theo sao là 3/6/12 Vàng, dung hợp tối đa 18. Các lượt trúng nhiều quân chia sẻ ngân sách thu hồi để tránh vòng lặp bán và quay sinh lời vô hạn.
- Công thức mỗi chỉ số = gốc × hệ số sao × `(1 + 0,15 × số phúc)` × buff trận pháp.
  Không nhân lặp lên chỉ số đã scale. Mỗi lần gộp trong prep hồi đầy quân đó.
- Có 8 đường thắng: trên (Thiên +50% ATK), giữa (Nhân **2 bản sao tuần tự**),
  dưới (Địa +50% HP), hai chéo (+30% cả hai) và ba cột (mỗi cột một bản sao).
  Buff **giữ hệ số cao nhất riêng cho ATK và HP**, không cộng dồn đường lặp,
  không xóa buff cũ khi gộp. Thiên rồi Địa cho ×1,5 cả hai; chéo sau đó không giảm.
- Các đường thắng xử lý theo thứ tự hàng trên xuống, chéo xuống, chéo lên rồi ba cột từ trái sang.
  Wild thay một loài trên mỗi đường; ba Wild triệu hồi một loài ngẫu nhiên.
  Nút **Linh Châu** cho chọn Tắt hoặc mức 1–5%. Mỗi lượt quay trả phần trăm HP tối đa
  theo mức chọn để có cùng xác suất Linh Châu trên mỗi ô. Không thể quay nếu chi phí
  khiến HP về 0. Mức chọn giữ qua các màn và lần thử lại. Ván mới mặc định Tắt.
  Hidden luck và pity bắt đầu từ màn 2;
  từ màn 4, pity bảo đảm một lượt thắng nếu ba lần dựng đội liên tiếp trước đó đều trượt.
- Thanh Long: tam giác xanh L, gốc 40 HP / 25 ATK; Huyền Vũ: vuông xanh V, 120/10;
  Chu Tước: thoi đỏ T, 50/15; Kỳ Lân: tròn vàng K, 60/10.
- Kỳ Lân hồi tối đa 15 HP cho mỗi quân sống khi nhận bản sao và mỗi đòn đánh;
  số xanh là lượng **thực hồi**, không vượt max HP. Nhân kích hoạt hai lần nhận.
- Chu Tước gây 3 nhịp lửa, mỗi nhịp bằng `ATK × 4/15`, cách 0,8 giây.
  Đòn mới làm mới số nhịp, không cộng dồn nguồn. Lửa còn sau khi Chu Tước ngã
  nếu còn đồng đội; wipe/chuyển màn xóa lửa. Prep không chạy lửa.
- Chỉ số của 21 đối thủ nằm trong [cấu hình cân bằng](src/config/balance_config.gd).

## Hình ảnh và phản hồi

Giao diện dùng nền đỏ, viền vàng và 23 PNG trong `assets/sprites/` với bộ lọc
Nearest. Cả 11 dạng trong Đồ Giám đều có sprite. Bảng Dung Hợp hiện sprite kết
quả trước khi xác nhận. Quân bay trôi nhẹ, quân trên mặt đất có nhịp thở.

2★ có viền sáng, vòng Polygon2D trong suốt/additive và Tween nhịp scale/alpha.
Khi đủ 3 bản sao, Tỵ thành Thanh Long, Sửu thành Huyền Vũ, Dậu thành Chu Tước
và Mùi thành Kỳ Lân. Cột sáng vàng, âm thanh Độ Kiếp và hoạt ảnh bật nảy báo
mốc 2★. Lên 3★ giữ hình Tứ Linh và thêm viền hào quang vàng nhẹ.
Trên sân, mỗi linh thú hiện sprite, ánh nền, thanh máu và ba ô sao.
Quái hiện thêm số HP hiện tại. Rê chuột hoặc chạm vào quân để xem tên, HP/ATK,
tiến độ bản sao hoặc phúc. Bảng của Niên Thú hiện tiến độ tụ lực Tiếng Gầm.
Chạm lại vào quân đang xem hoặc chạm chỗ trống trong chiến trường để đóng bảng.
Tên/thanh HP không scale theo aura. Quân đánh lao tới rồi về; quái lóe trắng/rung,
có số sát thương/hồi máu. Đội hình giữ khoảng trống kể cả ở 3★.
Màn thắng/thua có nền tối bán trong suốt. Nút Quay, Xuất Trận và Chơi Lại cao
108 đơn vị (54 CSS px tại 360×640).

## Dung Hợp và Tứ Linh

Tứ Linh 3★ đầu tiên mở khóa **Dung Hợp** cho phần còn lại của ván.
Trong pha **Dựng Đội Hình**, mở **Dung Hợp** và chọn nguyên liệu, hoặc kéo trực tiếp quân này lên quân kia. Bảng
hiện dạng kết quả và kỹ năng trước khi xác nhận. Dung Hợp dùng các linh thú đã
chọn ở cấp 3★ trên sân hoặc Hàng chờ. HP và ATK của nguyên liệu góp vào sức mạnh dạng mới.

| Nguyên liệu | Kết quả | Kỹ năng |
| --- | --- | --- |
| Thanh Long + Huyền Vũ | Giao Long Vương | Máu và công cao |
| Thanh Long + Chu Tước | Hỏa Long Phụng | Đòn đánh bùng nổ và thiêu đốt |
| Thanh Long + Kỳ Lân | Thánh Long | Hút máu và tăng công theo mỗi đòn |
| Huyền Vũ + Chu Tước | Huyền Hỏa Quy | Phản sát thương và đốt kẻ tấn công |
| Huyền Vũ + Kỳ Lân | Bất Tử Quy | Hồi máu và tạo khiên cho đồng đội |
| Chu Tước + Kỳ Lân | Niết Bàn Phụng | Tái sinh một lần mỗi trận, kèm bùng nổ sát thương |

Chọn cả bốn loài gốc hoặc hai dạng Dung Hợp có đủ bốn hệ riêng biệt để tạo
**Thái Cổ Thần Thú**. Kỹ năng tái sinh, khiên và cộng dồn công được làm mới
khi qua màn hoặc thử lại.

## Pháp Bảo

Sau các màn 3, 7, 11, 14 và 18, chọn một món chưa sở hữu. Bạn có thể mang đủ năm
món vào trận Niên Thú. Khay tô sáng các món đã chọn. Pháp Bảo được giữ khi
thử lại cùng màn và được làm mới khi bắt đầu ván khác.

| Pháp Bảo | Hiệu ứng |
| --- | --- |
| Cam Lộ Bình | Hồi 7% HP tối đa của người chơi sau mỗi màn thắng kể từ lúc sở hữu. |
| Ngọc Công | Tăng sát thương đòn đánh của cả đội thêm 10%. |
| Trận Đồ | Đường thắng đầu tiên mỗi màn nhận thêm một bản sao theo thứ tự đường thắng hiện có. Hàng Nhân cho tổng cộng ba bản sao. Thử lại cùng màn giữ trạng thái đã dùng. |
| Ấn Hỏa | Tăng 25% sát thương mỗi nhịp khi Chu Tước, Hỏa Long Phụng hoặc Huyền Hỏa Quy áp dụng thiêu đốt. Giữ số nhịp và quy tắc lấy nguồn mạnh nhất. |
| Linh Đan | Khi xuất trận, mỗi linh thú nhận khiên bằng 15% HP tối đa, tối đa 35 điểm. Hết trận khiên mất hiệu lực. Khiên Bất Tử Quy lấy giá trị mạnh hơn. |

## Âm thanh

Chạm lần đầu để mở âm thanh. Nút loa cạnh nút luật chuyển giữa **Nhạc và hiệu ứng**, **Chỉ hiệu ứng** và **Tắt âm**. Lựa chọn được giữ khi chơi lại trong cùng phiên.

Game tổng hợp 16 hiệu ứng và hai vòng nhạc ngũ cung thành PCM mono 16-bit, 22.050 Hz khi khởi động. Màn 7, 14 và 21 dùng nhạc Boss. Nhạc chuyển dần trong 0,48 giây. Có thể thay riêng từng bản nhạc bằng `assets/audio/bgm.ogg` hoặc `assets/audio/bgm_boss.ogg` và xuất lại dự án.

## Đồ Giám và lưu tiến độ trên Web

Nút **Đồ Giám** mở bảng 11 ô và hiển thị tiến độ từ 0/11. Dạng chưa tạo có
bóng tối và dấu hỏi. Màn kết thúc hiện các dạng mở lần đầu trong ván.

Khi tạo một dạng 3★ thuần hoặc Dung Hợp, game ghi ngay giá trị `1` vào khóa
`linh_thu_slot.unlocked_form.<ID>` trong `localStorage`. Bốn ID thuần là
`thanh_long_3`, `huyen_vu_3`, `chu_tuoc_3` và `ky_lan_3`.
Các ID đã mở được giữ khi thua, chơi lại hoặc tải lại trang trên cùng địa chỉ.
Đồ Giám đọc cả bốn ID thuần đã lưu từ bản trước. Tải lại trang bắt đầu một ván mới.

## Chạy Web local

```sh
python3 -m http.server 8765 --bind 127.0.0.1 --directory web-mvp
```

Mở `http://127.0.0.1:8765/` trong trình duyệt hỗ trợ WebGL 2.
Không mở `index.html` bằng `file://`. Build không dùng threads nên không cần
header COOP/COEP. Trên màn hình 360×640, ba nút hành động cao 54 px;
khung cao hơn có khoảng đen giữ tỷ lệ.
Thêm `?seed=42` vào URL để tái lập RNG; native dùng `godot --path . -- --seed=42`.
Seed chỉ khởi tạo RNG, không ép kết quả, HP hoặc chuyển màn; CHƠI LẠI tạo ván ngẫu nhiên.

Để tạo lại bản Web, dùng Godot và export templates cùng phiên bản 4.4.1.stable.

```sh
mkdir -p web-mvp
godot --headless --path . --export-release Web web-mvp/index.html
```

## Kiểm tra

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script tests/rules.gd
godot --headless --path . --script tests/save.gd
godot --headless --path . --script tests/audio.gd
godot --headless --path . --script tests/mvp_rules.gd
godot --headless --path . --script tools/balance_sim.gd
godot --headless --path . --quit-after 120
xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --resolution 720x1280 --audio-driver Dummy --max-fps 120 --script tests/mvp_surface.gd
```

`mvp_rules.gd` kiểm tra các đường thắng, luật Wild và pity, gộp bản sao, mốc mở
bốn ID 3★, hai pha, thử lại và một ván thắng Niên Thú với seed cố định.
`mvp_surface.gd` bấm nút qua cả ba hồi, kiểm tra khóa nút, hiệu ứng Độ Kiếp
và màn kết thúc. Bài kiểm tra giao diện lưu ảnh tại `/tmp/linh-thu-item4/`.

Mô phỏng mặc định chạy 500 seed cho mỗi chiến lược. Tỷ lệ qua màn tính trên toàn bộ ván bắt đầu; cấp, Vàng và HP tính tại thời điểm kết thúc. Các hệ số nằm trong `src/config/balance_config.gd`.
