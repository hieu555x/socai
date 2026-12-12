import 'package:flutter/material.dart';

/// Model representing a transaction category from the database.
class CategoryModel {
  final String id;
  final String name;
  final String type; // 'income' or 'expense'
  final String icon; // Material icon name (e.g. 'restaurant')
  final String color; // Hex color string (e.g. '#F44336')
  final String? userId;

  const CategoryModel({
    required this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
    this.userId,
  });

  /// Creates a CategoryModel from a Supabase JSON row.
  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'] as String,
      name: json['name'] as String,
      type: json['type'] as String,
      icon: json['icon'] as String? ?? 'category',
      color: json['color'] as String? ?? '#2196F3',
      userId: json['user_id'] as String?,
    );
  }

  /// Returns the IconData for this category's icon name.
  IconData get iconData {
    // Map common icon names to IconData
    final iconMap = <String, IconData>{
      'restaurant': Icons.restaurant,
      'home': Icons.home,
      'directions_car': Icons.directions_car,
      'shopping_cart': Icons.shopping_cart,
      'movie': Icons.movie,
      'local_hospital': Icons.local_hospital,
      'school': Icons.school,
      'receipt': Icons.receipt,
      'more_horiz': Icons.more_horiz,
      'monetization_on': Icons.monetization_on,
      'card_giftcard': Icons.card_giftcard,
      'trending_up': Icons.trending_up,
      'business': Icons.business,
      'home_work': Icons.home_work,
      'add_circle': Icons.add_circle,
      'category': Icons.category,
      // Extra icon names (calls, handshake).
      'call_made': Icons.call_made,
      'call_received': Icons.call_received,
      'handshake': Icons.handshake,
    };
    return iconMap[icon] ?? Icons.category;
  }

  /// Parses the hex color string into a Color.
  Color get colorValue => Color(int.parse(color.replaceFirst('#', '0xFF')));

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'icon': icon,
      'color': color,
      'user_id': userId,
    };
  }
}
