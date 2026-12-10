# Socai Expense Tracker

This project is a personal expense management application built with Flutter using Bloc architecture and Supabase integration.

## Features

- **Authentication**: Sign in with email/phone using Supabase Auth
- **Expense Tracking**: Add, edit, and delete transactions
- **Categorization**: Organize expenses into categories (income, expenses)
- **Dashboard**: View monthly statistics and charts
- **Planning**: Set budget goals and get alerts when exceeded
- **Forecasting**: Simple financial forecasting based on history
- **Security**: RLS policies in Supabase for data protection

## Architecture

This project follows the Bloc (Business Logic Component) architecture pattern:

### Core Components

#### Auth Bloc
- **Events**: `SignInRequested`, `SignUpRequested`, `SignOutRequested`, `PasswordResetRequested`, `AuthStateChanged`
- **States**: `AuthInitial`, `AuthLoading`, `AuthSuccess`, `AuthFailure`, `EmailVerificationRequired`
- **Responsibilities**: Handle authentication flows, manage user sessions

#### Transaction Bloc
- **Events**: `LoadTransactions`, `AddTransaction`, `UpdateTransaction`, `DeleteTransaction`
- **States**: `TransactionInitial`, `TransactionLoading`, `TransactionLoaded`, `TransactionOperationSuccess`, `TransactionFailure`
- **Responsibilities**: Manage transaction CRUD operations, handle data loading and caching

#### UI Layer
- **Login Screen**: Authentication interface
- **Dashboard Screen**: Main overview with statistics and charts
- **Transaction List Screen**: List of transactions with CRUD operations
- **Transaction Form Screen**: Form for adding/editing transactions

## Project Structure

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
│   │   └── services/
│   │       └── supabase_service.dart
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

## Technology Stack

### Frontend
- **Flutter**: Cross-platform mobile and web development
- **Dart**: Programming language
- **Bloc**: State management pattern
- **Go Router**: Navigation solution
- **Fl Chart**: Chart visualization
- **Supabase Flutter**: Backend integration

### Backend
- **Supabase**: Backend-as-a-service with PostgreSQL
- **PostgREST**: REST API for database operations
- **GoTrue**: Authentication service

### Other Tools
- **Git**: Version control
- **Firebase**: Hosting and analytics (optional)
- **Docker**: Development environment (optional)

## Installation

### Prerequisites
- Flutter SDK (latest stable)
- Dart SDK (compatible with Flutter)
- Supabase project with PostgreSQL database

### Setup Steps

1. **Clone the repository**
   ```bash
   git clone https://github.com/yourusername/socai.git
   cd socai
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Configure Supabase**
   - Create a Supabase project at [supabase.com](https://supabase.com)
   - Set up the `users`, `transactions`, and `categories` tables
   - Enable Row Level Security (RLS)
   - Get your Supabase URL and anonymous key

4. **Create environment file**
   Create `.env` file with your Supabase credentials:
   ```
   SUPABASE_URL=your-supabase-url
   SUPABASE_ANON_KEY=your-anon-key
   ```

5. **Run the app**
   ```bash
   flutter run
   ```

## Development

### Adding a new transaction
1. Navigate to the Dashboard screen
2. Tap the "+ Add Transaction" button
3. Select transaction type (Income or Expense)
4. Enter transaction details (amount, category, description)
5. Tap "Save" to add the transaction

### Managing transactions
- **Edit**: Tap the edit icon on any transaction
- **Delete**: Tap the delete icon and confirm deletion
- **Filter**: Use the filter options to view transactions by date or category

### Budget planning
1. Navigate to the Dashboard screen
2. Set up budgets for different categories
3. Get alerts when you exceed your budget
4. View spending trends in the charts

## Testing

### Unit Tests
- **AuthBloc tests**: Test authentication flows
- **TransactionBloc tests**: Test transaction CRUD operations
- **Widget tests**: Test UI components

### Integration Tests
- **Supabase integration**: Test database operations
- **Authentication tests**: Test login/logout functionality

## Deployment

### Web
```bash
flutter build web --release
```

### Mobile
**Android:**
```bash
flutter build apk --release
```

**iOS:**
```bash
flutter build ios --release
```

### CI/CD
The project includes GitHub Actions workflows for:
- **Testing**: Run tests on every push
- **Building**: Build and deploy to web/iOS/Android
- **Code Quality**: Linting and formatting checks

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Run the full test suite
6. Create a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For issues, questions, or feature requests, please:
- Open an issue on GitHub
- Contact the development team
- Check the documentation

---

**Note**: This project requires a Supabase account with proper database setup and RLS policies configured for secure operation.

## Project Status

**Current Phase**: Development
- ✅ Core Bloc architecture implemented
- ✅ Authentication system
- ✅ Transaction management
- ✅ Dashboard with charts
- ✅ Basic UI screens
- ❌ Complete testing
- ❌ Production deployment
- ❌ Advanced features (multi-currency, sharing)

**Next Steps**:
1. Implement comprehensive testing
2. Add advanced features
3. Optimize performance
4. Deploy to production
5. Add documentation and examples

---

*Built with ❤️ using Flutter and Bloc architecture*