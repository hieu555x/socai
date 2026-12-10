import 'package:flutter_dotenv/flutter_dotenv.dart';

class SupabaseConfig {
  // ============================================================
  // SUPABASE CONFIGURATION
  // ============================================================
  //
  // To set up Supabase:
  // 1. Go to https://app.supabase.com and create a new project
  // 2. Go to Project Settings > API
  // 3. Copy your Project URL and anon/public key
  // 4. Add to .env file:
  //    SUPABASE_URL=https://your-project.supabase.co
  //    SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
  //
  // IMPORTANT: Never commit your actual credentials to version control!
  // ============================================================

  /// Your Supabase project URL
  /// Example: 'https://xyzcompany.supabase.co'
  static String get supabaseUrl =>
      dotenv.env['SUPABASE_URL'] ?? 'YOUR_SUPABASE_URL';

  /// Your Supabase anon/public key
  /// Example: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...'
  static String get supabaseAnonKey =>
      dotenv.env['SUPABASE_ANON_KEY'] ?? 'YOUR_SUPABASE_ANON_KEY';

  /// Check if Supabase is properly configured
  static bool get isConfigured =>
      supabaseUrl != 'YOUR_SUPABASE_URL' &&
      supabaseAnonKey != 'YOUR_SUPABASE_ANON_KEY';
}
