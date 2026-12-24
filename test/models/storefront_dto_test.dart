import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/models/department_taxonomy.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Storefront & Catalog DTOs', () {
    test('StoreBanner parses Jackson "active" and "isActive" keys', () {
      final fromJackson = StoreBanner.fromJson({
        'id': 'banner-1',
        'title': 'Winter Atelier',
        'subtitle': 'Limited Run',
        'imageUrl': 'https://cdn.example.com/banner.jpg',
        'displayOrder': 1,
        'active': true,
      });

      final inactive = StoreBanner.fromJson({
        'id': 'banner-2',
        'title': 'Archived',
        'imageUrl': 'https://cdn.example.com/old.jpg',
        'isActive': false,
      });

      expect(fromJackson.isActive, isTrue);
      expect(fromJackson.imageUrl, 'https://cdn.example.com/banner.jpg');
      expect(inactive.isActive, isFalse);
    });

    test('PublicStoreSettings parses shipping and refund policy fields', () {
      final settings = PublicStoreSettings.fromJson({
        'storeName': 'MA Atelier',
        'supportEmail': 'support@ma.com',
        'supportPhone': '+855 12 345 678',
        'currency': 'USD',
        'exchangeRateKhr': 4100.00,
        'standardShippingFee': 2.50,
        'freeShippingThreshold': 100.00,
        'estimatedShipBusinessDays': 2,
        'refundWindowDays': 7,
        'refundPolicySummary':
            'Orders are eligible for a refund request within 7 days of payment confirmation.',
      });

      expect(settings.standardShippingFee, 2.50);
      expect(settings.freeShippingThreshold, 100.00);
      expect(settings.estimatedShipBusinessDays, 2);
      expect(settings.refundWindowDays, 7);
      expect(settings.refundPolicySummary, contains('7 days'));
    });

    test('Product.fromApiJson maps basePrice, sorted images, and SKU variants', () {
      final product = Product.fromApiJson({
        'id': 101,
        'uuidId': 'f47ac10b-58cc-4372-a567-0e02b2c3d479',
        'title': 'Atelier Cashmere Overcoat',
        'brand': 'MA Atelier',
        'basePrice': 296.00,
        'originalPrice': 370.00,
        'discountPercent': 20,
        'rating': 4.9,
        'reviewCount': 18,
        'isNew': true,
        'isFeatured': true,
        'images': [
          {'id': 'img-2', 'imageUrl': 'https://cdn/2.jpg', 'displayOrder': 2},
          {'id': 'img-1', 'imageUrl': 'https://cdn/1.jpg', 'displayOrder': 1},
        ],
        'variants': [
          {
            'id': 'var-s-blk',
            'sku': 'COAT-BLK-S',
            'colorName': 'Black',
            'colorHex': '#000000',
            'size': 'S',
            'stockQuantity': 0,
            'priceOverride': null,
          },
          {
            'id': 'var-m-blk',
            'sku': 'COAT-BLK-M',
            'colorName': 'Black',
            'colorHex': '#000000',
            'size': 'M',
            'stockQuantity': 5,
            'priceOverride': 310.00,
          },
        ],
        'subcategory': {
          'id': 'sub-1',
          'slug': 'coats',
          'name': 'Coats',
          'iconUrl': null,
        },
      });

      expect(product.id, 101);
      expect(product.price, 296.00);
      expect(product.images, ['https://cdn/1.jpg', 'https://cdn/2.jpg']);
      expect(product.sizes, ['S', 'M']);
      expect(product.colors.first.name, 'Black');
      expect(product.subcategory, 'coats');

      final mVariant = product.findVariant(colorName: 'Black', size: 'M');
      expect(mVariant?.id, 'var-m-blk');
      expect(mVariant?.inStock, isTrue);
      expect(product.effectivePriceFor(mVariant), 310.00);
    });

    test('Product variants match exactly and default to one in stock', () {
      Product build(List<(String, String, int)> variants) => Product.fromApiJson({
        'id': 1,
        'variants': [
          for (final (color, size, stock) in variants)
            {'colorName': color, 'size': size, 'stockQuantity': stock},
        ],
      });
      final product = build([
        ('Black', 'S', 0),
        ('Black', 'M', 5),
        ('Ivory', 'L', 4),
      ]);

      expect(product.findVariant(colorName: 'Ivory', size: 'M'), isNull);
      expect(
        product.findVariant(colorName: 'ivory', size: 'l')!.colorName,
        'Ivory',
      );
      expect(product.firstAvailableVariant!.size, 'M');
      expect(
        build([('Black', 'S', 0), ('Black', 'M', 0)]).firstAvailableVariant!.size,
        'S',
      );
      expect(build([]).firstAvailableVariant, isNull);
    });

    test('DepartmentTaxonomy and CategoryItem parse UUID backend responses', () {
      final dept = DepartmentTaxonomy.fromJson({
        'id': 'dept-acc-uuid',
        'slug': 'accessories',
        'name': 'Accessories',
        'displayOrder': 4,
      });
      final category = CategoryItem.fromJson({
        'id': 'cat-1',
        'slug': 'bags-leather',
        'name': 'Bags & Leather',
        'imageUrl': 'https://cdn/cat.jpg',
        'iconUrl': 'https://cdn/cat-icon.png',
        'displayOrder': 1,
        'subcategories': [
          {'id': 'sub-1', 'slug': 'small-leather', 'name': 'Small Leather'},
        ],
      }, department: dept.slug);

      expect(dept.id, 'dept-acc-uuid');
      expect(dept.slug, 'accessories');
      expect(category.imageUrl, 'https://cdn/cat.jpg');
      expect(category.icon, 'https://cdn/cat-icon.png');
      expect(category.subcategories.single.name, 'Small Leather');
    });
  });
}
