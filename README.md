# Linh Thú Slot

Mở `project.godot` bằng Godot 4.4 và nhấn F5. Chọn **QUAY** để triệu hồi linh thú. Linh thú sống sót tiếp tục chiến đấu; hết đội hình sẽ mất tối đa 50 xu và quái hồi đầy máu ở cùng wave. Giá mặc định là 10 xu mỗi lượt. Chuỗi dùng để sửa kết quả chỉ tính từ wave 2. Pity bảo đảm lượt sau 8 lần thua hợp lệ: nếu không có đường suýt thắng thì sửa hai ô.

So sánh chạy 100.000 lưới chung cho cả hai chế độ, tính như wave 2 trở đi, không dùng xu của ván thật.

Tiến trình tự lưu sau lượt quay, thay đổi máu đội hình, qua wave, nhận Pháp Bảo, hấp thụ và thăng hạng. **Tiếp tục** khôi phục đội hình và máu như lần lưu; quái bắt đầu lại với đầy máu. Phần thưởng boss chưa chọn vẫn giữ nguyên các lá được đề nghị. File lưu cũ được tiếp tục với đội hình trống. **Chơi mới** xóa ván cũ. Trên Web, file lưu nằm trong trình duyệt và gắn với địa chỉ đang chơi.

## Web

Dùng preset Web của Godot 4.4 (cần export templates đúng phiên bản); xuất release ra web/index.html. Để chơi bản đã xuất, từ thư mục dự án chạy:

```sh
python3 -m http.server 8000 --directory web
```

Mở http://localhost:8000/; không mở bằng file://. Preset không dùng luồng WebAssembly nên không cần header cô lập chéo nguồn.

## Niên Thú và Pháp Bảo

Niên Thú xuất hiện mỗi 5 wave. Cứ 5 giây, Gầm lấy 10% máu tối đa của từng linh thú, kể cả tuyến sau. Khi còn dưới 50% HP, Niên Thú đánh nhanh và mạnh hơn 50%.

Hạ Niên Thú để chọn một trong tối đa hai Pháp Bảo chưa sở hữu. Pháp Bảo tồn tại đến hết ván; nếu đã có đủ ba món, phần thưởng là 200 xu.

- **Ấn Hỏa:** Chu Tước thiêu đốt gấp đôi.
- **Trận Đồ:** Mỗi đường chéo thắng triệu hồi hai linh thú thay vì một.
- **Linh Đan:** Lượt quay thứ 10, 20, 30… được miễn phí, tính từ đầu ván.

## Nâng cấp linh thú

Sau mỗi wave thắng, dùng xu để nâng cấp từng loại linh thú hoặc bỏ qua để vào wave kế. Sau Niên Thú, nhận Pháp Bảo trước rồi mới nâng cấp. Cấp loại bắt đầu ở 1, tối đa 10; giá lên cấp là 75 xu nhân cấp hiện tại. Mỗi lần nâng cấp thêm 4 HP tối đa và 2 công gốc cho toàn bộ linh thú loại đó. Luôn chừa ít nhất 10 xu cho một lượt quay.

## Đội hình, hấp thụ và thăng hạng

Đội hình giữ nguyên khi qua wave, kể cả máu còn lại. Khi đủ 6 quân, quân mới thay con có cấp cá nhân thấp nhất; cùng cấp thì thay con còn ít máu nhất.

Kéo một con lên đồng loại để hiến tế con kéo, cộng 100 XP và một Ấn Ký cho con đích. Trong cùng một lượt quay, mỗi bộ ba đồng loại tự hợp thành một con với 200 XP và hai Ấn Ký. Cấp cá nhân bắt đầu ở 1, lên cấp cần 100 XP × cấp hiện tại và tăng 2 công, 4 HP tối đa. Ấn Ký cộng dồn: Thanh Long +1 công, Huyền Vũ +2 HP tối đa, Chu Tước +1 thiêu đốt, Kỳ Lân +1 hồi máu.

Ở cấp cá nhân 5, chọn một trong hai nhánh vĩnh viễn; sau đó vẫn lên được cấp 10. Hai lựa chọn và hiệu ứng được hiển thị khi thăng hạng.

## Kỹ năng linh thú

Mỗi linh thú tự kích hoạt kỹ năng sau mỗi 3 lượt hành động của chính nó. Xem mô tả trong mục **Xem kỹ năng linh thú** ở chiến trường. Bộ đếm và khiên chỉ tồn tại trong trận hiện tại.

- **Thanh Long — Long Kích:** Thêm sát thương bằng công gốc vào đòn đánh.
- **Huyền Vũ — Huyền Giáp:** Giảm một nửa sát thương của đòn đánh kế tiếp lên bản thân; không chặn Gầm.
- **Chu Tước — Phượng Hỏa:** Gấp đôi thiêu đốt ở lượt sau; vẫn được nhân đôi thêm nếu sở hữu Ấn Hỏa.
- **Kỳ Lân — Linh Vũ:** Hồi thêm máu bằng nửa công gốc cho cả đội còn sống.
