import 'package:flutter/foundation.dart';
import '../../../core/network/api_exception.dart';
import '../../feedback/models/review_analysis_model.dart';
import '../data/admin_repository.dart';
import '../models/admin_console_models.dart';
import '../models/admin_stats_model.dart';
import '../models/admin_verification_model.dart';

class AdminProvider extends ChangeNotifier {
  AdminProvider({required this._repository});

  final AdminRepository _repository;

  AdminStatsModel? _stats;
  AdminOverviewModel? _overview;
  AdminTrustSummary? _trust;
  AdminReviewInsightsModel? _reviewInsights;
  List<AdminVerificationItem> _verifications = const [];
  List<AdminWorkerRow> _workers = const [];
  List<AdminBookingRow> _bookings = const [];
  Map<String, int> _bookingCounts = const {};
  List<AdminFlagItem> _flags = const [];
  String _selectedFilter = 'pending'; // pending | approved | rejected | all
  String _workerTab = 'all';
  String _flagFilter = 'open';
  String _insightsCategory = 'all';

  bool _isLoadingDashboard = false;
  bool _isLoadingVerifications = false;
  bool _isLoadingWorkers = false;
  bool _isLoadingBookings = false;
  bool _isLoadingFlags = false;
  bool _isLoadingReviewInsights = false;
  bool _isReviewing = false;
  bool _isForbidden = false;
  bool _isOffline = false;
  bool _isReviewInsightsOffline = false;
  String? _dashboardError;
  String? _verificationsError;
  String? _reviewInsightsError;
  String? _actionError;

  AdminStatsModel? get stats => _stats;
  AdminOverviewModel? get overview => _overview;
  AdminTrustSummary? get trust => _trust;
  AdminReviewInsightsModel? get reviewInsights => _reviewInsights;
  List<AdminVerificationItem> get verifications => _verifications;
  List<AdminWorkerRow> get workers => _workers;
  List<AdminBookingRow> get bookings => _bookings;
  Map<String, int> get bookingCounts => _bookingCounts;
  List<AdminFlagItem> get flags => _flags;
  String get selectedFilter => _selectedFilter;
  String get workerTab => _workerTab;
  String get flagFilter => _flagFilter;
  String get insightsCategory => _insightsCategory;

  bool get isLoadingDashboard => _isLoadingDashboard;
  bool get isLoadingVerifications => _isLoadingVerifications;
  bool get isLoadingWorkers => _isLoadingWorkers;
  bool get isLoadingBookings => _isLoadingBookings;
  bool get isLoadingFlags => _isLoadingFlags;
  bool get isLoadingReviewInsights => _isLoadingReviewInsights;
  bool get isReviewing => _isReviewing;
  bool get isForbidden => _isForbidden;
  bool get isOffline => _isOffline;
  bool get isReviewInsightsOffline => _isReviewInsightsOffline;
  String? get dashboardError => _dashboardError;
  String? get verificationsError => _verificationsError;
  String? get reviewInsightsError => _reviewInsightsError;
  String? get actionError => _actionError;

  String resolveDocumentUrl(String relativePath) =>
      _repository.resolveDocumentUrl(relativePath);

  AdminVerificationItem? findVerificationById(String id) {
    for (final item in _verifications) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<void> loadDashboard({bool force = false}) async {
    if (_isLoadingDashboard) return;
    if (_stats != null && !force) return;

    _isLoadingDashboard = true;
    _dashboardError = null;
    _isForbidden = false;
    _isOffline = false;
    notifyListeners();

    try {
      _stats = await _repository.fetchStats();
      _overview = await _repository.fetchOverview();
    } on ApiException catch (e) {
      _isForbidden = e.isForbidden;
      _isOffline = e.isNetworkError;
      _dashboardError = e.isForbidden
          ? 'Access denied. Admin privileges are required to view this dashboard.'
          : e.message;
    } catch (_) {
      _dashboardError = 'Unable to load dashboard stats. Please try again.';
    } finally {
      _isLoadingDashboard = false;
      notifyListeners();
    }
  }

  Future<void> loadVerifications({String? status}) async {
    if (status != null) {
      _selectedFilter = status;
    }

    _isLoadingVerifications = true;
    _verificationsError = null;
    _isForbidden = false;
    _isOffline = false;
    notifyListeners();

    try {
      _verifications = await _repository.fetchVerifications(
        status: _selectedFilter,
      );
    } on ApiException catch (e) {
      _isForbidden = e.isForbidden;
      _isOffline = e.isNetworkError;
      _verificationsError = e.isForbidden
          ? 'Access denied. Only administrators can manage worker verifications.'
          : e.message;
    } catch (_) {
      _verificationsError =
          'Unable to load verification requests. Please try again.';
    } finally {
      _isLoadingVerifications = false;
      notifyListeners();
    }
  }

  Future<AdminVerificationItem?> loadVerificationDetail(String id) async {
    try {
      return await _repository.fetchVerificationById(id);
    } on ApiException catch (e) {
      _isForbidden = e.isForbidden;
      _actionError = e.isForbidden
          ? 'Access denied. Admin privileges are required.'
          : e.message;
      notifyListeners();
      return null;
    } catch (_) {
      _actionError = 'Could not load verification details.';
      notifyListeners();
      return null;
    }
  }

  Future<AdminVerificationItem?> reviewVerification({
    required String id,
    required bool approve,
    String? adminRemark,
  }) async {
    _isReviewing = true;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await _repository.reviewVerification(
        id: id,
        approve: approve,
        adminRemark: adminRemark,
      );

      // Update local cache immediately and refresh counts in background.
      final nextList = List<AdminVerificationItem>.from(_verifications);
      final idx = nextList.indexWhere((item) => item.id == id);
      if (idx >= 0) {
        if (_selectedFilter == 'pending') {
          nextList.removeAt(idx);
        } else {
          nextList[idx] = updated;
        }
        _verifications = nextList;
      }

      // Refresh dashboard stats so pending/verified counts stay exact.
      _stats = await _repository.fetchStats();
      return updated;
    } on ApiException catch (e) {
      _isForbidden = e.isForbidden;
      _actionError = e.isForbidden
          ? 'Access denied. Only administrators can review verifications.'
          : e.message;
      return null;
    } catch (_) {
      _actionError = 'Could not submit decision. Please try again.';
      return null;
    } finally {
      _isReviewing = false;
      notifyListeners();
    }
  }

  Future<void> loadWorkers({String? tab, String query = ''}) async {
    if (tab != null) _workerTab = tab;
    _isLoadingWorkers = true;
    notifyListeners();
    try {
      _workers = await _repository.fetchWorkers(tab: _workerTab, query: query);
    } catch (_) {
    } finally {
      _isLoadingWorkers = false;
      notifyListeners();
    }
  }

  Future<bool> toggleWorkerSuspended(String workerId, bool suspend) async {
    _actionError = null;
    try {
      await _repository.setWorkerSuspended(workerId, suspend);
      await loadWorkers();
      _overview = await _repository.fetchOverview();
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> loadBookings({String? status}) async {
    _isLoadingBookings = true;
    notifyListeners();
    try {
      final res = await _repository.fetchBookings(status: status);
      _bookings = res.bookings;
      _bookingCounts = res.counts;
    } catch (_) {
    } finally {
      _isLoadingBookings = false;
      notifyListeners();
    }
  }

  Future<void> loadFlags({String? status}) async {
    if (status != null) _flagFilter = status;
    _isLoadingFlags = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repository.fetchFlags(status: _flagFilter),
        _repository.fetchTrust(),
      ]);
      _flags = results[0] as List<AdminFlagItem>;
      _trust = results[1] as AdminTrustSummary?;
    } catch (_) {
    } finally {
      _isLoadingFlags = false;
      notifyListeners();
    }
    await loadReviewInsights();
  }

  Future<void> loadReviewInsights({String? category}) async {
    if (category != null) _insightsCategory = category;
    _isLoadingReviewInsights = true;
    _reviewInsightsError = null;
    _isReviewInsightsOffline = false;
    notifyListeners();

    try {
      _reviewInsights = await _repository.fetchReviewInsights(
        category: _insightsCategory,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 403) {
        _isForbidden = true;
      }
      _reviewInsightsError = e.message;
      _isReviewInsightsOffline = e.isNetworkError;
    } catch (_) {
      _reviewInsightsError = 'Unable to load marketplace review insights.';
    } finally {
      _isLoadingReviewInsights = false;
      notifyListeners();
    }
  }

  Future<bool> resolveFlag({
    required String flagId,
    required String action,
    String remark = '',
  }) async {
    _actionError = null;
    try {
      await _repository.resolveFlag(
        flagId: flagId,
        action: action,
        remark: remark,
      );
      await loadFlags();
      _overview = await _repository.fetchOverview();
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      return false;
    }
  }

  void clearActionError() {
    if (_actionError == null) return;
    _actionError = null;
    notifyListeners();
  }

  void reset() {
    _stats = null;
    _overview = null;
    _trust = null;
    _reviewInsights = null;
    _verifications = const [];
    _workers = const [];
    _bookings = const [];
    _bookingCounts = const {};
    _flags = const [];
    _selectedFilter = 'pending';
    _insightsCategory = 'all';
    _dashboardError = null;
    _verificationsError = null;
    _reviewInsightsError = null;
    _actionError = null;
    _isForbidden = false;
    _isOffline = false;
    _isReviewInsightsOffline = false;
    notifyListeners();
  }
}
