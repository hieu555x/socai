/// Budget row — mirrors the Supabase `budgets` table.
///
/// Source of truth for limits and alert thresholds, per user account.
/// Threshold semantics: DB stores a PERCENT (0–100, DECIMAL(5,2)); this
/// model stores a RATIO (0.75–0.90) to match the rest of the app — see
/// [thresholdFromDb] / [thresholdToDb].
class BudgetModel {
  final String id;
  final String userId;

  /// Null → total (overall) budget; non-null → per-category budget.
  final String? categoryId;

  /// Null → use the category's name, or "Tổng".
  final String? name;

  /// Monthly limit in VND.
  final double amount;

  /// Alert ratio 0–1 (DB percent ÷ 100).
  final double warnThreshold;

  final bool alertEnabled;

  const BudgetModel({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.name,
    required this.amount,
    required this.warnThreshold,
    required this.alertEnabled,
  });

  /// True for the overall (total) budget row.
  bool get isTotal => categoryId == null;

  factory BudgetModel.fromJson(Map<String, dynamic> json) {
    return BudgetModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      categoryId: json['category_id'] as String?,
      name: json['name'] as String?,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      warnThreshold: thresholdFromDb(
        (json['alert_threshold'] as num?)?.toDouble(),
      ),
      alertEnabled: (json['alert_enabled'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'user_id': userId,
      'category_id': categoryId,
      'name': name,
      'amount': amount,
      'alert_threshold': thresholdToDb(warnThreshold),
      'alert_enabled': alertEnabled,
      'period': 'monthly',
      'start_date': firstOfMonthIso(),
      'is_active': true,
    };
  }

  /// DB alert_threshold is a percent (0–100); app uses a ratio (0–1).
  static double thresholdFromDb(double? percent) {
    final p = (percent ?? 80.0) / 100.0;
    return p.clamp(0.0, 1.0);
  }

  static double? thresholdToDb(double? ratio) {
    if (ratio == null) return 80.0;
    return (ratio * 100).clamp(0.0, 100.0);
  }
}

/// ISO date (yyyy-MM-dd) of the first day of the current month — the
/// start_date every monthly budget is anchored to, so the unique index
/// (user, category, period, start_date) makes upserts idempotent.
String firstOfMonthIso() {
  final now = DateTime.now();
  final first = DateTime(now.year, now.month, 1);
  return '${first.year.toString().padLeft(4, '0')}-'
      '${first.month.toString().padLeft(2, '0')}-'
      '01';
}
