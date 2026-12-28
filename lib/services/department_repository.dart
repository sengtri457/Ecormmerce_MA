import '../models/department_content.dart';
import '../models/department_tab_item.dart';

export '../models/department_tab_item.dart';

/// Repository that manages curated department data, hero slides and lookbooks.
class DepartmentRepository {
  static final DepartmentRepository _instance =
      DepartmentRepository._internal();
  factory DepartmentRepository() => _instance;
  DepartmentRepository._internal();

  static const List<DepartmentTabItem> departments = [
    DepartmentTabItem(id: 'home', name: 'HOME'),
    DepartmentTabItem(id: 'women', name: 'WOMEN'),
    DepartmentTabItem(id: 'men', name: 'MEN'),
    DepartmentTabItem(id: 'kids', name: 'KIDS'),
    DepartmentTabItem(id: 'accessory', name: 'ACCESSORY'),
  ];

  final Map<String, DepartmentContent> _departmentsData = {
    'women': const DepartmentContent(
      departmentId: 'women',
      departmentName: 'WOMEN',
      slides: [
        HeroBannerSlide(
          tag: 'AUTUMN / WINTER 2026',
          title: 'Women Runway Edit',
          subtitle: 'Double-faced virgin wool blazers & fluid pleated silk',
          image: 'assets/images/products/product1.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1490481651871-ab68de25d43d?w=1000&auto=format&fit=crop&q=80',
          cta: 'EXPLORE EDIT',
          category: 'Women Collection',
        ),
        HeroBannerSlide(
          tag: 'LEATHER & ACCESSORIES',
          title: 'Atelier Épure',
          subtitle: 'Minimalist full-grain calfskin shoulder bags & totes',
          image: 'assets/images/products/image1.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1584917865442-de89df76afd3?w=1000&auto=format&fit=crop&q=80',
          cta: 'DISCOVER BAGS',
          category: 'Women Bags',
        ),
      ],
      lookbook: LookbookConfig(
        tag: 'WOMEN RUNWAY 2026',
        title: 'The Contemporary Feminine',
        image:
            'https://images.unsplash.com/photo-1509631179647-0177331693ae?w=1000&auto=format&fit=crop&q=80',
        categoryTitle: 'Women Runway Lookbook',
      ),
    ),
    'men': const DepartmentContent(
      departmentId: 'men',
      departmentName: 'MEN',
      slides: [
        HeroBannerSlide(
          tag: 'STREETWEAR 2026',
          title: 'Heavyweight Box Cuts',
          subtitle: '280gsm graphic tees, raw selvedge denim & washed hoodies',
          image: 'assets/images/products/image1.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?w=1000&auto=format&fit=crop&q=80',
          cta: 'SHOP TEES',
          category: 'Men Streetwear',
        ),
        HeroBannerSlide(
          tag: 'ELEVATED SUITING',
          title: 'Contemporary Men',
          subtitle: 'Relaxed unstructured blazers & wide straight trousers',
          image: 'assets/images/bannerMen.gif',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1507679799987-c73779587ccf?w=1000&auto=format&fit=crop&q=80',
          cta: 'DISCOVER SUITING',
          category: 'Men Tailoring',
        ),
      ],
      lookbook: LookbookConfig(
        tag: 'STREETWEAR RUNWAY 2026',
        title: 'The New Generation',
        image:
            'https://images.unsplash.com/photo-1507679799987-c73779587ccf?w=1000&auto=format&fit=crop&q=80',
        categoryTitle: 'Men Runway Lookbook',
      ),
    ),
    'kids': const DepartmentContent(
      departmentId: 'kids',
      departmentName: 'KIDS',
      slides: [
        HeroBannerSlide(
          tag: 'MA MINI CAPSULE',
          title: 'Organic Cotton Basics',
          subtitle: 'Ultra-soft fleece hoodies, boxy tees & comfortable sets',
          image:
              'https://images.unsplash.com/photo-1503919545889-aef636e10ad4?w=1000&auto=format&fit=crop&q=80',
          isAsset: false,
          fallback:
              'https://images.unsplash.com/photo-1503919545889-aef636e10ad4?w=1000&auto=format&fit=crop&q=80',
          cta: 'EXPLORE KIDS',
          category: 'Kids Collection',
        ),
      ],
      lookbook: LookbookConfig(
        tag: 'KIDS ARCHIVE 2026',
        title: 'Playful & Timeless',
        image:
            'https://images.unsplash.com/photo-1519457431-44ccd64a579b?w=1000&auto=format&fit=crop&q=80',
        categoryTitle: 'Kids Lookbook',
      ),
    ),
    'home': const DepartmentContent(
      departmentId: 'home',
      departmentName: 'HOME',
      slides: [
        HeroBannerSlide(
          tag: 'AUTUMN / WINTER 2026',
          title: 'Runway Capsule',
          subtitle: 'Double-faced virgin wool blazers & fluid pleated silk',
          image: 'assets/images/bannerMen.gif',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1507679799987-c73779587ccf?w=1000&auto=format&fit=crop&q=80',
          cta: 'EXPLORE EDIT',
          category: 'Featured Collection',
        ),
        HeroBannerSlide(
          tag: 'ATELIER LEATHER',
          title: 'Timeless Objects',
          subtitle:
              'Full-grain calfskin shoulder bags, sculpted jewelry & eyewear',
          image: 'assets/images/products/image1.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1584917865442-de89df76afd3?w=1000&auto=format&fit=crop&q=80',
          cta: 'DISCOVER ACCESSORIES',
          category: 'Accessories Collection',
        ),
      ],
      lookbook: LookbookConfig(
        tag: 'MA ATELIER 2026',
        title: 'Contemporary Minimalism',
        image:
            'https://images.unsplash.com/photo-1509631179647-0177331693ae?w=1000&auto=format&fit=crop&q=80',
        categoryTitle: 'Editorial Lookbook',
      ),
    ),
    'accessory': const DepartmentContent(
      departmentId: 'accessory',
      departmentName: 'ACCESSORY',
      slides: [
        HeroBannerSlide(
          tag: 'LEATHER & ACCESSORIES',
          title: 'Timeless Objects',
          subtitle:
              'Full-grain calfskin belts, sculpted jewelry & minimalist eyewear',
          image: 'assets/images/products/image3.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1592945403244-b3fbafd7f539?w=1000&auto=format&fit=crop&q=80',
          cta: 'DISCOVER ACCESSORIES',
          category: 'Accessories Collection',
        ),
      ],
      lookbook: LookbookConfig(
        tag: 'ACCESSOIRES ARCHIVE 2026',
        title: 'Sculptural Refinement',
        image:
            'https://images.unsplash.com/photo-1509631179647-0177331693ae?w=1000&auto=format&fit=crop&q=80',
        categoryTitle: 'Accessories Lookbook',
      ),
    ),
  };

  /// Returns the content configuration for the given department ID.
  DepartmentContent getContent(String departmentId) {
    final id = departmentId.toLowerCase();
    if (id == 'beauty' || id == 'accessories') {
      return _departmentsData['accessory']!;
    }
    return _departmentsData[id] ??
        _departmentsData['home'] ??
        _departmentsData['women']!;
  }
}
