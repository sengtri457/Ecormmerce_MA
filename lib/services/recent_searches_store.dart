/// The shopper's latest searches, kept until the app closes or they sign out.
class RecentSearchesStore {
  static const int maxEntries = 8;

  final List<String> _items = [];

  /// Newest first.
  List<String> get items => List.unmodifiable(_items);

  void record(String query) {
    final term = query.trim();
    if (term.isEmpty) return;
    remove(term);
    _items.insert(0, term);
    if (_items.length > maxEntries) _items.removeLast();
  }

  void remove(String query) {
    final term = query.trim().toLowerCase();
    _items.removeWhere((item) => item.toLowerCase() == term);
  }

  void clear() => _items.clear();
}
