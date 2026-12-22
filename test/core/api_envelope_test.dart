import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiEnvelope & ApiException', () {
    test('SuccessResponse parses statusCode, message, and typed payload', () {
      final res = SuccessResponse<int>.fromJson(
        {
          'statusCode': 201,
          'message': 'Created',
          'timestamp': '2026-12-18T00:00:00.000',
          'payload': 42,
        },
        (raw) => (raw as num).toInt(),
      );

      expect(res.statusCode, 201);
      expect(res.message, 'Created');
      expect(res.payload, 42);
      expect(res.timestamp, isNotNull);
    });

    test('PaginationResponse preserves 1-based page and hasNext', () {
      final page = PaginationResponse<String>.fromJson(
        {
          'statusCode': 200,
          'message': 'OK',
          'page': 1,
          'size': 20,
          'totalElements': 25,
          'totalPages': 2,
          'first': true,
          'last': false,
          'empty': false,
          'hasNext': true,
          'hasPrevious': false,
          'payload': ['a', 'b'],
        },
        (item) => item.toString(),
      );

      expect(page.page, 1);
      expect(page.size, 20);
      expect(page.totalElements, 25);
      expect(page.hasNext, isTrue);
      expect(page.hasPrevious, isFalse);
      expect(page.payload, ['a', 'b']);
    });

    test('ApiException parses ErrorResponse details and typed flags', () {
      final err = ApiException.fromJson({
        'statusCode': 400,
        'message': 'Request validation failed',
        'error': 'VALIDATION_ERROR',
        'details': {'phone': 'Phone cannot be empty'},
        'path': '/api/v1/address',
      });

      expect(err.statusCode, 400);
      expect(err.isValidationError, isTrue);
      expect(err.errorCode, 'VALIDATION_ERROR');
      expect(err.fieldErrors['phone'], 'Phone cannot be empty');
      expect(err.displayMessage, 'Phone cannot be empty');

      expect(
        const ApiException(
          statusCode: 429,
          errorCode: 'RATE_LIMIT_EXCEEDED',
          message: 'Wait',
        ).isRateLimited,
        isTrue,
      );
      expect(
        const ApiException(
          statusCode: 409,
          errorCode: 'CONFLICT',
          message: 'Conflict',
        ).isConflict,
        isTrue,
      );
    });

    test('displayMessage skips blank fieldErrors and falls back cleanly', () {
      const blankFieldErr = ApiException(
        statusCode: 400,
        errorCode: 'VALIDATION_ERROR',
        message: '  Invalid payload  ',
        fieldErrors: {'first': '   ', 'second': ''},
      );
      expect(blankFieldErr.displayMessage, 'Invalid payload');

      const mixedFieldErr = ApiException(
        statusCode: 400,
        errorCode: 'VALIDATION_ERROR',
        message: 'Fallback message',
        fieldErrors: {'first': '  ', 'second': '  Phone is required  '},
      );
      expect(mixedFieldErr.displayMessage, 'Phone is required');

      const emptyAll = ApiException(
        statusCode: 502,
        errorCode: 'BAD_GATEWAY',
        message: '   ',
      );
      expect(emptyAll.displayMessage, 'Request failed (502)');
    });
  });
}
