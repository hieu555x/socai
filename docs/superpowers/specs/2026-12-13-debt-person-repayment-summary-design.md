# Tóm tắt khoản đã trả theo người trong Sổ nợ

Ngày: 2026-12-13 · Trạng thái: đã yêu cầu trực tiếp

## Vấn đề

Khối **Người liên quan** hiện ghi tổng hai chiều trả bằng nhãn chung **Đã trả**. Người dùng không biết số tiền đó là họ đã trả tôi hay tôi đã trả họ.

## Mục tiêu

- Nói rõ ai đã trả ai và số tiền đã trả trong từng dòng người liên quan.
- Không thay đổi cách tính số dư ròng hoặc dữ liệu giao dịch.
- Giữ bố cục dễ quét và không cắt chữ ở màn hình hẹp hoặc cỡ chữ lớn.

## Cách tiếp cận đã chọn

- Số dư còn nợ vẫn là thông tin chính, hiển thị bên phải dòng người.
- Dưới tên và trạng thái hiển thị từng tổng đã trả theo hướng:
  - `Họ đã trả tôi: {số tiền}`;
  - `Tôi đã trả họ: {số tiền}`.
- Với quan hệ đang cho vay, luôn hiện hướng **Họ đã trả tôi**; với quan hệ đang đi vay, luôn hiện hướng **Tôi đã trả họ**. Nếu chiều ngược lại có phát sinh, hiện thêm dòng tương ứng.
- Quan hệ đã tất toán hiện các chiều trả có phát sinh; không hiện dòng trả bằng 0 nếu không có giao dịch trả nào.
- Các dòng phụ dùng `Wrap` để tự xuống dòng thay vì bị cắt hoặc chồng lấn khi cỡ chữ tăng.

## Ràng buộc

- Tái sử dụng `DebtEntry.repaidToMe` và `DebtEntry.repaidByMe`; không đổi model, service, schema hoặc package.
- Nhãn hướng tiền không dựa vào màu đơn thuần.
- `Semantics` của mỗi dòng trả nêu đầy đủ người, hướng trả và số tiền.
