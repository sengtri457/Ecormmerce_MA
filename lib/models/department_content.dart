class HeroBannerSlide {
  final String tag;
  final String title;
  final String subtitle;
  final String image;
  final bool isAsset;
  final String fallback;

  /// Empty when the slide leads nowhere.
  final String cta;
  final String category;

  /// Department the slide opens; null keeps the current one.
  final String? departmentSlug;

  const HeroBannerSlide({
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.image,
    required this.isAsset,
    required this.fallback,
    required this.cta,
    required this.category,
    this.departmentSlug,
  });
}

/// Lookbook banner configuration.
class LookbookConfig {
  final String tag;
  final String title;
  final String image;
  final String categoryTitle;

  const LookbookConfig({
    required this.tag,
    required this.title,
    required this.image,
    required this.categoryTitle,
  });
}

class DepartmentContent {
  final String departmentId;
  final String departmentName;
  final List<HeroBannerSlide> slides;
  final LookbookConfig lookbook;

  const DepartmentContent({
    required this.departmentId,
    required this.departmentName,
    required this.slides,
    required this.lookbook,
  });
}
