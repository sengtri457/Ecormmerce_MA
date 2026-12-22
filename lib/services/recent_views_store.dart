import 'package:uuid/uuid.dart';

class RecentViewsStore {
  static const int maxEntries = 10;

  final Uuid _uuid;
  final List<int> _ids = [];
  String _sessionKey;

  RecentViewsStore({Uuid uuid = const Uuid()})
    : _uuid = uuid,
      _sessionKey = uuid.v4();

  List<int> get recentProductIds => List.unmodifiable(_ids);
  String get sessionKey => _sessionKey;

  void record(int productId) {
    if (productId <= 0) return;
    _ids.remove(productId);
    _ids.insert(0, productId);
    if (_ids.length > maxEntries) {
      _ids.removeRange(maxEntries, _ids.length);
    }
  }

  void clear({bool rotateSessionKey = true}) {
    _ids.clear();
    if (rotateSessionKey) {
      _sessionKey = _uuid.v4();
    }
  }
}
