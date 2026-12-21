import 'package:flutter/foundation.dart';
import '../core/network/api_envelope.dart';
import '../models/order_models.dart';
import '../repositories/order_repository.dart';

class OrderController extends ChangeNotifier {
  final OrderRepository _orderRepository;
  final int pageSize;

  List<OrderSummary> _orders = const [];
  OrderStatus? _statusFilter;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasNext = false;
  int _nextPage = 0;
  int _totalElements = 0;
  String? _errorMessage;
  bool _hasLoaded = false;

  OrderDetail? _selectedOrder;
  bool _isLoadingDetail = false;
  bool _isCancelling = false;
  String? _detailError;
  String? _actionError;

  OrderController({
    required OrderRepository orderRepository,
    OrderStatus? initialStatusFilter,
    this.pageSize = 20,
  }) : _orderRepository = orderRepository,
       _statusFilter = initialStatusFilter;

  List<OrderSummary> get orders => _orders;
  OrderStatus? get statusFilter => _statusFilter;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasNext => _hasNext;
  int get nextPage => _nextPage;
  int get totalElements => _totalElements;
  String? get errorMessage => _errorMessage;
  bool get hasLoaded => _hasLoaded;

  OrderDetail? get selectedOrder => _selectedOrder;
  bool get isLoadingDetail => _isLoadingDetail;
  bool get isCancelling => _isCancelling;
  String? get detailError => _detailError;
  String? get actionError => _actionError;

  void seedSelectedOrder(OrderDetail detail) {
    _selectedOrder ??= detail;
  }

  Future<void> loadOrders({
    OrderStatus? status,
    bool clearStatusFilter = false,
  }) async {
    if (clearStatusFilter) {
      _statusFilter = null;
    } else if (status != null) {
      _statusFilter = status;
    }

    _isLoading = true;
    _errorMessage = null;
    _nextPage = 0;
    notifyListeners();

    try {
      final response = await _orderRepository.getOrders(
        status: _statusFilter,
        page: 0,
        size: pageSize,
      );
      _orders = List<OrderSummary>.from(response.payload);
      _hasNext = response.hasNext;
      _nextPage = 1;
      _totalElements = response.totalElements;
      _hasLoaded = true;
    } catch (e) {
      _errorMessage = _formatError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setStatusFilter(OrderStatus? status) async {
    _statusFilter = status;
    await loadOrders(clearStatusFilter: status == null, status: status);
  }

  Future<void> loadMore() async {
    if (!_hasNext || _isLoading || _isLoadingMore) return;
    _isLoadingMore = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _orderRepository.getOrders(
        status: _statusFilter,
        page: _nextPage,
        size: pageSize,
      );
      final existingIds = _orders.map((o) => o.orderId).toSet();
      final nextItems = response.payload
          .where((o) => !existingIds.contains(o.orderId))
          .toList();
      _orders = [..._orders, ...nextItems];
      _hasNext = response.hasNext;
      _nextPage += 1;
      _totalElements = response.totalElements;
    } catch (e) {
      _errorMessage = _formatError(e);
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<OrderDetail?> loadOrderDetail(String orderId) async {
    _isLoadingDetail = true;
    _detailError = null;
    notifyListeners();

    try {
      final detail = await _orderRepository.getOrderDetail(orderId);
      _selectedOrder = detail;
      _syncSummaryFromDetail(detail);
      return detail;
    } catch (e) {
      _detailError = _formatError(e);
      return null;
    } finally {
      _isLoadingDetail = false;
      notifyListeners();
    }
  }

  Future<OrderDetail?> cancelOrder(String orderId, {String? note}) async {
    if (_isCancelling) return null;
    _isCancelling = true;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await _orderRepository.cancelOrder(orderId, note: note);
      _selectedOrder = updated;
      _syncSummaryFromDetail(updated);
      return updated;
    } catch (e) {
      _actionError = _formatError(e);
      return null;
    } finally {
      _isCancelling = false;
      notifyListeners();
    }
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
