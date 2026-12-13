# Danh sách khoản nợ theo người — sửa và xóa từng khoản

Ngày: 2026-12-13 · Trạng thái: đã duyệt

## Vấn đề

Card khoản nợ hiện gom mọi giao dịch của một người thành một số dư ròng. Vì vậy người dùng không thể xem, sửa hoặc xóa từng khoản đã vay/trả; nút xóa hiện tại có thể xóa toàn bộ nhóm giao dịch.

Đồng thời, bốn lựa chọn ở màn **Thêm khoản nợ** dùng góc nhìn không nhất quán (`Cho vay`, `Đi vay`, `Trả lại tôi`, `Trả lại họ`), dễ nhầm giữa việc tạo khoản nợ và việc tất toán khoản nợ.

## Mục tiêu

1. Mở card của một người sẽ liệt kê từng khoản nợ thực tế của người đó.
2. Mỗi dòng có thể sửa số tiền, ngày, ghi chú hoặc xóa riêng.
3. Không còn thao tác xóa cả nhóm từ card tổng hợp.
4. Bốn lựa chọn thêm khoản nợ nói rõ chủ thể và hướng dòng tiền.

## Không làm

- Không đổi schema Supabase.
- Không thêm package hoặc loại transaction mới.
- Không cho đổi tên người trong từng dòng; đổi tên người là thao tác cấp nhóm riêng.
- Không cho đổi loại khoản của một giao dịch đã ghi.

## Ràng buộc

- `description` của transaction là tên người; `notes` là ghi chú.
- `UpdateTransaction` cập nhật một dòng; `DeleteTransaction` xóa một dòng.
- `UpdateTransactions` vẫn được giữ cho thao tác đổi tên người trên toàn bộ nhóm.
- Với một người có nhiều khoản, card vẫn hiển thị số dư ròng; danh sách chi tiết là lớp progressive disclosure phía sau.

## Cách tiếp cận đã chọn

### Danh sách chi tiết trong modal

Card người mở modal **Khoản nợ của {tên}**. Modal dùng danh sách cuộn được; mỗi dòng hiển thị:

- nhãn loại khoản bằng góc nhìn người dùng;
- số tiền có dấu `+`/`−`;
- ngày và ghi chú nếu có;
- nút **Sửa** và **Xóa**, mỗi nút có vùng chạm tối thiểu 44 dp.

**Sửa** mở form riêng cho đúng dòng đó, chỉ sửa số tiền, ngày và ghi chú. Khi lưu, app dispatch `UpdateTransaction` với đúng ID và giữ nguyên các trường còn lại.

**Xóa** mở xác nhận riêng cho đúng dòng đó. Khi xác nhận, app dispatch `DeleteTransaction` với đúng ID.

Header modal giữ nút **Đổi tên** để đổi tên người cho toàn bộ nhóm bằng `UpdateTransactions`; không có nút xóa cả nhóm.

### Nhãn nhất quán

Nguồn nhãn dùng chung cho cả màn thêm và màn danh sách:

| Danh mục nội bộ | Nhãn người dùng | Hướng tiền |
| --- | --- | --- |
| `Cho mượn` | Tôi cho vay | Tiền đi từ tôi |
| `Được mượn` | Tôi đi vay | Tiền đến từ họ |
| `Được trả` | Họ trả lại tôi | Tiền đến từ họ |
| `Trả nợ` | Tôi trả lại họ | Tiền đi từ tôi |

Hình ảnh động không dùng màu làm tín hiệu duy nhất: mỗi dòng luôn có nhãn và dấu `+`/`−`.

### Phương án bị loại

- **Sửa trực tiếp trong card tổng hợp:** card không còn biết dòng nào đang sửa và dễ lẫn giữa số dư ròng với số tiền thực tế.
- **Route màn hình riêng:** tạo flow dài hơn cho một tác vụ ngắn, trong khi modal vừa đủ cho một danh sách ngắn và hợp với pattern hiện tại của màn Sổ nợ.
- **Cho đổi tên người trong từng dòng:** một dòng đổi tên sẽ tách khỏi nhóm và làm tổng hợp khó hiểu; giữ thao tác này ở cấp nhóm rõ ràng hơn.

## Phần "how" đã chốt

- Tái sử dụng `UpdateTransaction`, `DeleteTransaction`, `UpdateTransactions`; loại bỏ bulk delete `DeleteTransactions` không còn được dùng.
- Tách mapper cập nhật một dòng khỏi mapper đổi tên cả nhóm để tránh xóa nhầm ghi chú.
- Sắp xếp các dòng theo ngày giảm dần để khoản mới nhất luôn ở trên.
- Sau khi dispatch một thao tác, đóng modal để tránh giữ snapshot cũ; silent refetch cập nhật lại card.
- Xác nhận xóa luôn nêu rõ loại khoản, số tiền và người liên quan.

## Còn lại cho người build

- Cập nhật widget test cho danh sách, sửa đúng dòng, xóa đúng dòng và hủy xác nhận.
- Cập nhật unit test cho mapper cập nhật một dòng và mapper đổi tên nhóm.
- Chạy `dart format .`, `flutter analyze`, `flutter test`.
