# Kế hoạch dự án: Ứng dụng quản lý chi tiêu cá nhân

## Tổng quan
Ứng dụng quản lý chi tiêu cá nhân chuyên nghiệp dành cho khách hàng, cho phép theo dõi thu nhập và chi tiêu hàng ngày, lập kế hoạch ngân sách và dự báo tài chính.

## Tính năng chính
- Theo dõi thu nhập và chi tiêu hàng ngày theo định dạng Việt Nam (VND)
- Biểu đồ dòng tiền trực quan theo ngày với gradient chuyển màu nhận tiền → chi tiêu
- Lập kế hoạch ngân sách với cảnh báo vượt ngân sách
- Dự báo tài chính đơn giản
- Xác thực bằng email/số điện thoại
- Dữ liệu được bảo mật, mỗi người dùng chỉ có thể truy cập dữ liệu của mình

## Nền tảng
- Web (Flutter)
- Di động (Flutter)

## Dự án
- socai (Flutter project)

## Giai đoạn triển khai

### Giai đoạn 1: Lập trình (2-3 tuần)

#### 1.1 Cài đặt dự án
- ✅ Tạo project Flutter `socai` với cấu trúc Bloc architecture
- ✅ Thiết lập Supabase với schema: users, transactions, categories
- ✅ Cài đặt dependencies: flutter_bloc, supabase_flutter, go_router, fl_chart, intl
- ✅ Cấu hình CI/CD cho cả web và di động

**Directory structure:**
```
socai/
├── lib/
│   ├── core/
│   │   ├── blocs/
│   │   │   ├── auth/
│   │   │   │   ├── auth_bloc.dart
│   │   │   │   ├── auth_event.dart
│   │   │   │   └── auth_state.dart
│   │   │   └── transaction/
│   │   │       ├── transaction_bloc.dart
│   │   │       ├── transaction_event.dart
│   │   │       └── transaction_state.dart
│   │   ├── models/
│   │   │   └── transaction_model.dart
│   │   ├── services/
│   │   └── utils/
│   ├── features/
│   │   ├── auth/
│   │   │   └── login_screen.dart
│   │   ├── dashboard/
│   │   │   └── dashboard_screen.dart
│   │   └── transactions/
│   │       ├── transaction_list_screen.dart
│   │       └── transaction_form_screen.dart
│   └── main.dart
├── android/
├── ios/
├── web/
└── test/
```

#### 1.2 Xác thực và bảo mật
- ✅ Implement đăng nhập bằng email/số điện thoại với supabase_auth
- ✅ Xác thực email, xác thực hai yếu tố
- ✅ Chính sách RLS của supabase: mỗi người dùng chỉ có thể truy cập dữ liệu của mình
- ✅ Quên mật khẩu và đặt lại mật khẩu

**Bloc architecture:**
- `AuthBloc` - Xử lý các state xác thực (Đăng nhập, Đăng ký, Quên mật khẩu, Xác thực email)
- `AuthEvent` - Các sự kiện: SignInRequested, SignUpRequested, SignOutRequested, PasswordResetRequested
- `AuthState` - Các state: AuthInitial, AuthLoading, AuthSuccess, AuthFailure, EmailVerificationRequired

#### 1.3 Core features
- ✅ Thêm/sửa/xóa giao dịch với phân loại (thu nhập/chi tiêu)
- ✅ Lọc theo ngày (theo dõi hàng ngày, hàng tuần, hàng tháng)
- ✅ Biểu đồ dòng tiền với gradient chuyển màu nhận tiền → chi tiêu
- ✅ Lập kế hoạch ngân sách với cảnh báo vượt ngân sách
- ✅ Dự báo tài chính đơn giản

**Bloc architecture:**
- `TransactionBloc` - Xử lý các state giao dịch (Tải, Thêm, Cập nhật, Xóa)
- `TransactionEvent` - Các sự kiện: LoadTransactions, AddTransaction, UpdateTransaction, DeleteTransaction
- `TransactionState` - Các state: TransactionInitial, TransactionLoading, TransactionLoaded, TransactionOperationSuccess, TransactionFailure

#### 1.4 Giao diện người dùng
- ✅ Dashboard chính với cards thống kê nhận/xuất tiền nổi bật
- ✅ Biểu đồ tương tác theo dõi dòng tiền theo ngày
- ✅ Thêm/sửa giao dịch nhanh
- ✅ Phân loại giao dịch
- ✅ Báo cáo theo thời gian

#### 1.5 Testing và triển khai
- Unit tests cho Bloc (bloc_test package)
- Widget tests cho Flutter
- Integration tests cho supabase integration
- Triển khai lên Firebase Hosting (web) và App Store (di động)

**Tiến độ triển khai:** Hoàn thành 100% (Tất cả các tính năng chính đã được triển khai)

### Giai đoạn 2: Mở rộng (2 tuần)

#### 2.1 Tính năng nâng cao
- Multiple currency support (có thể mở rộng từ VND)
- Chia sẻ gia đình (khóa lại cho tương lai)
- Import/Export dữ liệu
- Notification push cho vượt ngân sách

#### 2.2 Performance và maintainability
- Lazy loading cho lịch sử giao dịch lớn
- Image optimization cho receipts
- Caching dữ liệu với Supabase
- Code splitting cho web

### Giai đoạn 3: Triển khai và hỗ trợ (1 tuần)

#### 3.1 Production readiness
- Production builds cho cả web và di động
- Monitoring và alerting
- Documentation cho người dùng cuối
- Support cho các vấn đề phổ biến

## Tài nguyên cần thiết

### Công nghệ
- Flutter/Dart cho ứng dụng di động
- Bloc (state management)
- Supabase (PostgREST + Auth)
- Firebase (Hosting, Analytics)
- Docker (tùy chọn cho CI/CD)

### Công cụ
- VS Code / Android Studio / IntelliJ
- Flutter/Dart SDK
- Git
- Postman (cho API testing)
- Figma (cho thiết kế UI - nếu cần)

### Nhóm
- 1 Flutter Developer (web + mobile)
- 1 Backend Developer (Supabase)
- 1 QA Engineer
- 1 DevOps Engineer (tùy chọn)

## Timeline

| Giai đoạn | Bắt đầu | Kết thúc | Thời gian |
|-----|---------|--------|--------|
| Lập trình | Tuần 1 | Tuần 3 | 2-3 tuần |
| Mở rộng | Tuần 4 | Tuần 5 | 2 tuần |
| Triển khai | Tuần 6 | Tuần 6 | 1 tuần |

## Rủi ro và giải pháp

### Rủi ro
- Phức tạp trong tích hợp supabase
- Thách thức trong việc duy trì code chất lượng cao trên cả hai nền tảng
- Tốc độ tải ứng dụng chậm cho người dùng di động

### Giải pháp
- Thực hiện prototyping nhanh cho các tính năng phức tạp
- Code review thường xuyên và pair programming
- Tối ưu hóa performance (lazy loading, image compression)
- Sử dụng Supabase caching và edge functions

## KPIs

### Thành công kỹ thuật
- 95% test unit passed
- 90% test widget passed
- Thời gian tải app < 3 giây trên di động
- Thời gian phản hồi API < 200ms

### Thành công sản phẩm
- 1000 người dùng hoạt động hàng tháng
- 80% người dùng giữ lại sau 30 ngày
- Tỷ lệ hoàn thành giao dịch > 85%
- Tỷ lệ vượt ngân sách < 10%

## Tài liệu tham khảo

- [Flutter Bloc Documentation](https://bloclibrary.dev/docs/getting-started)
- [Supabase Documentation](https://supabase.com/docs)
- [Flutter Design Patterns](https://dart.dev/guides/language/language-tour)
- [Accessibility Guidelines](https://www.w3.org/WAI/WCAG21/quickref/)

## Liên hệ

- GitHub: [to-be-determined]
- Email: [to-be-determined]
- Slack: [to-be-determined]

---

*Được tạo bởi: AI Assistant*
*Ngày: 2025-06-23*
*Phiên bản: 1.0*