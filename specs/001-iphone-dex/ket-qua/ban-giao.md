# Bản giao

| Bản | Commit | Lượt build | SHA-256 của `IphoneDex.ipa` | Tự động | Trên iPhone thật |
|---|---|---|---|---|---|
| 54 (01/01/2027): trình duyệt nhớ mọi tab, ghim trang, phóng to từng trang, tìm chữ trong trang | `25c01f4` | [53109856684](https://github.com/addvu205-eng/iphone-dex/actions/runs/53109856684) | `889be4ec42f6f7fce2649ca90594ff6c40deae604570394479059c5d00c92a10` | Đạt cả 2 job, 42/42 test lõi, 63/63 test app trên từng máy ảo iPhone 17, SE đời 3 và Duo. Lượt 53 trượt 1 bài trên Duo vì máy ảo mất 24 giây mới mở xong tiến trình web; đã nới thời gian chờ của test | Chưa thử, theo [danh sách](../../../docs/kiem-tren-iphone.md) |
| 46 (28/12/2026): app nào mở cũng hết màn hình và Dock ẩn, chuột Bluetooth, trang web vừa khít cửa sổ, Google bản mới | `d65810b` | [52299011196](https://github.com/addvu205-eng/iphone-dex/actions/runs/52299011196) | `627ccee52ac4caa91af03e3ee78594d42a0697d67583b6bd0d70759638a18774` | Đạt cả 2 job, 58/58 test app trên từng máy ảo iPhone 17, SE đời 3 và Duo | Chưa thử, theo [danh sách](../../../docs/kiem-tren-iphone.md) |
| 36 (28/12/2026): hàng nút touchpad vừa iPhone SE và mini | `8f373a0` | [52229214784](https://github.com/addvu205-eng/iphone-dex/actions/runs/52229214784) | `aa44d55ae0aa16c6a35f2477a0cef840a05fe99a32edcbaa530fc77df03e5b6a` | Đạt cả 5 job, 36/36 test app trên từng máy ảo iPhone 17, SE đời 3 và Duo | Cài và mở được trên iPhone 15. Báo lỗi: chuột không ăn, YouTube không hết màn hình, Google ra bản cũ; bản 46 sửa |
| 31 (28/12/2026): app chạm trên iPhone, vừa màn 12 đến 34 inch, biểu tượng và Dock mới | `ff5f710` | [52163107101](https://github.com/addvu205-eng/iphone-dex/actions/runs/52163107101) | `cbc1a03ca383e546c88f5a96ebd6c54691bea1778241a846cf572de622ae95f2` | Đạt cả 3 job, 36/36 test app | Chưa thử, theo [danh sách](../../../docs/kiem-tren-iphone.md) |
| 22 (27/12/2026) | `a6594e1` | [52124967863](https://github.com/addvu205-eng/iphone-dex/actions/runs/52124967863) | `eb15d63abcf2ee0696b65fe9fa5e4d5d7d848ece6c500f4b23ee54b869230a29` | Đạt cả 3 job, 29/29 test app | Chưa thử, theo [danh sách](../../../docs/kiem-tren-iphone.md) |

Đã thử cố ý làm hỏng 10 chỗ trong app: cả 10 test tương ứng đều trượt, tức test bắt được lỗi.

Còn chưa rõ: trên máy ảo, có lúc một test trang web đứng 1 đến 4 phút. Khi đo thì máy build đang quá tải (tải trung bình tới 299) và lần đo riêng, chỗ đứng chuyển sang test khác. Nên nhiều khả năng do máy ảo, nhưng chưa chắc; B2 và B3 trong danh sách kiểm sẽ cho biết.
