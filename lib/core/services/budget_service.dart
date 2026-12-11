import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/budget_model.dart';

/// Reads and writes budget rows on Supabase.
///
/// All limits/thresholds live on the `budgets` table (RLS-scoped to the
/// signed-in user). Saving is select-then-update-or-insert keyed on
/// (user_id, category, monthly period, start_date) — matching the
/// uq_budget_user_category_month constraint from migration 0007.
class BudgetService {
  SupabaseClient get _client => Supabase.instance.client;

  /// Loads all active monthly budgets of the current user, anchored to the
  /// current month. Returns an empty list when not signed in or on error.
  Future<List<BudgetModel>> loadBudgets() async {
    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) return const [];

      final response = await _client
          .from('budgets')
          .select()
          .eq('user_id', userId)
          .eq('period', 'monthly')
          .eq('start_date', firstOfMonthIso())
          .eq('is_active', true);

      return (response as List)
          .map((json) => BudgetModel.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (_) {
      // Offline / table missing — callers fall back to defaults.
      return const [];
    }
  }

  /// Upserts the TOTAL (overall) monthly budget.
  Future<void> saveTotalBudget({
    required double amount,
    required double warnThreshold,
  }) async {
    final userId = _requireUserId();
    await _save(
      userId: userId,
      categoryId: null,
      name: 'Tổng',
      amount: amount,
      warnThreshold: warnThreshold,
    );
  }

  /// Upserts a per-category monthly budget.
  Future<void> saveCategoryBudget({
    required String categoryId,
    required String categoryName,
    required double amount,
    required double warnThreshold,
  }) async {
    final userId = _requireUserId();
    await _save(
      userId: userId,
      categoryId: categoryId,
      name: categoryName,
      amount: amount,
      warnThreshold: warnThreshold,
    );
  }

  /// Select-then-update-or-insert: robust across PostgREST versions
  /// (avoids onConflict targeting expression indexes, which the server
  /// rejects with 42703).
  Future<void> _save({
    required String userId,
    required String? categoryId,
    required String name,
    required double amount,
    required double warnThreshold,
  }) async {
    final existing = await _client
        .from('budgets')
        .select('id')
        .eq('user_id', userId)
        .eq('period', 'monthly')
        .eq('start_date', firstOfMonthIso())
        .eq('is_active', true)
        .filter(
          categoryId == null ? 'category_id' : 'category_id',
          categoryId == null ? 'is' : 'eq',
          categoryId == null ? null : categoryId,
        )
        .limit(1);

    final payload = {
      'user_id': userId,
      'category_id': categoryId,
      'name': name,
      'amount': amount,
      'alert_threshold': BudgetModel.thresholdToDb(warnThreshold),
      'alert_enabled': true,
      'period': 'monthly',
      'start_date': firstOfMonthIso(),
      'is_active': true,
    };

    if (existing.isNotEmpty) {
      final id = existing.first['id'] as String;
      await _client.from('budgets').update(payload).eq('id', id);
    } else {
      await _client.from('budgets').insert(payload);
    }
  }

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AuthException('Bạn cần đăng nhập để lưu ngân sách');
    }
    return userId;
  }
}
