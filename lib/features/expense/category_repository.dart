import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../main.dart';

class Category {
  const Category({required this.id, required this.name, this.color});

  final String id;
  final String name;

  /// `#RRGGBB`, as stored in the database; see `colorFromHex`.
  final String? color;
}

class CategoryRepository {
  Future<List<Category>> list(String familyId) async {
    final rows = await supabase
        .from('categories')
        .select('id, name, color')
        .eq('family_id', familyId)
        .order('name');
    return rows
        .map(
          (r) => Category(
            id: r['id'] as String,
            name: r['name'] as String,
            color: r['color'] as String?,
          ),
        )
        .toList();
  }
}

final categoriesProvider = FutureProvider.family<List<Category>, String>(
  (ref, familyId) => CategoryRepository().list(familyId),
);
