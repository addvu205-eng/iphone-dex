# Bản giao

| Bản | Commit | Lượt build | SHA-256 của `IphoneDex.ipa` | Tự động | Trên iPhone thật |
|---|---|---|---|---|---|
| 22 (27/12/2026) | `a6594e1` | [52124967863](https://github.com/addvu205-eng/iphone-dex/actions/runs/52124967863) | `eb15d63abcf2ee0696b65fe9fa5e4d5d7d848ece6c500f4b23ee54b869230a29` | Đạt cả 3 job, 29/29 test app | Chưa thử, theo [danh sách](../../../docs/kiem-tren-iphone.md) |

Đã thử cố ý làm hỏng 10 chỗ trong app: cả 10 test tương ứng đều trượt, tức test bắt được lỗi.

Còn chưa rõ: trên máy ảo, có lúc một test trang web đứng 1 đến 4 phút. Khi đo thì máy build đang quá tải (tải trung bình tới 299) và lần đo riêng, chỗ đứng chuyển sang test khác. Nên nhiều khả năng do máy ảo, nhưng chưa chắc; B2 và B3 trong danh sách kiểm sẽ cho biết.
