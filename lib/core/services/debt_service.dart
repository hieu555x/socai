import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/category_model.dart';
import '../models/transaction_model.dart';

/// Category names that make up the debt ledger (Sổ nợ). Matching is by
/// NAME because category ids differ per user/database. These four
/// categories are hidden from the regular transaction form's picker —
/// debts are recorded in the dedicated Sổ nợ screen instead.
///
/// The four rows split the ledger by direction, so a person who is both
/// lent to and borrowed from can be netted exactly:
///
/// | Category     | Type     | Meaning                  | Direction |
/// |--------------|----------|--------------------------|-----------|
/// | Cho mượn     | expense  | I lent them money        | me → them |
/// | Được trả     | income   | they paid me back        | them → me |
/// | Được mượn    | income   | I borrowed from them     | them → me |
/// | Trả nợ       | expense  | I paid my debt back      | me → them |
const kDebtLendCategoryName = 'Cho mượn';
const kDebtReturnedCategoryName = 'Được trả';
const kDebtBorrowedCategoryName = 'Được mượn';
const kDebtRepaidCategoryName = 'Trả nợ';

/// Fallback person label when a debt transaction has no description.
const kUnknownDebtPerson = 'Không rõ';

/// Normalizes the person label used to group debt transactions.
String debtPersonName(String? description) {
  final person = (description ?? '').trim();
  return person.isEmpty ? kUnknownDebtPerson : person;
}

bool isDebtCategoryName(String? name) =>
    name == kDebtLendCategoryName ||
    name == kDebtReturnedCategoryName ||
    name == kDebtBorrowedCategoryName ||
    name == kDebtRepaidCategoryName;

/// One aggregated debt line per person for the Sổ nợ screen.
///
/// The ledger nets every debt transaction of a person:
///
/// net = (lending + repaidByMe) − (borrowed + repaidToMe)
///
/// — net < 0: the person still owes me ([kind] = lend)
/// — net > 0: I still owe them ([kind] = borrow)
/// — net == 0: fully settled.
///
/// The four totals are kept so the screen can show how much is still
/// owed and how much has already been paid back, even when the same
/// person appears on both sides of the ledger.
class DebtEntry {
  final String person;

  /// Null when fully settled.
  final DebtKind? kind;

  /// Open debt magnitude (positive). For settled entries: the amount of
  /// the last (settling) transaction, shown with a line-through.
  final double amount;

  /// Total I lent this person ('Cho mượn').
  final double lent;

  /// Total I borrowed from this person ('Được mượn').
  final double borrowed;

  /// Total this person paid me back ('Được trả').
  final double repaidToMe;

  /// Total I paid this person back ('Trả nợ').
  final double repaidByMe;

  final DateTime lastDate;
  final int transactionCount;
  final bool settled;

  const DebtEntry({
    required this.person,
    required this.kind,
    required this.amount,
    required this.lent,
    required this.borrowed,
    required this.repaidToMe,
    required this.repaidByMe,
    required this.lastDate,
    required this.transactionCount,
    required this.settled,
  });

  bool get isLend => !settled && kind == DebtKind.lend;
  bool get isBorrow => !settled && kind == DebtKind.borrow;

  /// Everything that changed hands as a repayment, in either direction.
  double get repaid => repaidToMe + repaidByMe;
}

enum DebtKind { lend, borrow }

/// The two big groups of the "Thêm khoản nợ" form.
enum DebtRecordGroup {
  /// Borrowing money — the ledger grows on one side.
  lending,

  /// Paying money back — the ledger shrinks on one side.
  repayment,
}

/// Which way the money moves for a record.
enum DebtMoneyFlow {
  /// Money leaves the user's pocket.
  moneyOut,

  /// Money arrives in the user's pocket.
  moneyIn,
}

/// The four entries the "Thêm khoản nợ" form can record.
enum DebtRecordKind {
  /// I lent someone money.
  lend,

  /// I borrowed money from someone.
  borrow,

  /// Someone paid me back.
  repaidToMe,

  /// I paid someone back.
  repaidByMe,
}

extension DebtRecordKindGroup on DebtRecordKind {
  /// The big group this entry belongs to.
  DebtRecordGroup get group => switch (this) {
    DebtRecordKind.lend || DebtRecordKind.borrow => DebtRecordGroup.lending,
    DebtRecordKind.repaidToMe ||
    DebtRecordKind.repaidByMe => DebtRecordGroup.repayment,
  };
}

/// The debt category and the money direction of one form entry.
///
/// Single source of truth: the category names live here so the form, the
/// settlement and the repayment popup can never drift apart.
({String categoryName, String type}) debtRecordSpec(DebtRecordKind kind) =>
    switch (kind) {
      DebtRecordKind.lend => (
        categoryName: kDebtLendCategoryName,
        type: 'expense',
      ),
      DebtRecordKind.borrow => (
        categoryName: kDebtBorrowedCategoryName,
        type: 'income',
      ),
      DebtRecordKind.repaidToMe => (
        categoryName: kDebtReturnedCategoryName,
        type: 'income',
      ),
      DebtRecordKind.repaidByMe => (
        categoryName: kDebtRepaidCategoryName,
        type: 'expense',
      ),
    };

/// Which way the money moves for a record — drives the amount colour and
/// the direction hint on the form.
DebtMoneyFlow debtMoneyFlow(DebtRecordKind kind) => switch (kind) {
  DebtRecordKind.lend || DebtRecordKind.repaidByMe => DebtMoneyFlow.moneyOut,
  DebtRecordKind.borrow || DebtRecordKind.repaidToMe => DebtMoneyFlow.moneyIn,
};

/// Picks the debt category a NEW entry records with. Null when the
/// category is missing (not seeded).
CategoryModel? debtCategoryFor({
  required DebtRecordKind kind,
  required List<CategoryModel> categories,
}) {
  final spec = debtRecordSpec(kind);
  return categories
      .where((c) => c.name == spec.categoryName && c.type == spec.type)
      .firstOrNull;
}

/// Sums debt-related transactions per person.
///
/// A transaction belongs to the ledger when its joined category name is
/// one of [kDebtLendCategoryName], [kDebtReturnedCategoryName],
/// [kDebtBorrowedCategoryName] or [kDebtRepaidCategoryName]. The person is
/// the transaction description (the note field) — empty descriptions fall
/// under [kUnknownDebtPerson].
///
/// Transactions are classified by CATEGORY, not by type, so a person who is
/// both lent to and borrowed from nets correctly: their lending and their
/// repayments are counted apart.
List<DebtEntry> computeDebts(List<TransactionModel> transactions) {
  final lentByPerson = <String, double>{};
  final borrowedByPerson = <String, double>{};
  final repaidToMeByPerson = <String, double>{};
  final repaidByMeByPerson = <String, double>{};
  final lastDateByPerson = <String, DateTime>{};
  final countByPerson = <String, int>{};

  for (final t in transactions) {
    final categoryName = t.category?.name;
    if (!isDebtCategoryName(categoryName)) continue;
    final person = debtPersonName(t.description);

    switch (categoryName) {
      case kDebtLendCategoryName:
        lentByPerson[person] = (lentByPerson[person] ?? 0) + t.amount;
      case kDebtBorrowedCategoryName:
        borrowedByPerson[person] = (borrowedByPerson[person] ?? 0) + t.amount;
      case kDebtReturnedCategoryName:
        repaidToMeByPerson[person] =
            (repaidToMeByPerson[person] ?? 0) + t.amount;
      case kDebtRepaidCategoryName:
        repaidByMeByPerson[person] =
            (repaidByMeByPerson[person] ?? 0) + t.amount;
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
    final lent = lentByPerson[person] ?? 0;
    final borrowed = borrowedByPerson[person] ?? 0;
    final repaidToMe = repaidToMeByPerson[person] ?? 0;
    final repaidByMe = repaidByMeByPerson[person] ?? 0;

    // What the person still owes me, minus what I still owe them.
    // Positive → they still owe me; negative → I still owe them.
    final net = (lent - repaidToMe) - (borrowed - repaidByMe);
    final lastDate = lastDateByPerson[person]!;
    if (net > 0) {
      entries.add(
        DebtEntry(
          person: person,
          kind: DebtKind.lend,
          amount: net,
          lent: lent,
          borrowed: borrowed,
          repaidToMe: repaidToMe,
          repaidByMe: repaidByMe,
          lastDate: lastDate,
          transactionCount: countByPerson[person]!,
          settled: false,
        ),
      );
    } else if (net < 0) {
      entries.add(
        DebtEntry(
          person: person,
          kind: DebtKind.borrow,
          amount: -net,
          lent: lent,
          borrowed: borrowed,
          repaidToMe: repaidToMe,
          repaidByMe: repaidByMe,
          lastDate: lastDate,
          transactionCount: countByPerson[person]!,
          settled: false,
        ),
      );
    } else {
      // Fully settled — surface the settling repayment's amount.
      final settlingAmount = repaidToMe > 0
          ? repaidToMe
          : (repaidByMe > 0 ? repaidByMe : (lent > 0 ? lent : borrowed));
      entries.add(
        DebtEntry(
          person: person,
          kind: null,
          amount: settlingAmount,
          lent: lent,
          borrowed: borrowed,
          repaidToMe: repaidToMe,
          repaidByMe: repaidByMe,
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
    final person = debtPersonName(t.description);
    (byPerson[person] ??= []).add(t);
  }
  return byPerson;
}

/// Picks the category a SETTLE action records with: settling a lending
/// debt creates a 'Được trả' income; settling a borrowing debt creates a
/// 'Trả nợ' expense. Null when the category is missing (not seeded).
CategoryModel? settlementCategoryFor({
  required DebtKind kind,
  required List<CategoryModel> categories,
}) {
  return debtCategoryFor(
    kind: kind == DebtKind.lend
        ? DebtRecordKind.repaidToMe
        : DebtRecordKind.repaidByMe,
    categories: categories,
  );
}

/// Picks the category a REPAYMENT records with — the same pairing as a
/// settlement: they paid me back ('Được trả' income) or I paid my debt
/// back ('Trả nợ' expense).
CategoryModel? repaymentCategoryFor({
  required DebtKind kind,
  required List<CategoryModel> categories,
}) {
  return settlementCategoryFor(kind: kind, categories: categories);
}

/// Picks the category a NEW debt entry records with: lending creates a
/// 'Cho mượn' expense; borrowing creates a 'Được mượn' income.
CategoryModel? debtCreationCategoryFor({
  required DebtKind kind,
  required List<CategoryModel> categories,
}) {
  return debtCategoryFor(
    kind: kind == DebtKind.lend ? DebtRecordKind.lend : DebtRecordKind.borrow,
    categories: categories,
  );
}

/// Creates the four debt-ledger categories for the signed-in user when
/// they don't exist yet (idempotent) and returns the current set.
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
        (kDebtRepaidCategoryName, 'expense', 'payments', '#8E24AA'),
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
