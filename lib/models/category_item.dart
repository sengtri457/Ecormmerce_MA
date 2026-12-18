import 'subcategory.dart';
export 'subcategory.dart';

class CategoryItem {
  final String id;
  final String department;
  final String name;
  final String slug;
  final String icon;
  final String image;
  final int displayOrder;
  final int itemCount;
  final List<Subcategory> subcategories;

  const CategoryItem({
    required this.id,
    this.department = 'women',
    required this.name,
    this.slug = '',
    this.icon = '',
    this.image = '',
    this.displayOrder = 0,
    this.itemCount = 0,
    required this.subcategories,
  });

  String get title => name.toUpperCase();

  String get imageUrl => image;

  List<String> get subcategoryNames =>
      subcategories.map((s) => s.name).toList();

  factory CategoryItem.fromJson(
    Map<String, dynamic> json, {
    String department = 'women',
  }) {
    final rawSub = json['subcategories'] as List? ?? const [];

    return CategoryItem(
      id: json['id']?.toString() ?? '',
      department: json['department'] as String? ?? department,
      name: json['name'] as String? ?? json['title'] as String? ?? '',
      slug: json['slug'] as String? ?? json['id']?.toString() ?? '',
      icon: (json['icon'] ?? json['iconUrl']) as String? ?? '',
      image: (json['image'] ?? json['imageUrl']) as String? ?? '',
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      itemCount: ((json['itemCount'] ?? json['count']) as num?)?.toInt() ?? 0,
      subcategories: rawSub
          .whereType<Map>()
          .map((s) => Subcategory.fromJson(Map<String, dynamic>.from(s)))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'department': department,
    'name': name,
    'slug': slug,
    'icon': icon,
    'image': image,
    'displayOrder': displayOrder,
    'itemCount': itemCount,
    'subcategories': subcategories.map((s) => s.toJson()).toList(),
  };
}
