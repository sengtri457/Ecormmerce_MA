import 'category_item.dart';

class DepartmentTaxonomy {
  final String id;
  final String name;
  final String slug;
  final String? iconUrl;
  final int displayOrder;
  final List<CategoryItem> categories;

  const DepartmentTaxonomy({
    required this.id,
    required this.name,
    required this.slug,
    this.iconUrl,
    this.displayOrder = 0,
    required this.categories,
  });

  factory DepartmentTaxonomy.fromJson(Map<String, dynamic> json) {
    final deptId =
        json['department']?.toString() ?? json['id']?.toString() ?? '';
    final slug = json['slug'] as String? ?? deptId;
    final rawCats =
        (json['categories'] ?? json['subcategories']) as List? ?? const [];

    return DepartmentTaxonomy(
      id: deptId,
      name: json['name'] as String? ?? deptId.toUpperCase(),
      slug: slug,
      iconUrl: json['iconUrl'] as String?,
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      categories: rawCats
          .whereType<Map>()
          .map(
            (c) => CategoryItem.fromJson(
              Map<String, dynamic>.from(c),
              department: slug,
            ),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'slug': slug,
    if (iconUrl != null) 'iconUrl': iconUrl,
    'displayOrder': displayOrder,
    'categories': categories.map((c) => c.toJson()).toList(),
  };
}
