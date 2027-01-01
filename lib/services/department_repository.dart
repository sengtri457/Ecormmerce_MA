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
          title: 'Women runway edit',
          subtitle: 'Double-faced virgin wool blazers & fluid pleated silk',
          image: 'assets/images/BannerWomen.jpg',
          isAsset: true,
          fallback: 'assets/images/category/banner1.jpg',
          cta: 'Shop the edit',
          category: 'Women collection',
        ),
        HeroBannerSlide(
          title: 'Atelier Épure',
          subtitle: 'Minimalist full-grain calfskin shoulder bags & totes',
          image: 'assets/images/category/banner1.jpg',
          isAsset: true,
          fallback: 'assets/images/BannerWomen.jpg',
          cta: 'Shop bags',
          category: 'Women bags',
        ),
      ],
      lookbook: LookbookConfig(
        title: 'The contemporary feminine',
        image: 'assets/images/BannerWomen.jpg',
        categoryTitle: 'Women runway lookbook',
      ),
    ),
    'men': const DepartmentContent(
      departmentId: 'men',
      departmentName: 'Men',
      slides: [
        HeroBannerSlide(
          title: 'Heavyweight box cuts',
          subtitle: '280gsm graphic tees, raw selvedge denim & washed hoodies',
          image: 'assets/images/category/banner2.jpg',
          isAsset: true,
          fallback: 'assets/images/category/banner2.jpg',
          cta: 'Shop tees',
          category: 'Men streetwear',
        ),
        HeroBannerSlide(
          title: 'Contemporary men',
          subtitle: 'Relaxed unstructured blazers & wide straight trousers',
          image: 'assets/images/bannerMen.gif',
          isAsset: true,
          fallback: 'assets/images/bannerMen.gif',
          cta: 'Shop suiting',
          category: 'Men tailoring',
        ),
      ],
      lookbook: LookbookConfig(
        title: 'The new generation',
        image:
            'https://images.unsplash.com/photo-1507679799987-c73779587ccf?w=1000&auto=format&fit=crop&q=80',
        categoryTitle: 'Men runway lookbook',
      ),
    ),
    'kids': const DepartmentContent(
      departmentId: 'kids',
      departmentName: 'Kids',
      slides: [
        HeroBannerSlide(
          title: 'Organic cotton basics',
          subtitle: 'Ultra-soft fleece hoodies, boxy tees & comfortable sets',
          image: 'assets/images/kidsbanner.jpg',
          isAsset: false,
          fallback:
              'https://images.unsplash.com/photo-1503919545889-aef636e10ad4?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop kids',
          category: 'Kids collection',
        ),
      ],
      lookbook: LookbookConfig(
        title: 'Playful & timeless',
        image: 'assets/images/kidsbanner.jpg',
        categoryTitle: 'Kids lookbook',
      ),
    ),
    'home': const DepartmentContent(
      departmentId: 'home',
      departmentName: 'Home',
      slides: [
        HeroBannerSlide(
          title: 'Runway capsule',
          subtitle: 'Double-faced virgin wool blazers & fluid pleated silk',
          image: 'assets/images/bannerMen.gif',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1507679799987-c73779587ccf?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop the edit',
          category: 'Featured collection',
        ),
        HeroBannerSlide(
          title: 'Timeless objects',
          subtitle:
              'Full-grain calfskin shoulder bags, sculpted jewelry & eyewear',
          image: 'assets/images/products/image1.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1584917865442-de89df76afd3?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop accessories',
          category: 'Accessories collection',
        ),
      ],
      lookbook: LookbookConfig(
        title: 'Contemporary minimalism',
        image:
            'https://images.unsplash.com/photo-1509631179647-0177331693ae?w=1000&auto=format&fit=crop&q=80',
        categoryTitle: 'Editorial lookbook',
      ),
    ),
    'accessory': const DepartmentContent(
      departmentId: 'accessory',
      departmentName: 'Accessories',
      slides: [
        HeroBannerSlide(
          title: 'Timeless objects',
          subtitle:
              'Full-grain calfskin belts, sculpted jewelry & minimalist eyewear',
          image: 'assets/images/products/image3.jpg',
          isAsset: true,
          fallback:
              'https://images.unsplash.com/photo-1592945403244-b3fbafd7f539?w=1000&auto=format&fit=crop&q=80',
          cta: 'Shop accessories',
          category: 'Accessories collection',
        ),
      ],
      lookbook: LookbookConfig(
        title: 'Sculptural refinement',
        image:
            'https://static.nike.com/a/images/t_web_pw_592_v2/f_auto/u_9ddf04c7-2a9a-4d76-add1-d15af8f0263d,c_scale,fl_relative,w_1.0,h_1.0,fl_layer_apply/09811e1f-886f-49ea-be25-13cad4923e2a/NK+HERITAGE+CROSSBODY+2.0.png',
        categoryTitle: 'Accessories lookbook',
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
