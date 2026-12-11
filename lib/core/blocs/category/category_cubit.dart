import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/category_model.dart';

/// States for [CategoryCubit].
abstract class CategoryState extends Equatable {
  const CategoryState();

  @override
  List<Object?> get props => [];
}

class CategoryInitial extends CategoryState {
  const CategoryInitial();
}

class CategoryLoading extends CategoryState {
  const CategoryLoading();
}

class CategoryLoaded extends CategoryState {
  final List<CategoryModel> categories;

  /// The transaction type these categories belong to ('income'/'expense').
  final String type;

  const CategoryLoaded({required this.categories, required this.type});

  @override
  List<Object?> get props => [categories, type];
}

class CategoryFailure extends CategoryState {
  final String error;

  const CategoryFailure({required this.error});

  @override
  List<Object?> get props => [error];
}

/// Loads default categories for a given transaction type.
///
/// Deliberately separate from [TransactionBloc]: category lookups must
/// never clobber the transaction list state shared across screens
/// (this clobbering is what blanked the dashboard and the transaction
/// list when returning from the detail screen).
class CategoryCubit extends Cubit<CategoryState> {
  CategoryCubit() : super(const CategoryInitial());

  SupabaseClient get _supabase => Supabase.instance.client;

  String? _loadedType;

  /// Loads default categories plus the signed-in user's own categories
  /// for [type]. No-op when that type is already loaded, so screens can
  /// call it freely whenever the type changes.
  Future<void> loadByType(String type) async {
    if (_loadedType == type) return;
    _loadedType = type;
    emit(const CategoryLoading());
    try {
      final userId = _supabase.auth.currentUser?.id;
      var query = _supabase.from('categories').select().eq('type', type);
      query = userId == null
          ? query.eq('is_default', true)
          : query.or('is_default.eq.true,user_id.eq.$userId');
      final response = await query;
      final categories = (response as List)
          .map((json) => CategoryModel.fromJson(json as Map<String, dynamic>))
          .toList();
      emit(CategoryLoaded(categories: categories, type: type));
    } catch (error) {
      // Allow a retry on the next loadByType call.
      _loadedType = null;
      emit(CategoryFailure(error: error.toString()));
    }
  }
}
