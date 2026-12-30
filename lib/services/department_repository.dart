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
    DepartmentTabItem(id: 'home', name: 'Home'),
    DepartmentTabItem(id: 'women', name: 'Women'),
    DepartmentTabItem(id: 'men', name: 'Men'),
    DepartmentTabItem(id: 'kids', name: 'Kids'),
    DepartmentTabItem(id: 'accessory', name: 'Accessories'),
  ];

  final Map<String, DepartmentContent> _departmentsData = {
    'women': const DepartmentContent(
      departmentId: 'women',
      departmentName: 'Women',
      slides: [
        HeroBannerSlide(
          tag: 'Autumn / winter 2026',
          title: 'Women Runway Edit',
          subtitle: 'Double-faced virgin wool blazers & fluid pleated silk',
          image: 'assets/images/products/product1.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1490481651871-ab68de25d43d?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop the edit',
          category: 'Women Collection',
        ),
        HeroBannerSlide(
          tag: 'Leather & accessories',
          title: 'Atelier Épure',
          subtitle: 'Minimalist full-grain calfskin shoulder bags & totes',
          image: 'assets/images/products/image1.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1584917865442-de89df76afd3?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop bags',
          category: 'Women Bags',
        ),
      ],
      lookbook: LookbookConfig(
        tag: 'Women runway 2026',
        title: 'The Contemporary Feminine',
        image:
            'https://images.unsplash.com/photo-1509631179647-0177331693ae?w=1000&auto=format&fit=crop&q=80',
        categoryTitle: 'Women Runway Lookbook',
      ),
    ),
    'men': const DepartmentContent(
      departmentId: 'men',
      departmentName: 'Men',
      slides: [
        HeroBannerSlide(
          tag: 'Streetwear 2026',
          title: 'Heavyweight Box Cuts',
          subtitle: '280gsm graphic tees, raw selvedge denim & washed hoodies',
          image: 'assets/images/products/image1.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop tees',
          category: 'Men Streetwear',
        ),
        HeroBannerSlide(
          tag: 'Elevated suiting',
          title: 'Contemporary Men',
          subtitle: 'Relaxed unstructured blazers & wide straight trousers',
          image: 'assets/images/bannerMen.gif',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1507679799987-c73779587ccf?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop suiting',
          category: 'Men Tailoring',
        ),
      ],
      lookbook: LookbookConfig(
        tag: 'Streetwear runway 2026',
        title: 'The New Generation',
        image:
            'https://images.unsplash.com/photo-1507679799987-c73779587ccf?w=1000&auto=format&fit=crop&q=80',
        categoryTitle: 'Men Runway Lookbook',
      ),
    ),
    'kids': const DepartmentContent(
      departmentId: 'kids',
      departmentName: 'Kids',
      slides: [
        HeroBannerSlide(
          tag: 'Mini capsule',
          title: 'Organic Cotton Basics',
          subtitle: 'Ultra-soft fleece hoodies, boxy tees & comfortable sets',
          image:
              'https://images.unsplash.com/photo-1503919545889-aef636e10ad4?w=1000&auto=format&fit=crop&q=80',
          isAsset: false,
          fallback:
              'https://images.unsplash.com/photo-1503919545889-aef636e10ad4?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop kids',
          category: 'Kids Collection',
        ),
      ],
      lookbook: LookbookConfig(
        tag: 'Kids 2026',
        title: 'Playful & Timeless',
        image:
            'https://images.unsplash.com/photo-1519457431-44ccd64a579b?w=1000&auto=format&fit=crop&q=80',
        categoryTitle: 'Kids Lookbook',
      ),
    ),
    'home': const DepartmentContent(
      departmentId: 'home',
      departmentName: 'Home',
      slides: [
        HeroBannerSlide(
          tag: 'Autumn / winter 2026',
          title: 'Runway Capsule',
          subtitle: 'Double-faced virgin wool blazers & fluid pleated silk',
          image: 'assets/images/bannerMen.gif',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1507679799987-c73779587ccf?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop the edit',
          category: 'Featured Collection',
        ),
        HeroBannerSlide(
          tag: 'Leather',
          title: 'Timeless Objects',
          subtitle:
              'Full-grain calfskin shoulder bags, sculpted jewelry & eyewear',
          image: 'assets/images/products/image1.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1584917865442-de89df76afd3?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop accessories',
          category: 'Accessories Collection',
        ),
      ],
      lookbook: LookbookConfig(
        tag: 'ClothesDev 2026',
        title: 'Contemporary Minimalism',
        image:
            'https://images.unsplash.com/photo-1509631179647-0177331693ae?w=1000&auto=format&fit=crop&q=80',
        categoryTitle: 'Editorial Lookbook',
      ),
    ),
    'accessory': const DepartmentContent(
      departmentId: 'accessory',
      departmentName: 'Accessories',
      slides: [
        HeroBannerSlide(
          tag: 'Leather & accessories',
          title: 'Timeless Objects',
          subtitle:
              'Full-grain calfskin belts, sculpted jewelry & minimalist eyewear',
          image: 'assets/images/products/image3.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1592945403244-b3fbafd7f539?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop accessories',
          category: 'Accessories Collection',
        ),
      ],
      lookbook: LookbookConfig(
        tag: 'Accessories 2026',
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
