# Sổ nợ v2 — bù trừ theo người, ghi nhận đã trả, chọn có chuyển động

Ngày: 2026-12-12 · Trạng thái: đã duyệt

## Vấn đề

Sổ nợ hiện chỉ cho biết "còn nợ bao nhiêu" theo tổng ròng của từng người, và mỗi
khoản trả nợ phải tất toán một lần (ghi đúng số tiền còn nợ) nên không nhập được
thông tin khi người đó trả.

Nguyên nhân gốc: danh mục `Cho mượn` đang dùng cho cả "tôi cho vay" lẫn "tôi trả
nợ cho người đã đi vay". Khi một người vừa cho vay vừa đi vay với tôi, không thể
tách dòng nào là cho vay và dòng nào là trả nợ → không tách được "còn nợ" và "đã trả".

## Mục tiêu

1. Mỗi người trong sổ nợ có 2 con số rõ ràng: **còn nợ** và **đã trả**.
2. Khi cùng một người xuất hiện ở cả hai chiều (cho vay và đi vay), tự động bù trừ
   ra số còn nợ và số đã trả.
3. Ghi nhận được khoản trả nợ kèm thông tin (số tiền, ngày, ghi chú).
4. Widget Cho vay / Đi vay có trạng thái chọn chuyển động.

## Không làm

- Không thêm migration/schema mới trên Supabase.
- Không đổi luồng "Thêm khoản nợ" (`/add-debt`).
- Không sửa nguyên tắc nhóm theo tên người (description của transaction).

## Ràng buộc

- Bảng `categories` đã tồn tại, danh mục nợ seed theo từng user
  (`is_default = false`) → thêm danh mục thứ 4 **không cần đổi schema Supabase**.
- Dữ liệu cũ vẫn cân: phép bù trừ ròng không đổi, chỉ cách phân loại dòng trả nợ
  của khoản *đi vay* thay đổi (ghi vào `Trả nợ` thay vì `Cho mượn`).

## Cách tiếp cận đã chọn

Thêm danh mục nợ thứ 4 `Trả nợ` (expense) = "tôi đã trả lại cho họ".

| Danh mục | type | Ý nghĩa | Hướng |
| --- | --- | --- | --- |
| `Cho mượn` | expense | tôi đã cho vay | tôi → họ |
| `Được trả` | income | họ đã trả lại tôi | họ → tôi |
| `Được mượn` | income | tôi đã đi vay | họ → tôi |
| `Trả nợ` | expense | tôi đã trả lại họ | tôi → họ |

Phương án bị loại: giữ 3 danh mục và suy luận chiều từ tổng (không tách được "đã trả"
khi một người vừa cho vay vừa đi vay); thêm cột `debt_direction` vào `transactions`
(cần migration, đụng schema).

## Phần "how" đã chốt

### Domain — `lib/core/services/debt_service.dart`

- `DebtEntry` mang thêm 4 tổng của người đó: `lent`, `borrowed`, `repaidToMe`,
  `repaidByMe`.
- Ròng của người: `net = lent + repaidByMe − repaidToMe − borrowed`
  (dương = người đó còn nợ tôi).
- `net < 0` → họ còn nợ tôi (`kind = lend`), `net > 0` → tôi còn nợ họ
  (`kind = borrow`), `net == 0` → đã tất toán.
- `repaid = repaidToMe + repaidByMe` → con số "đã trả" hiển thị.
- `settlementCategoryFor` (dùng cho cả tất toán nhanh và ghi nhận trả nợ):
  cho vay → `Được trả` (income), đi vay → `Trả nợ` (expense).
- `DebtCategoryService.ensureDebtCategories` seed thêm `Trả nợ` (expense).

### Presentation — `lib/features/debt/debt_screen.dart`

- Widget Cho vay / Đi vay: bấm để lọc (bấm lại vào mục đang chọn → về "Tất cả"),
  trạng thái chọn chuyển động bằng `AnimatedContainer` (viền + nền) và
  `AnimatedScale`, 200ms.
- Chips filter cũng chuyển động (`AnimatedContainer` + `AnimatedDefaultTextStyle`).
- Khối "Chênh lệch ròng" → khối "Người liên quan": mỗi dòng là 1 người, hiện
  "Còn nợ" (theo chiều) và "Đã trả".
- Mỗi card khoản nợ có:
  - dòng nhỏ "Đã trả X" (khi có),
  - nút **Tất toán** (trả đủ, 1 chạm),
  - nút **Đã trả** → popup nhập số tiền (mặc định = số còn nợ), ngày, ghi chú.
- Popup "Đã trả" ghi 1 transaction: cho vay → income `Được trả`, đi vay → expense
  `Trả nợ`; người = description, số tiền/ngày/ghi chú lấy từ form.

### Ràng buộc nghiệp vụ của popup

- Số tiền > 0 và không vượt quá số còn nợ.
- Không có session → snackbar "Bạn cần đăng nhập để ghi khoản trả nợ".

## Còn lại cho người build

- Cập nhật `test/debt_service_test.dart` (bù trừ theo danh mục, `Trả nợ`) và
  `test/debt_screen_test.dart` (chọn có chuyển động, khối người liên quan, popup
  đã trả).
- Chạy `dart format .`, `flutter analyze`, `flutter test`.
