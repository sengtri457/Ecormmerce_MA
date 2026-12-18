class PromotionValidation {
  final String? promotionId;
  final String code;
  final bool valid;
  final String? discountType;
  final double discountValue;
  final double evaluatedSubtotal;
  final double discountAmount;
  final String message;

  const PromotionValidation({
    this.promotionId,
    required this.code,
    required this.valid,
    this.discountType,
    this.discountValue = 0.0,
    this.evaluatedSubtotal = 0.0,
    this.discountAmount = 0.0,
    this.message = '',
  });

  factory PromotionValidation.fromJson(Map<String, dynamic> json) {
    return PromotionValidation(
      promotionId: json['promotionId']?.toString(),
      code: json['code'] as String? ?? '',
      valid: json['valid'] as bool? ?? false,
      discountType: json['discountType']?.toString(),
      discountValue: (json['discountValue'] as num?)?.toDouble() ?? 0.0,
      evaluatedSubtotal:
          (json['evaluatedSubtotal'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0.0,
      message: json['message'] as String? ?? '',
    );
  }
}
