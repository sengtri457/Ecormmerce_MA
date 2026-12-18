import 'package:uuid/uuid.dart';

class IdempotencyKeyGenerator {
  static const Uuid _uuid = Uuid();

  const IdempotencyKeyGenerator();

  String nextKey() => _uuid.v4();
}
