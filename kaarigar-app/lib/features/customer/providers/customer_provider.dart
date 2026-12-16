import 'package:flutter/foundation.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
import '../data/customer_repository.dart';
import '../models/public_worker_model.dart';

class CustomerProvider extends ChangeNotifier {
  CustomerProvider({required this._repository});

  final CustomerRepository _repository;

  List<PublicWorkerModel> _topVerifiedWorkers = const [];
  List<PublicWorkerModel> _workers = const [];
  WorkerFilters _filters = const WorkerFilters();
  AiDiagnosisModel? _activeDiagnosis;
  FairPriceEstimateModel? _activePriceEstimate;

  int _page = 1;
  int _total = 0;
  bool _hasMore = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasLoadedOnce = false;
  bool _isOffline = false;
  String? _error;

  List<PublicWorkerModel> get topVerifiedWorkers => _topVerifiedWorkers;
  List<PublicWorkerModel> get workers => _workers;
  WorkerFilters get filters => _filters;
  AiDiagnosisModel? get activeDiagnosis => _activeDiagnosis;
  FairPriceEstimateModel? get activePriceEstimate => _activePriceEstimate;
  int get total => _total;
  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasLoadedOnce => _hasLoadedOnce;
  bool get isOffline => _isOffline;
  String? get error => _error;

  Future<void> loadInitial({bool force = false}) async {
    if (_isLoading) return;
    if (_hasLoadedOnce && !force) return;

    _isLoading = true;
    _error = null;
    _isOffline = false;
    notifyListeners();

    try {
      final results = await Future.wait([
        _repository.fetchWorkers(
          filters: const WorkerFilters(verifiedOnly: true, sort: 'rating'),
          page: 1,
          limit: 6,
        ),
        _repository.fetchWorkers(filters: _filters, page: 1, limit: 10),
      ]);
      _topVerifiedWorkers = results[0].workers;
      _workers = results[1].workers;
      _page = results[1].page;
      _total = results[1].total;
      _hasMore = results[1].hasMore;
      _hasLoadedOnce = true;
    } on ApiException catch (e) {
      _error = e.message;
      _isOffline = e.isNetworkError;
    } catch (_) {
      _error = 'Unable to load workers. Please try again.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> applyFilters(WorkerFilters nextFilters) async {
    _filters = nextFilters;
    _page = 1;
    _isLoading = true;
    _error = null;
    _isOffline = false;
    notifyListeners();

    try {
      final result = await _repository.fetchWorkers(
        filters: _filters,
        page: 1,
        limit: 10,
      );
      _workers = result.workers;
      _page = result.page;
      _total = result.total;
      _hasMore = result.hasMore;
      _hasLoadedOnce = true;
    } on ApiException catch (e) {
      _error = e.message;
      _isOffline = e.isNetworkError;
    } catch (_) {
      _error = 'Unable to filter workers. Please try again.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> toggleCategory(ServiceCategory category) {
    final next = _filters.category == category
        ? _filters.copyWith(clearCategory: true)
        : _filters.copyWith(category: category);
    return applyFilters(next);
  }

  Future<void> updateSearchQuery(String query) {
    return applyFilters(_filters.copyWith(query: query));
  }

  Future<void> clearAllFilters() {
    return applyFilters(const WorkerFilters());
  }

  Future<void> loadMore() async {
    if (_isLoadingMore || _isLoading || !_hasMore) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchWorkers(
        filters: _filters,
        page: _page + 1,
        limit: 10,
      );
      _workers = [..._workers, ...result.workers];
      _page = result.page;
      _total = result.total;
      _hasMore = result.hasMore;
    } catch (_) {
      // Keep already-loaded workers intact on pagination hiccup.
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<WorkerDetailModel> fetchWorkerDetail(String workerId) {
    return _repository.fetchWorkerDetail(workerId, fromArea: _filters.area);
  }

  Future<String?> fetchWorkerReviewSummary(String workerId) {
    return _repository.fetchWorkerReviewSummary(workerId);
  }

  void setActiveDiagnosis(AiDiagnosisModel? diagnosis) {
    _activeDiagnosis = diagnosis;
    notifyListeners();
  }

  void clearActiveDiagnosis() {
    if (_activeDiagnosis == null && _activePriceEstimate == null) return;
    _activeDiagnosis = null;
    _activePriceEstimate = null;
    notifyListeners();
  }

  void setActivePriceEstimate(FairPriceEstimateModel? estimate) {
    _activePriceEstimate = estimate;
    notifyListeners();
  }

  void clearActivePriceEstimate() {
    if (_activePriceEstimate == null) return;
    _activePriceEstimate = null;
    notifyListeners();
  }

  void reset() {
    _topVerifiedWorkers = const [];
    _workers = const [];
    _filters = const WorkerFilters();
    _activeDiagnosis = null;
    _activePriceEstimate = null;
    _page = 1;
    _total = 0;
    _hasMore = false;
    _hasLoadedOnce = false;
    _error = null;
    _isOffline = false;
    notifyListeners();
  }
}
