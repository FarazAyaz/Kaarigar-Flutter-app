import 'package:flutter/foundation.dart';
import '../../../core/network/api_exception.dart';
import '../data/feedback_repository.dart';
import '../models/complaint_model.dart';
import '../models/review_analysis_model.dart';
import '../models/review_model.dart';

class FeedbackProvider extends ChangeNotifier {
  FeedbackProvider({required this._repository});

  final FeedbackRepository _repository;

  WorkerReviewsSummaryModel _workerReviews = WorkerReviewsSummaryModel.empty;
  WorkerReviewInsightsModel? _workerReviewInsights;
  List<ComplaintModel> _myComplaints = const [];
  List<ComplaintModel> _adminComplaints = const [];
  String _adminComplaintFilter = 'open';

  bool _isLoadingWorkerReviews = false;
  bool _isLoadingWorkerInsights = false;
  bool _isLoadingMyComplaints = false;
  bool _isLoadingAdminComplaints = false;
  bool _isSubmitting = false;
  String? _resolvingComplaintId;
  bool _isOffline = false;
  bool _isForbidden = false;
  bool _isWorkerInsightsOffline = false;

  String? _workerReviewsError;
  String? _workerInsightsError;
  String? _myComplaintsError;
  String? _adminComplaintsError;
  String? _actionError;

  WorkerReviewsSummaryModel get workerReviews => _workerReviews;
  WorkerReviewInsightsModel? get workerReviewInsights => _workerReviewInsights;
  List<ComplaintModel> get myComplaints => _myComplaints;
  List<ComplaintModel> get adminComplaints => _adminComplaints;
  String get adminComplaintFilter => _adminComplaintFilter;

  bool get isLoadingWorkerReviews => _isLoadingWorkerReviews;
  bool get isLoadingWorkerInsights => _isLoadingWorkerInsights;
  bool get isLoadingMyComplaints => _isLoadingMyComplaints;
  bool get isLoadingAdminComplaints => _isLoadingAdminComplaints;
  bool get isSubmitting => _isSubmitting;
  String? get resolvingComplaintId => _resolvingComplaintId;
  bool get isOffline => _isOffline;
  bool get isForbidden => _isForbidden;
  bool get isWorkerInsightsOffline => _isWorkerInsightsOffline;

  String? get workerReviewsError => _workerReviewsError;
  String? get workerInsightsError => _workerInsightsError;
  String? get myComplaintsError => _myComplaintsError;
  String? get adminComplaintsError => _adminComplaintsError;
  String? get actionError => _actionError;

  Future<bool> submitReview({
    required String bookingId,
    required int rating,
    required String comment,
    int? qualityRating,
    int? punctualityRating,
    int? priceRating,
    int? behaviourRating,
    List<String> tags = const [],
    Uint8List? voiceBytes,
    String? voiceFileName,
  }) async {
    _isSubmitting = true;
    _actionError = null;
    notifyListeners();

    try {
      await _repository.submitReview(
        bookingId: bookingId,
        rating: rating,
        comment: comment,
        qualityRating: qualityRating,
        punctualityRating: punctualityRating,
        priceRating: priceRating,
        behaviourRating: behaviourRating,
        tags: tags,
        voiceBytes: voiceBytes,
        voiceFileName: voiceFileName,
      );
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      return false;
    } catch (_) {
      _actionError = 'Could not submit review. Please try again.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> loadWorkerReviews() async {
    _isLoadingWorkerReviews = true;
    _workerReviewsError = null;
    _isOffline = false;
    notifyListeners();

    try {
      _workerReviews = await _repository.fetchWorkerReviews();
    } on ApiException catch (e) {
      _workerReviewsError = e.message;
      _isOffline = e.isNetworkError;
    } catch (_) {
      _workerReviewsError = 'Unable to load received reviews.';
    } finally {
      _isLoadingWorkerReviews = false;
      notifyListeners();
    }
  }

  Future<void> loadWorkerFeedbackAnalysis() async {
    _isLoadingWorkerInsights = true;
    _workerInsightsError = null;
    _isWorkerInsightsOffline = false;
    notifyListeners();

    try {
      _workerReviewInsights = await _repository.fetchWorkerFeedbackAnalysis();
    } on ApiException catch (e) {
      _workerInsightsError = e.message;
      _isWorkerInsightsOffline = e.isNetworkError;
    } catch (_) {
      _workerInsightsError = 'Unable to analyze feedback right now.';
    } finally {
      _isLoadingWorkerInsights = false;
      notifyListeners();
    }
  }

  Future<bool> submitComplaint({
    required String workerId,
    required String description,
  }) async {
    _isSubmitting = true;
    _actionError = null;
    notifyListeners();

    try {
      final created = await _repository.submitComplaint(
        workerId: workerId,
        description: description,
      );
      _myComplaints = [created, ..._myComplaints];
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      return false;
    } catch (_) {
      _actionError = 'Could not file complaint. Please try again.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> loadMyComplaints() async {
    _isLoadingMyComplaints = true;
    _myComplaintsError = null;
    _isOffline = false;
    notifyListeners();

    try {
      _myComplaints = await _repository.fetchMyComplaints();
    } on ApiException catch (e) {
      _myComplaintsError = e.message;
      _isOffline = e.isNetworkError;
    } catch (_) {
      _myComplaintsError = 'Unable to load your complaints.';
    } finally {
      _isLoadingMyComplaints = false;
      notifyListeners();
    }
  }

  Future<void> loadAdminComplaints({String? status}) async {
    if (status != null) {
      _adminComplaintFilter = status;
    }

    _isLoadingAdminComplaints = true;
    _adminComplaintsError = null;
    _isOffline = false;
    _isForbidden = false;
    notifyListeners();

    try {
      _adminComplaints = await _repository.fetchAdminComplaints(
        status: _adminComplaintFilter,
      );
    } on ApiException catch (e) {
      _isOffline = e.isNetworkError;
      _isForbidden = e.isForbidden;
      _adminComplaintsError = e.isForbidden
          ? 'Access denied. Admin privileges are required to review complaints.'
          : e.message;
    } catch (_) {
      _adminComplaintsError = 'Unable to load complaints.';
    } finally {
      _isLoadingAdminComplaints = false;
      notifyListeners();
    }
  }

  Future<bool> resolveAdminComplaint({
    required String complaintId,
    required ComplaintStatusType status,
    required String adminRemark,
  }) async {
    _resolvingComplaintId = complaintId;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await _repository.resolveAdminComplaint(
        complaintId: complaintId,
        status: status,
        adminRemark: adminRemark,
      );

      final next = List<ComplaintModel>.from(_adminComplaints);
      final idx = next.indexWhere((c) => c.id == complaintId);
      if (idx >= 0) {
        if (_adminComplaintFilter == 'open') {
          next.removeAt(idx);
        } else {
          next[idx] = updated;
        }
        _adminComplaints = next;
      }
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      return false;
    } catch (_) {
      _actionError = 'Could not update complaint. Please try again.';
      return false;
    } finally {
      _resolvingComplaintId = null;
      notifyListeners();
    }
  }

  void clearActionError() {
    if (_actionError == null) return;
    _actionError = null;
    notifyListeners();
  }

  void reset() {
    _workerReviews = WorkerReviewsSummaryModel.empty;
    _workerReviewInsights = null;
    _myComplaints = const [];
    _adminComplaints = const [];
    _adminComplaintFilter = 'open';
    _workerReviewsError = null;
    _workerInsightsError = null;
    _myComplaintsError = null;
    _adminComplaintsError = null;
    _actionError = null;
    _isOffline = false;
    _isWorkerInsightsOffline = false;
    _isForbidden = false;
    notifyListeners();
  }
}
