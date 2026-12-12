import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/category_model.dart';
import '../models/transaction_model.dart';

/// Category names that make up the debt ledger (Sổ nợ). Matching is by
/// NAME because category ids differ per user/database. These three
/// categories are hidden from the regular transaction form's picker —
/// debts are recorded in the dedicated Sổ nợ screen instead.
const kDebtLendCategoryName = 'Cho mượn';
const kDebtReturnedCategoryName = 'Được trả';
const kDebtBorrowedCategoryName = 'Được mượn';

/// Fallback person label when a debt transaction has no description.
const kUnknownDebtPerson = 'Không rõ';

bool isDebtCategoryName(String? name) =>
    name == kDebtLendCategoryName ||
    name == kDebtReturnedCategoryName ||
    name == kDebtBorrowedCategoryName;

/// One aggregated debt line per person for the Sổ nợ screen.
///
/// The ledger nets every debt transaction of a person:
/// net = (Được trả + Được mượn) − (Cho mượn)
/// — net < 0: the person still owes me ([kind] = lend)
/// — net > 0: I still owe them ([kind] = borrow)
/// — net == 0: fully settled.
class DebtEntry {
  final String person;

  /// Null when fully settled.
  final DebtKind? kind;

  /// Open debt magnitude (positive). For settled entries: the amount of
  /// the last (settling) transaction, shown with a line-through.
  final double amount;

  final DateTime lastDate;
  final int transactionCount;
  final bool settled;

  const DebtEntry({
    required this.person,
    required this.kind,
    required this.amount,
    required this.lastDate,
    required this.transactionCount,
    required this.settled,
  });

  bool get isLend => !settled && kind == DebtKind.lend;
  bool get isBorrow => !settled && kind == DebtKind.borrow;
}

enum DebtKind { lend, borrow }

/// Sums debt-related transactions per person.
///
/// A transaction belongs to the ledger when its joined category name is
/// one of [kDebtLendCategoryName], [kDebtReturnedCategoryName] or
/// [kDebtBorrowedCategoryName]. The person is the transaction description
/// (the note field) — empty descriptions fall under [kUnknownDebtPerson].
List<DebtEntry> computeDebts(List<TransactionModel> transactions) {
  final outByPerson = <String, double>{};
  final inByPerson = <String, double>{};
  final lastDateByPerson = <String, DateTime>{};
  final countByPerson = <String, int>{};

  for (final t in transactions) {
    if (!isDebtCategoryName(t.category?.name)) continue;
    final person = (t.description ?? '').trim().isEmpty
        ? kUnknownDebtPerson
        : t.description!.trim();
    if (t.type == 'expense') {
      outByPerson[person] = (outByPerson[person] ?? 0) + t.amount;
    } else {
      inByPerson[person] = (inByPerson[person] ?? 0) + t.amount;
    }
    final date = t.transactionDate;
    final previous = lastDateByPerson[person];
    if (previous == null || date.isAfter(previous)) {
      lastDateByPerson[person] = date;
    }
    countByPerson[person] = (countByPerson[person] ?? 0) + 1;
  }

  final entries = <DebtEntry>[];
  for (final person in countByPerson.keys) {
    final net = (inByPerson[person] ?? 0) - (outByPerson[person] ?? 0);
    final lastDate = lastDateByPerson[person]!;
    if (net < 0) {
      entries.add(
        DebtEntry(
          person: person,
          kind: DebtKind.lend,
          amount: -net,
          lastDate: lastDate,
          transactionCount: countByPerson[person]!,
          settled: false,
        ),
      );
    } else if (net > 0) {
      entries.add(
        DebtEntry(
          person: person,
          kind: DebtKind.borrow,
          amount: net,
          lastDate: lastDate,
          transactionCount: countByPerson[person]!,
          settled: false,
        ),
      );
    } else {
      // Fully settled — surface the settling transaction's amount.
      final settlingAmount =
          (inByPerson[person] ?? 0) >= (outByPerson[person] ?? 0)
          ? (inByPerson[person] ?? 0)
          : (outByPerson[person] ?? 0);
      entries.add(
        DebtEntry(
          person: person,
          kind: null,
          amount: settlingAmount,
          lastDate: lastDate,
          transactionCount: countByPerson[person]!,
          settled: true,
        ),
      );
    }
  }

  // Active debts first (largest amount first), then settled (newest first).
  entries.sort((a, b) {
    if (a.settled != b.settled) return a.settled ? 1 : -1;
    if (a.settled && b.settled) return b.lastDate.compareTo(a.lastDate);
    return b.amount.compareTo(a.amount);
  });
  return entries;
}

/// Groups debt-ledger transactions by the person label used by
/// [computeDebts] (trimmed description, or [kUnknownDebtPerson]) so the
/// Sổ nợ screen can edit every row behind one aggregated card.
Map<String, List<TransactionModel>> groupDebtTransactionsByPerson(
  List<TransactionModel> transactions,
) {
  final byPerson = <String, List<TransactionModel>>{};
  for (final t in transactions) {
    if (!isDebtCategoryName(t.category?.name)) continue;
    final person = (t.description ?? '').trim().isEmpty
        ? kUnknownDebtPerson
        : t.description!.trim();
    (byPerson[person] ??= []).add(t);
  }
  return byPerson;
}

/// Picks the category a SETTLE action records with: settling a lending
/// debt creates a 'Được trả' income; settling a borrowing debt creates a
/// 'Cho mượn' expense. Null when the category is missing (not seeded).
CategoryModel? settlementCategoryFor({
  required DebtKind kind,
  required List<CategoryModel> categories,
}) {
  final name = kind == DebtKind.lend
      ? kDebtReturnedCategoryName
      : kDebtLendCategoryName;
  final type = kind == DebtKind.lend ? 'income' : 'expense';
  return categories.where((c) => c.name == name && c.type == type).firstOrNull;
}

/// Picks the category a NEW debt entry records with: lending creates a
/// 'Cho mượn' expense; borrowing creates a 'Được mượn' income.
CategoryModel? debtCreationCategoryFor({
  required DebtKind kind,
  required List<CategoryModel> categories,
}) {
  final name = kind == DebtKind.lend
      ? kDebtLendCategoryName
      : kDebtBorrowedCategoryName;
  final type = kind == DebtKind.lend ? 'expense' : 'income';
  return categories.where((c) => c.name == name && c.type == type).firstOrNull;
}

/// Creates the three debt-ledger categories for the signed-in user when
/// they don't exist yet (idempotent) and returns the current trio.
///
/// Categories are user-owned (is_default = false) so RLS allows the
/// insert; classification elsewhere matches by NAME.
class DebtCategoryService {
  SupabaseClient get _client => Supabase.instance.client;

  Future<List<CategoryModel>> ensureDebtCategories() async {
    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) return const [];

      final wanted = <(String, String, String, String)>[
        // (name, type, icon, color)
        (kDebtLendCategoryName, 'expense', 'call_made', '#FF9800'),
        (kDebtReturnedCategoryName, 'income', 'handshake', '#4CAF50'),
        (kDebtBorrowedCategoryName, 'income', 'call_received', '#2196F3'),
      ];

      final response = await _client.from('categories').select();
      final existing = (response as List)
          .map((json) => CategoryModel.fromJson(json as Map<String, dynamic>))
          .toList();
      final have = existing.map((c) => '${c.name}|${c.type}').toSet();

      for (final (name, type, icon, color) in wanted) {
        if (have.contains('$name|$type')) continue;
        await _client.from('categories').insert({
          'name': name,
          'type': type,
          'icon': icon,
          'color': color,
          'user_id': userId,
          'is_default': false,
        });
      }

      // Re-read so the returned models carry real ids.
      final refreshed = await _client.from('categories').select();
      final all = (refreshed as List)
          .map((json) => CategoryModel.fromJson(json as Map<String, dynamic>))
          .toList();
      return all.where((c) => isDebtCategoryName(c.name)).toList();
    } catch (_) {
      // Seeding is best-effort — never break the screen on a network error.
      return const [];
    }
  }
}
