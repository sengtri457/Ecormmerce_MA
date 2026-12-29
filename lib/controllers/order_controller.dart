import 'package:flutter/foundation.dart';
import '../core/network/api_envelope.dart';
import '../models/checkout_models.dart';
import '../models/order_models.dart';
import '../repositories/order_repository.dart';

class OrderController extends ChangeNotifier {
  final OrderRepository _orderRepository;
  final int pageSize;

  List<OrderSummary> _orders = const [];
  OrderFilter _filter;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasNext = false;
  int _nextPage = 0;
  String? _errorMessage;
  String? _loadMoreError;
  bool _hasLoaded = false;
  // Incremented on every list (re)load; stale responses are discarded so a
  // slow request for an old status tab cannot overwrite the current tab.
  int _listGeneration = 0;
  // Guards against a slow detail request for order A overwriting order B.
  String? _activeDetailOrderId;
  bool _isDisposed = false;

  OrderDetail? _selectedOrder;
  bool _isLoadingDetail = false;
  bool _isCancelling = false;
  bool _isSwitchingToCash = false;
  String? _detailError;
  String? _actionError;

  OrderController({
    required OrderRepository orderRepository,
    OrderFilter initialFilter = OrderFilter.all,
    this.pageSize = 20,
  }) : _orderRepository = orderRepository,
       _filter = initialFilter;

  List<OrderSummary> get orders => _orders;
  OrderFilter get filter => _filter;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasNext => _hasNext;
  int get nextPage => _nextPage;
  String? get errorMessage => _errorMessage;

  /// Why the next page did not load. Scrolling does not retry it.
  String? get loadMoreError => _loadMoreError;
  bool get hasLoaded => _hasLoaded;

  OrderDetail? get selectedOrder => _selectedOrder;
  bool get isLoadingDetail => _isLoadingDetail;
  bool get isCancelling => _isCancelling;
  bool get isSwitchingToCash => _isSwitchingToCash;
  String? get detailError => _detailError;
  String? get actionError => _actionError;

  void seedSelectedOrder(OrderDetail detail) {
    _selectedOrder ??= detail;
  }

  Future<void> loadOrders() async {
    final generation = ++_listGeneration;
    _isLoading = true;
    _isLoadingMore = false;
    _loadMoreError = null;
    _errorMessage = null;
    _nextPage = 0;
    _safeNotify();

    try {
      final result = await _fetchMatching(0, generation);
      if (result == null) return;
      _orders = result.orders;
      _hasNext = result.hasNext;
      _nextPage = result.nextPage;
      _hasLoaded = true;
    } catch (e) {
      if (_isDisposed || generation != _listGeneration) return;
      _errorMessage = _formatError(e);
    } finally {
      if (!_isDisposed && generation == _listGeneration) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<void> setFilter(OrderFilter filter) async {
    if (filter != _filter) {
      _filter = filter;
      // Orders of the previous filter must not show under the new one.
      _orders = const [];
      _hasNext = false;
    }
    await loadOrders();
  }

  /// Loads from [page] until a page has orders for the current filter.
  ///
  /// The backend filters by one status at most, so a filter that groups
  /// several is applied here to the unfiltered list. Returns null once a newer
  /// load has started.
  Future<({List<OrderSummary> orders, bool hasNext, int nextPage})?>
  _fetchMatching(int page, int generation) async {
    final statuses = _filter.statuses;
    while (true) {
      final response = await _orderRepository.getOrders(
        status: statuses.length == 1 ? statuses.first : null,
        page: page,
        size: pageSize,
      );
      if (_isDisposed || generation != _listGeneration) return null;
      page += 1;
      final matches = response.payload.where(_filter.matches).toList();
      if (matches.isNotEmpty || !response.hasNext) {
        return (orders: matches, hasNext: response.hasNext, nextPage: page);
      }
    }
  }

  Future<void> loadMore() async {
    if (!_hasNext || _isLoading || _isLoadingMore) return;
    final generation = _listGeneration;
    _isLoadingMore = true;
    _loadMoreError = null;
    _safeNotify();

    try {
      final result = await _fetchMatching(_nextPage, generation);
      if (result == null) return;
      final existingIds = _orders.map((o) => o.orderId).toSet();
      final nextItems = result.orders.where(
        (o) => !existingIds.contains(o.orderId),
      );
      _orders = [..._orders, ...nextItems];
      _hasNext = result.hasNext;
      _nextPage = result.nextPage;
    } catch (e) {
      if (_isDisposed || generation != _listGeneration) return;
      _loadMoreError = _formatError(e);
    } finally {
      if (!_isDisposed && generation == _listGeneration) {
        _isLoadingMore = false;
        _safeNotify();
      }
    }
  }

  Future<OrderDetail?> loadOrderDetail(String orderId) async {
    _activeDetailOrderId = orderId;
    _isLoadingDetail = true;
    _detailError = null;
    _safeNotify();

    try {
      final detail = await _orderRepository.getOrderDetail(orderId);
      if (_isDisposed || _activeDetailOrderId != orderId) return detail;
      _selectedOrder = detail;
      _syncSummaryFromDetail(detail);
      return detail;
    } catch (e) {
      if (_isDisposed || _activeDetailOrderId != orderId) return null;
      _detailError = _formatError(e);
      return null;
    } finally {
      if (!_isDisposed && _activeDetailOrderId == orderId) {
        _isLoadingDetail = false;
        _safeNotify();
      }
    }
  }

  Future<OrderDetail?> cancelOrder(String orderId, {String? note}) async {
    if (_isCancelling || _isSwitchingToCash || _isDisposed) return null;
    _isCancelling = true;
    _actionError = null;
    _safeNotify();

    try {
      final updated = await _orderRepository.cancelOrder(orderId, note: note);
      if (_isDisposed) return null;
      _selectedOrder = updated;
      _syncSummaryFromDetail(updated);
      return updated;
    } catch (e) {
      if (_isDisposed) return null;
      _actionError = _formatError(e);
      return null;
    } finally {
      if (!_isDisposed) {
        _isCancelling = false;
        _safeNotify();
      }
    }
  }

  Future<CheckoutOrder?> switchToCash(String orderId) async {
    if (_isSwitchingToCash || _isCancelling || _isDisposed) return null;
    _isSwitchingToCash = true;
    _actionError = null;
    _safeNotify();

    try {
      final updated = await _orderRepository.switchToCash(orderId);
      return _isDisposed ? null : updated;
    } catch (e) {
      _actionError = _formatError(e);
      return null;
    } finally {
      _isSwitchingToCash = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _syncSummaryFromDetail(OrderDetail detail) {
    final index = _orders.indexWhere((o) => o.orderId == detail.orderId);
    if (index == -1) return;
    final nextList = List<OrderSummary>.from(_orders);
    nextList[index] = nextList[index].copyWith(
      status: detail.status,
      estimatedShipDate: detail.hasVisibleEstimatedShipDate
          ? detail.estimatedShipDate
          : null,
      clearEstimatedShipDate: !detail.hasVisibleEstimatedShipDate,
      updatedAt: detail.updatedAt,
    );
    _orders = nextList;
  }

  String _formatError(Object error) {
    if (error is ApiException) return error.displayMessage;
    return error.toString();
  }
}
