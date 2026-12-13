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

## Quy ước trạng thái

- `[x]` — đã triển khai và có bằng chứng xác minh trong repository.
- `[ ]` — chưa hoàn tất; mỗi mục ghi rõ **Trạng thái**, **Bằng chứng** và **Việc cần làm**.
- **Một phần** — có implementation nhưng chưa đạt tiêu chí hoàn chỉnh của mục trong plan.
- **Chưa xác minh** — không thể kết luận từ repository, ví dụ trạng thái deploy hoặc cấu hình dịch vụ bên ngoài.

**Cập nhật gần nhất:** 13/12/2026 — đã review tĩnh mã nguồn, migration, test và cấu hình trong repository.

**Kết luận hiện tại:** ứng dụng core đã dùng được nhưng Giai đoạn 1 **chưa hoàn tất 100%**. Các blocker chính là CI/CD, RLS của RPC/view, lifecycle dữ liệu khi đổi tài khoản, luồng xác thực email/phone/2FA, cùng các hạng mục lọc theo thời gian, ngân sách và forecast.

## Giai đoạn triển khai

### Giai đoạn 1: Lập trình (2-3 tuần)

#### 1.1 Cài đặt dự án
- [x] Tạo project Flutter `socai` với cấu trúc Bloc architecture
  - Bằng chứng: `lib/main.dart:51-55`, `lib/core/blocs/`, `lib/features/`.
- [x] Thiết lập Supabase với schema: users, transactions, categories
  - Bằng chứng: `supabase/migrations/20240101000000_create_users_table.sql`, `20240101000001_create_categories_table.sql`, `20240101000002_create_transactions_table.sql`.
- [x] Cài đặt dependencies: flutter_bloc, supabase_flutter, go_router, fl_chart, intl
  - Bằng chứng: `pubspec.yaml:37-44`.
- [ ] Cấu hình CI/CD cho cả web và di động — **Trạng thái: Chưa triển khai**
  - Bằng chứng: không có workflow trong `.github/workflows/`; `README.md:125-130` chỉ hướng dẫn build thủ công.
  - Việc cần làm: thêm pipeline format, analyze, test, build web và Android; cấu hình secret CI.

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
- [ ] Implement đăng nhập bằng email/số điện thoại với supabase_auth — **Trạng thái: Một phần; hiện chỉ có email**
  - Bằng chứng: `lib/core/blocs/auth/auth_event.dart:10-36` và `lib/core/blocs/auth/auth_bloc.dart:33-75` chỉ dùng `email`.
  - Việc cần làm: bổ sung phone/OTP flow và cho `public.users` hỗ trợ email **hoặc** phone; migration hiện yêu cầu email `NOT NULL` tại `supabase/migrations/20240101000000_create_users_table.sql:14`.
- [ ] Xác thực email, xác thực hai yếu tố — **Trạng thái: Một phần; email flow sai, MFA chưa có**
  - Bằng chứng: có `EmailVerificationRequired` tại `lib/core/blocs/auth/auth_state.dart:31-33`, nhưng signup luôn phát `AuthSuccess` tại `lib/core/blocs/auth/auth_bloc.dart:49-75`; không có event MFA.
  - Việc cần làm: chỉ cấp session sau khi xác minh email, thêm resend verification và flow enroll/challenge/verify MFA.
- [ ] Chính sách RLS của Supabase: mỗi người dùng chỉ có thể truy cập dữ liệu của mình — **Trạng thái: Một phần; có đường vượt RLS**
  - Bằng chứng: policy owner có tại `supabase/migrations/20240101000002_create_transactions_table.sql:63-92`; RPC `get_monthly_totals` và `get_category_totals` dùng `SECURITY DEFINER` và nhận `p_user_id` tùy ý tại cùng file `:139-196`; các view không bật `security_invoker` tại `:98-133`.
  - Việc cần làm: kiểm tra `auth.uid()` trong RPC hoặc đổi sang `SECURITY INVOKER`, bật `security_invoker` cho view, thêm test hai user.
- [ ] Quên mật khẩu và đặt lại mật khẩu — **Trạng thái: Một phần; mới gửi email**
  - Bằng chứng: `lib/core/blocs/auth/auth_bloc.dart:143-153` gọi `resetPasswordForEmail`; chưa có route/event cập nhật mật khẩu mới.
  - Việc cần làm: xử lý `PASSWORD_RECOVERY`, `updateUser(password: ...)` và redirect allowlist.
- [ ] Chuẩn hóa vòng đời `AuthBloc` theo nghiệp vụ — **Trạng thái: Một phần**
  - Bằng chứng: nhiều nghiệp vụ khác nhau đều phát `AuthSuccess` tại `lib/core/blocs/auth/auth_bloc.dart:43-171`; `AuthStateChanged` chưa có nơi dispatch ổn định.
  - Việc cần làm: tách state authenticated/unauthenticated/verification/MFA/recovery và subscribe auth change tập trung.

**Bloc architecture:**
- `AuthBloc` — đang xử lý đăng nhập, đăng ký, đăng xuất, gửi reset email và restore session.
- `AuthEvent` — hiện có: `SignInRequested`, `SignUpRequested`, `SignOutRequested`, `PasswordResetRequested`, `AuthStateChanged`.
- `AuthState` — hiện có: `AuthInitial`, `AuthLoading`, `AuthSuccess`, `AuthFailure`, `EmailVerificationRequired`; cần tách nghiệp vụ theo trạng thái xác thực.

#### 1.3 Core features
- [ ] Thêm/sửa/xóa giao dịch với phân loại (thu nhập/chi tiêu) — **Trạng thái: Có implementation, còn lỗi correctness**
  - Bằng chứng: CRUD tại `lib/core/blocs/transaction/transaction_bloc.dart:172-355`; form tại `lib/features/transactions/transaction_form_screen.dart:182-224`.
  - Còn lỗi: sửa giao dịch không truyền `notes` tại `transaction_form_screen.dart:195-213`; mọi `TransactionOperationSuccess` có thể đóng nhầm form tại `:233-247`; chưa khóa submit nên có thể double-submit.
  - Việc cần làm: bảo toàn toàn bộ field khi update, gắn operation/request ID và khóa action trong lúc đang ghi.
- [ ] Lọc theo ngày (theo dõi hàng ngày, hàng tuần, hàng tháng) — **Trạng thái: Chưa triển khai bộ lọc thời gian**
  - Bằng chứng: danh sách chỉ lọc loại và tìm kiếm tại `lib/features/transactions/transaction_list_screen.dart:182-197`; báo cáo dùng all-time cho donut và cố định 7 ngày cho trend tại `lib/features/reports/reports_screen.dart:119-123,469-480`.
  - Việc cần làm: thêm `DatePeriod`/`DateRange`, áp dụng cùng scope cho dashboard, history, reports và budgets; test boundary ngày đầu/cuối.
- [ ] Biểu đồ dòng tiền với gradient chuyển màu nhận tiền → chi tiêu — **Trạng thái: Một phần**
  - Bằng chứng: có donut và bar 7 ngày tự vẽ tại `lib/features/reports/reports_screen.dart:295-447,469-580`; `fl_chart` mới chỉ là dependency tại `pubspec.yaml:43`.
  - Còn thiếu: chưa có income/expense/net series cùng lúc, tooltip/touch và gradient theo nghiệp vụ.
  - Việc cần làm: dùng `fl_chart`, hiển thị net cash flow theo ngày và thêm semantic summary.
- [ ] Lập kế hoạch ngân sách với cảnh báo vượt ngân sách — **Trạng thái: Một phần; service có, UI chưa nối**
  - Bằng chứng: model/service tại `lib/core/models/budget_model.dart` và `lib/core/services/budget_service.dart:14-112`; dashboard hiện lấy toàn bộ income làm hạn mức và toàn bộ expense làm đã chi tại `lib/features/dashboard/dashboard_screen.dart:215-236`.
  - Còn thiếu: màn hình cấu hình ngân sách, threshold warning/exceeded, lưu/đọc budget thật; `BudgetService.loadBudgets()` đang nuốt lỗi thành empty list tại `budget_service.dart:16-35`.
  - Việc cần làm: nối service vào UI/Cubit, tính spent theo tháng hiện tại và hiển thị cảnh báo.
- [ ] Dự báo tài chính đơn giản — **Trạng thái: Chưa triển khai**
  - Bằng chứng: `lib/features/reports/reports_screen.dart` chỉ có donut, bar 7 ngày và trung bình; không có forecast/projection service hoặc state.
  - Việc cần làm: định nghĩa rolling average, số dư dự kiến cuối tháng và trường hợp thiếu dữ liệu.

**Bloc architecture:**
- `TransactionBloc` — xử lý tải, thêm, cập nhật, cập nhật nhiều dòng và xóa giao dịch.
- `TransactionEvent` — hiện có: `LoadTransactions`, `AddTransaction`, `UpdateTransaction`, `UpdateTransactions`, `DeleteTransaction`.
- `TransactionState` — hiện có: `TransactionInitial`, `TransactionLoading`, `TransactionLoaded`, `TransactionOperationSuccess`, `TransactionFailure`; success chưa gắn operation ID.

#### 1.4 Giao diện người dùng
- [x] Dashboard chính với cards thống kê nhận/xuất tiền nổi bật
  - Bằng chứng: `lib/features/dashboard/dashboard_screen.dart:178-213`, `lib/core/widgets/dashboard_widgets.dart:82-219`.
  - Lưu ý: card “Tổng ngân sách” hiện dùng income/expense giả lập, cần tách khỏi ngân sách thật.
- [ ] Biểu đồ tương tác theo dõi dòng tiền theo ngày — **Trạng thái: Một phần**
  - Bằng chứng: bar chart 7 ngày tĩnh tại `lib/features/reports/reports_screen.dart:469-528`; chưa có touch/tooltip.
  - Việc cần làm: dùng `fl_chart`, thêm interaction và dữ liệu net theo ngày.
- [ ] Thêm/sửa giao dịch nhanh — **Trạng thái: Có implementation, còn lỗi dữ liệu**
  - Bằng chứng: route/form tại `lib/core/routing/app_router.dart:173-195` và `lib/features/transactions/transaction_form_screen.dart:182-224`.
  - Việc cần làm: sửa lỗi mất `notes`, operation success đóng nhầm form và double-submit.
- [ ] Phân loại giao dịch — **Trạng thái: Một phần; có race khi đổi loại nhanh**
  - Bằng chứng: picker tại `lib/features/transactions/transaction_form_screen.dart:407-495`; `CategoryCubit` không hủy response cũ tại `lib/core/blocs/category/category_cubit.dart:55-79`.
  - Việc cần làm: ràng buộc category theo `type` hiện tại, thêm request generation/token và test response đến sai thứ tự.
- [ ] Báo cáo theo thời gian — **Trạng thái: Một phần**
  - Bằng chứng: donut dùng all-time tại `lib/features/reports/reports_screen.dart:119-123`; trend chỉ 7 ngày tại `:469-486`; chưa có period selector.
  - Việc cần làm: thêm bộ chọn Ngày/Tuần/Tháng và áp dụng đồng nhất cho donut, chart, average.
- [x] Navigation shell và tự ẩn/hiện nav bar trên subpage — **Trạng thái: Đã có implementation và test**
  - Bằng chứng: root-hosted subpage tại `lib/core/routing/app_router.dart:173-213`; lifecycle observer tại `lib/core/widgets/dashboard_widgets.dart:547-632`; test tại `test/shell_nav_bar_behaviour_test.dart`.
- [x] Light/dark mode — **Trạng thái: Đã có implementation**
  - Bằng chứng: `lib/main.dart:90-106`, `lib/core/theme/app_theme.dart`, `lib/features/settings/settings_screen.dart:208-257`.
  - Lưu ý: màu chart/track trong reports còn hard-code, cần rà contrast dark mode.

#### 1.5 Testing và triển khai
- [ ] Unit tests cho Bloc (`bloc_test` package) — **Trạng thái: Một phần**
  - Bằng chứng: có `bloc_test` tại `pubspec.yaml:39`; chưa có test trực tiếp cho `TransactionBloc`/`CategoryCubit`, hiện test chủ yếu là pure logic và widget test.
  - Việc cần làm: test CRUD payload, failure/retry, concurrent load, realtime và sign-out/sign-in.
- [x] Widget tests cho Flutter — **Trạng thái: Đã có bộ test**
  - Bằng chứng: `test/dashboard_screen_test.dart`, `test/transaction_form_screen_test.dart`, `test/debt_screen_test.dart`, `test/add_debt_screen_test.dart` và các test navigation.
  - Khoảng trống: chưa có test reports/budget/date filter, chart semantics và authenticated happy path đầy đủ.
- [ ] Integration tests cho Supabase integration — **Trạng thái: Chưa triển khai**
  - Bằng chứng: có dependency `integration_test` tại `pubspec.yaml:67-68`, nhưng không có bộ integration test trong `test/`.
  - Việc cần làm: test RLS hai user, transaction CRUD, budget upsert và debt category seeding trên test project.
- [ ] Triển khai lên Firebase Hosting (web) và App Store (di động) — **Trạng thái: Chưa xác minh**
  - Bằng chứng: repository có cấu hình `web/` và `ios/`, nhưng không có `firebase.json`, Fastlane hoặc artifact/deploy record.
  - Việc cần làm: xác minh signing, CI artifact, Firebase release và submission App Store; lưu deployment checklist.
- [ ] Sửa các ignore rule có thể làm fresh clone thiếu SQL/test — **Trạng thái: Cần xác minh trước khi phát hành**
  - Bằng chứng: `.gitignore:71-72` ignore `*.sql` và `/test`; trạng thái track thực tế không thể xác minh vì không chạy Git.
  - Việc cần làm: đảm bảo migrations và tests bắt buộc được track trong repository.

**Tiến độ triển khai:** Giai đoạn 1 **chưa hoàn tất 100%**. Core transaction, dashboard cơ bản, dark mode, navigation và sổ nợ đã có implementation; CI, security hardening, auth nâng cao, date filtering, budget UI/alert và forecast vẫn là backlog.

### Giai đoạn 2: Mở rộng (2 tuần)

#### 2.1 Tính năng nâng cao
- [ ] Multiple currency support (có thể mở rộng từ VND) — **Trạng thái: Chưa triển khai**
  - Bằng chứng: transaction chỉ có `double amount` tại `lib/core/models/transaction_model.dart:12-16`; UI hard-code VND.
- [ ] Chia sẻ gia đình (khóa lại cho tương lai) — **Trạng thái: Chưa triển khai**
  - Bằng chứng: RLS transaction chỉ cho owner tại `supabase/migrations/20240101000002_create_transactions_table.sql:63-92`.
- [ ] Import/Export dữ liệu — **Trạng thái: Chưa triển khai**
  - Bằng chứng: chỉ có JSON mapping model, chưa có service/screen import-export.
- [ ] Notification push cho vượt ngân sách — **Trạng thái: Chưa triển khai**
  - Bằng chứng: chưa có notification dependency; budget alert cũng chưa hoàn thiện.
  - Thứ tự: hoàn thiện budget alert trước, rồi thêm Edge Function/background trigger và preferences.

#### 2.2 Performance và maintainability
- [ ] Lazy loading cho lịch sử giao dịch lớn — **Trạng thái: Chưa triển khai**
  - Bằng chứng: bloc tải toàn bộ transactions tại `lib/core/blocs/transaction/transaction_bloc.dart:153-161`; list dựng toàn bộ group bằng `ListView(children: ...)` tại `lib/features/transactions/transaction_list_screen.dart:128-178`.
  - Việc cần làm: cursor pagination theo `(transaction_date,id)`, server-side range query và `ListView.builder`.
- [ ] Image optimization cho receipts — **Trạng thái: Chưa triển khai**
  - Bằng chứng: mới chỉ có field `receiptImageUrl` tại `lib/core/models/transaction_model.dart:21-26`; chưa có picker/upload/resize/compress.
  - Việc cần làm: resize/compress trước upload, giới hạn kích thước và dùng private/signed storage.
- [ ] Caching dữ liệu với Supabase — **Trạng thái: Một phần; chỉ cache in-memory**
  - Bằng chứng: `TransactionBloc` giữ state tại `lib/core/blocs/transaction/transaction_state.dart:18-25`; `CategoryCubit` cache theo type tại `lib/core/blocs/category/category_cubit.dart:55-63`.
  - Việc cần làm: TTL/version cache, invalidation theo realtime và xử lý offline rõ ràng.
- [ ] Code splitting cho web — **Trạng thái: Chưa triển khai**
  - Bằng chứng: `lib/core/routing/app_router.dart:8-16` import trực tiếp toàn bộ feature screens.
  - Việc cần làm: defer import theo feature và đo bundle size trước/sau release.

### Giai đoạn 3: Triển khai và hỗ trợ (1 tuần)

#### 3.1 Production readiness
- [ ] Production builds cho cả web và di động — **Trạng thái: Chưa xác minh**
  - Bằng chứng: có cấu hình platform/version trong repository, nhưng lần review này không xác minh release build và signing cho từng store.
  - Việc cần làm: CI build web/APK/App bundle, kiểm tra signing và artifact checksum.
- [ ] Monitoring và alerting — **Trạng thái: Chưa triển khai**
  - Bằng chứng: `lib/main.dart:15-55` chỉ khởi tạo SDK/bloc; phần lớn lỗi dùng `print` trong `lib/core/blocs/transaction/transaction_bloc.dart`.
  - Việc cần làm: structured logging, crash reporting, API latency/error monitoring và alert rules.
- [ ] Documentation cho người dùng cuối — **Trạng thái: Một phần**
  - Bằng chứng: `README.md` có hướng dẫn developer, chưa có user guide end-to-end cho auth, ngân sách và sổ nợ.
  - Việc cần làm: bổ sung hướng dẫn sử dụng và troubleshooting.
- [ ] Support cho các vấn đề phổ biến — **Trạng thái: Chưa triển khai**
  - Bằng chứng: chưa thấy FAQ, troubleshooting guide hoặc issue template trong `.github/`.
  - Việc cần làm: chuẩn bị FAQ, issue template và quy trình escalation.

## Backlog ưu tiên từ code review

### P0 — Security và data isolation

- [ ] Sửa RPC/view có thể vượt RLS tại `supabase/migrations/20240101000002_create_transactions_table.sql:98-196` và migration liên quan.
- [ ] Clear/reload `TransactionBloc` và `CategoryCubit` khi sign-out/sign-in để không giữ dữ liệu tài khoản cũ; bằng chứng: `lib/core/blocs/transaction/transaction_bloc.dart:26-38`, `lib/main.dart:51-55`.
- [ ] Bảo vệ profile verification flags khỏi client update; bằng chứng: `supabase/migrations/20240101000000_create_users_table.sql:19-21,66-72`.
- [ ] Thêm integration test hai user cho SELECT/INSERT/UPDATE/DELETE, views và RPC.

### P1 — Correctness và auth

- [ ] Gắn operation/request ID cho mutation và success listener để không đóng nhầm form; bằng chứng: `lib/core/blocs/transaction/transaction_state.dart:27-34`, `lib/features/transactions/transaction_form_screen.dart:233-247`.
- [ ] Khóa submit trong lúc Add/Update/Delete/Settle/Repayment để chống double-submit.
- [ ] Bảo toàn `notes` và mọi field chưa sửa khi cập nhật giao dịch; bằng chứng: `lib/features/transactions/transaction_form_screen.dart:195-213`.
- [ ] Xử lý race category khi đổi Thu nhập/Chi tiêu; bằng chứng: `lib/core/blocs/category/category_cubit.dart:55-79`.
- [ ] Hoàn thiện email verification, password recovery, phone auth và MFA.
- [ ] Chốt business rule repayment-only và dùng định danh ổn định cho debt category/kind thay vì chỉ dựa vào tên.

### P2 — Product completeness và quality

- [ ] Nối Budget UI, lưu hạn mức thật và hiển thị warning/exceeded.
- [ ] Thêm date period selector và server-side date filtering.
- [ ] Hoàn thiện cash-flow chart tương tác và forecast.
- [ ] Thêm pagination, persistent cache/offline strategy và web code splitting.
- [ ] Thêm CI/CD, release build, monitoring, user documentation và support process.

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
*Cập nhật review gần nhất: 2026-12-13*
*Phiên bản: 1.1*
