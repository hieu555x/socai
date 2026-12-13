<div align="center">

<img src="assets/icon/app_icon.png" alt="Logo Sổ Cái" width="96" />

# Sổ Cái

**Ứng dụng quản lý chi tiêu cá nhân và sổ nợ cho người Việt.**

Ghi lại thu nhập, chi tiêu và các khoản vay — trong một giao diện gọn gàng, dễ sử dụng và đồng bộ trên Android, iOS và Web.

[![Flutter](https://img.shields.io/badge/Flutter-Flutter-blue?logo=flutter&logoColor=white)](https://docs.flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-3.13-blue?logo=dart&logoColor=white)](https://dart.dev/)
[![Supabase](https://img.shields.io/badge/Supabase-Auth%20%C2%B7%20PostgreSQL%20%C2%B7%20Realtime-3ECF8E?logo=supabase&logoColor=white)](https://supabase.com/)

</div>

---

## Sổ Cái là gì?

**Sổ Cái** là ứng dụng giúp bạn theo dõi dòng tiền mà không cần nhớ từng khoản chi trong đầu.

Bạn có thể ghi lại giao dịch hằng ngày, xem lại biểu đồ chi tiêu và quản lý các mối nợ với bạn bè hoặc người thân. Dữ liệu được lưu trên Supabase và cập nhật theo thời gian thực giữa các thiết bị.

> [!NOTE]
> Sổ Cái được xây dựng bằng Flutter, BLoC và Supabase. Mã nguồn hiện được cấu hình cho Android, iOS và Web, với tiền tệ và định dạng mặc định theo Việt Nam.

## Vì sao chọn Sổ Cái?

- **Nhìn rõ tiền đang ở đâu:** theo dõi thu nhập, chi tiêu và số dư trên một màn hình tổng quan.
- **Không bỏ sót khoản nợ:** biết ai đang nợ bạn, bạn đang nợ ai và từng người đã trả bao nhiêu.
- **Ghi nhanh trong vài chạm:** nhập số tiền bằng bàn phím nhanh, chọn danh mục, ghi chú và ngày.
- **Đọc dữ liệu dễ hơn:** biểu đồ cơ cấu chi tiêu, xu hướng 7 ngày và tổng hợp theo từng danh mục.
- **Luôn cập nhật:** các thay đổi từ thiết bị khác có thể được đồng bộ qua Supabase Realtime.
- **Giao diện theo sở thích:** hỗ trợ sáng, tối và nhiều màu chủ đạo.

## Tính năng chính

### Quản lý giao dịch

- Thêm, sửa và xóa giao dịch thu nhập hoặc chi tiêu.
- Chọn danh mục, ghi chú và ngày giao dịch.
- Nhập số tiền bằng bàn phím nhanh với các mức gợi ý tiện dụng.
- Tìm kiếm và lọc danh sách theo loại giao dịch.
- Xem lịch sử giao dịch theo từng ngày và tổng thu/chi trong ngày.

### Sổ nợ rõ ràng theo chiều tiền

Sổ nợ hỗ trợ bốn thao tác chính:

- **Tôi cho vay**
- **Tôi đi vay**
- **Họ trả lại tôi**
- **Tôi trả lại họ**

Ứng dụng gom các khoản theo từng người, tính số dư còn lại theo cả hai chiều và hiển thị rõ:

- Họ đã trả tôi bao nhiêu.
- Tôi đã trả họ bao nhiêu.
- Ai hiện đang nợ ai và số tiền còn lại.

Người dùng có thể xem từng khoản theo thứ tự thời gian, sửa hoặc xóa riêng từng dòng, đồng thời đổi tên người liên quan cho toàn bộ nhóm khoản nợ.

### Tổng quan và báo cáo

- Thẻ số dư, tổng thu nhập và tổng chi tiêu.
- Biểu đồ tròn thể hiện cơ cấu theo danh mục.
- Biểu đồ cột thể hiện thu nhập hoặc chi tiêu trong 7 ngày gần nhất.
- Mức trung bình theo ngày và danh sách giao dịch gần đây.
- Định dạng tiền VND theo chuẩn Việt Nam.

### Đồng bộ và cá nhân hóa

- Đồng bộ giao dịch theo thời gian thực với Supabase.
- Chế độ sáng, tối và theo hệ thống.
- Chọn màu chủ đạo, thay đổi ngay trên toàn bộ ứng dụng.
- Lưu lựa chọn giao diện bằng `shared_preferences`.
- Navigation dạng pill với 5 khu vực: Giao dịch, Báo cáo, Tổng quan, Sổ nợ và Cài đặt.
- Nav bar tự ẩn trên các màn hình thêm giao dịch/thêm khoản nợ và tự hiện lại khi quay về.

## Trải nghiệm trong ứng dụng

| Khu vực | Chức năng chính |
| --- | --- |
| **Tổng quan** | Số dư, thu nhập, chi tiêu, thẻ tiến độ chi tiêu và giao dịch gần đây |
| **Giao dịch** | Lịch sử, tìm kiếm, lọc và thêm/sửa/xóa giao dịch |
| **Báo cáo** | Cơ cấu theo danh mục và xu hướng 7 ngày |
| **Sổ nợ** | Tổng hợp khoản vay, khoản trả và lịch sử theo từng người |
| **Cài đặt** | Giao diện, màu sắc chủ đạo, tùy chọn và đăng xuất |

## Công nghệ

| Lớp | Công nghệ |
| --- | --- |
| Giao diện | Flutter, Material 3, `CustomPainter` |
| Quản lý state | `flutter_bloc`, Cubit, `Equatable` |
| Điều hướng | `go_router`, `StatefulShellRoute` |
| Backend | Supabase Auth, PostgreSQL, Realtime, Row Level Security |
| Định dạng | `intl` với locale `vi_VN` và tiền tệ VND |
| Môi trường | `flutter_dotenv`, `shared_preferences` |
| Mô hình dữ liệu | `json_serializable`, `build_runner` |
| Kiểm thử | `flutter_test`, `bloc_test`, `mocktail` |

## Kiến trúc tổng quan

```mermaid
flowchart LR
    UI[Flutter UI] --> State[BLoC / Cubit]
    State --> Auth[Supabase Auth]
    State --> Data[(PostgreSQL)]
    State --> Realtime[Supabase Realtime]
    Auth --> RLS[Row Level Security]
    Data --> RLS
```

Mã nguồn được tổ chức theo hướng feature-first:

```text
socai/
├── lib/
│   ├── core/
│   │   ├── blocs/       # Auth, category, theme, transaction
│   │   ├── config/      # App và Supabase configuration
│   │   ├── models/      # Transaction, category, budget models
│   │   ├── routing/     # GoRouter và shell navigation
│   │   ├── services/    # Debt và budget services
│   │   ├── theme/       # Material 3 light/dark themes
│   │   └── widgets/     # Shared UI components
│   ├── features/
│   │   ├── auth/        # Đăng nhập, đăng ký, quên mật khẩu
│   │   ├── dashboard/   # Tổng quan tài chính
│   │   ├── debt/        # Sổ nợ và thêm khoản nợ
│   │   ├── reports/     # Biểu đồ và báo cáo
│   │   ├── settings/    # Giao diện và tài khoản
│   │   ├── splash/      # Màn hình khởi động
│   │   └── transactions/# Lịch sử, form và chi tiết giao dịch
│   └── main.dart
├── supabase/migrations/ # Database schema, RLS và seed data
├── test/                # Unit, widget và navigation tests
├── giaodien/            # HTML design references
└── docs/                # Feature specifications
```

## Chạy dự án

### Yêu cầu

- Flutter stable với Dart `^3.13.5`.
- Một project [Supabase](https://supabase.com).
- Supabase CLI nếu muốn áp dụng migration bằng dòng lệnh.

### 1. Cài dependencies

```bash
flutter pub get
```

### 2. Tạo database

Áp dụng các migration trong `supabase/migrations/` theo thứ tự tên file.

Có thể dùng Supabase CLI:

```bash
supabase link --project-ref your-project-ref
supabase db push
```

Hoặc mở **SQL Editor** trong Supabase Dashboard và chạy từng file theo thứ tự:

```text
supabase/migrations/20240101000000_create_users_table.sql
supabase/migrations/20240101000001_create_categories_table.sql
supabase/migrations/20240101000002_create_transactions_table.sql
supabase/migrations/20240101000003_create_budgets_table.sql
supabase/migrations/20240101000004_fix_users_rls.sql
supabase/migrations/20240101000005_enable_realtime.sql
supabase/migrations/20240101000006_fix_budgets_view.sql
supabase/migrations/20240101000007_budgets_upsert_key.sql
supabase/migrations/20240101000008_transaction_date_timestamp.sql
```

Hướng dẫn chi tiết về schema, seed categories và RLS nằm trong [`supabase/README.md`](supabase/README.md).

### 3. Cấu hình biến môi trường

Tạo file `.env` ở thư mục gốc:

```ini
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key
```

> [!IMPORTANT]
> Chỉ dùng `anon`/`publishable` key trong ứng dụng. Không đưa `service_role` key vào mã nguồn hoặc cấu hình build. File `.env` đang được khai báo là Flutter asset, vì vậy cần có file này khi chạy hoặc build ứng dụng.

### 4. Chạy ứng dụng

```bash
flutter run
```

Chọn thiết bị Android, iOS, Chrome hoặc Edge theo yêu cầu của Flutter.

## Kiểm thử và code generation

```bash
# Chạy toàn bộ test
flutter test

# Kiểm tra static analysis
flutter analyze

# Tạo lại code cho model json_serializable
dart run build_runner build -d

# Format mã nguồn
dart format .
```

Bộ test hiện bao phủ các luồng auth, form giao dịch, dashboard, sổ nợ, logic tính nợ, điều hướng, trạng thái theme và hành vi của các widget chính.

## Build bản phát hành

```bash
# Android APK
flutter build apk --release

# Android App Bundle cho Google Play
flutter build appbundle --release

# Flutter Web
flutter build web --release

# iOS — cần macOS và Xcode
flutter build ios --release
```

Tạo lại launcher icon sau khi thay đổi asset:

```bash
dart run flutter_launcher_icons
```

## Tình trạng dự án

Tài liệu [`PROJECT-PLAN.md`](PROJECT-PLAN.md) theo dõi trạng thái và ưu tiên triển khai chi tiết. Các hạng mục đang được ưu tiên gồm:

- Bộ lọc và thống kê theo ngày, tuần, tháng.
- Giao diện cấu hình ngân sách và cảnh báo vượt hạn mức.
- Biểu đồ dòng tiền tương tác và dự báo tài chính.
- Phân trang cho lịch sử giao dịch lớn.
- Import/export dữ liệu, đa tiền tệ và thông báo ngân sách.
- CI/CD, monitoring và quy trình phát hành production.

> [!WARNING]
> Trước khi phát hành production, cần kiểm tra lại quyền truy cập của RPC/view, bổ sung integration test cho RLS và hoàn thiện signing/deployment cho Firebase, Google Play và App Store.

## Tài liệu liên quan

- [Kế hoạch dự án](PROJECT-PLAN.md)
- [Hướng dẫn thiết lập Supabase](supabase/README.md)
- [Các mẫu thiết kế giao diện](giaodien/)
- [Đặc tả tính năng](docs/superpowers/specs/)
