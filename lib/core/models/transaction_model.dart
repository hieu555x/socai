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

  /// Free-form note. Lives in the existing `notes` column; the debt edit
  /// dialog is currently the only screen that reads/writes it.
  final String? notes;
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
  /// Read-only: it is a join alias, not a table column, so it must never
  /// be serialized into insert/update payloads (PostgREST rejects unknown
  /// columns with PGRST204).
  @JsonKey(includeToJson: false)
  final CategoryModel? category;

  TransactionModel({
    this.id,
    required this.userId,
    required this.amount,
    required this.type,
    this.categoryId,
    this.description,
    this.notes,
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
      notes: t.notes,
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
