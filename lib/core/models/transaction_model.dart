import 'package:json_annotation/json_annotation.dart';

import 'category_model.dart';

part 'transaction_model.g.dart';

@JsonSerializable()
class TransactionModel {
  final String? id;
  @JsonKey(name: 'user_id')
  final String userId;
  final double amount;
  final String type; // 'income' or 'expense'
  @JsonKey(name: 'category_id')
  final String? categoryId;
  final String? description;
  @JsonKey(name: 'transaction_date')
  final DateTime transactionDate;
  @JsonKey(name: 'receipt_image_url')
  final String? receiptImageUrl;
  @JsonKey(name: 'created_at')
  final DateTime createdAt;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  /// Joined category row from the `*, category:categories(*)` select.
  /// Null when built without the join (writes, widget tests).
  /// Not part of generated (de)serialization.
  final CategoryModel? category;

  TransactionModel({
    this.id,
    required this.userId,
    required this.amount,
    required this.type,
    this.categoryId,
    this.description,
    required this.transactionDate,
    this.receiptImageUrl,
    required this.createdAt,
    required this.updatedAt,
    this.category,
  });

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    final t = _$TransactionModelFromJson(json);
    final cat = json['category'];
    return TransactionModel(
      id: t.id,
      userId: t.userId,
      amount: t.amount,
      type: t.type,
      categoryId: t.categoryId,
      description: t.description,
      transactionDate: t.transactionDate,
      receiptImageUrl: t.receiptImageUrl,
      createdAt: t.createdAt,
      updatedAt: t.updatedAt,
      category: _parseCategory(cat),
    );
  }

  static CategoryModel? _parseCategory(dynamic cat) {
    if (cat is! Map<String, dynamic>) return null;
    try {
      return CategoryModel.fromJson(cat);
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => _$TransactionModelToJson(this);
}

extension TransactionMonthFilter on List<TransactionModel> {
  /// Returns transactions whose [TransactionModel.transactionDate] falls in
  /// the given calendar month.
  List<TransactionModel> inMonth(DateTime month) {
    return where(
      (t) =>
          t.transactionDate.year == month.year &&
          t.transactionDate.month == month.month,
    ).toList();
  }
}
