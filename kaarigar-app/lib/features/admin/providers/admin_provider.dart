import 'package:flutter/foundation.dart';
import '../../../core/network/api_exception.dart';
import '../data/admin_repository.dart';
import '../models/admin_stats_model.dart';
import '../models/admin_verification_model.dart';

class AdminProvider extends ChangeNotifier {
  AdminProvider({required this._repository});

  final AdminRepository _repository;

  AdminStatsModel? _stats;
  List<AdminVerificationItem> _verifications = const [];
  String _selectedFilter = 'pending'; // pending | approved | rejected | all

  bool _isLoadingDashboard = false;
  bool _isLoadingVerifications = false;
  bool _isReviewing = false;
  bool _isForbidden = false;
  bool _isOffline = false;
  String? _dashboardError;
  String? _verificationsError;
  String? _actionError;

  AdminStatsModel? get stats => _stats;
  List<AdminVerificationItem> get verifications => _verifications;
  String get selectedFilter => _selectedFilter;

  bool get isLoadingDashboard => _isLoadingDashboard;
  bool get isLoadingVerifications => _isLoadingVerifications;
  bool get isReviewing => _isReviewing;
  bool get isForbidden => _isForbidden;
  bool get isOffline => _isOffline;
  String? get dashboardError => _dashboardError;
  String? get verificationsError => _verificationsError;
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

  void clearActionError() {
    if (_actionError == null) return;
    _actionError = null;
    notifyListeners();
  }

  void reset() {
    _stats = null;
    _verifications = const [];
    _selectedFilter = 'pending';
    _dashboardError = null;
    _verificationsError = null;
    _actionError = null;
    _isForbidden = false;
    _isOffline = false;
    notifyListeners();
  }
}
