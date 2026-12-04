import 'package:flutter/foundation.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
import '../../customer/models/public_worker_model.dart';
import '../data/booking_repository.dart';
import '../models/booking_model.dart';

class BookingProvider extends ChangeNotifier {
  BookingProvider({required this._repository});

  final BookingRepository _repository;

  List<BookingModel> _customerBookings = const [];
  List<BookingModel> _incomingBookings = const [];
  List<PublicWorkerModel> _busyAlternatives = const [];

  bool _isLoadingCustomer = false;
  bool _isLoadingIncoming = false;
  bool _isCreating = false;
  String? _updatingBookingId;
  bool _isOffline = false;
  String? _customerError;
  String? _incomingError;
  String? _actionError;

  List<BookingModel> get customerBookings => _customerBookings;
  List<BookingModel> get incomingBookings => _incomingBookings;
  List<PublicWorkerModel> get busyAlternatives => _busyAlternatives;

  List<BookingModel> get activeCustomerBookings =>
      _customerBookings.where((b) => b.isActive).toList();
  List<BookingModel> get completedCustomerBookings => _customerBookings
      .where((b) => b.status == BookingStatus.completed)
      .toList();
  List<BookingModel> get cancelledCustomerBookings =>
      _customerBookings.where((b) => b.isCancelledOrClosed).toList();

  BookingModel? get activeWorkerJob {
    for (final b in _incomingBookings) {
      if (b.status == BookingStatus.accepted ||
          b.status == BookingStatus.onTheWay ||
          b.status == BookingStatus.inProgress) {
        return b;
      }
    }
    return null;
  }

  List<BookingModel> get pendingIncomingBookings => _incomingBookings
      .where((b) => b.status == BookingStatus.pending)
      .toList();

  bool get isLoadingCustomer => _isLoadingCustomer;
  bool get isLoadingIncoming => _isLoadingIncoming;
  bool get isCreating => _isCreating;
  String? get updatingBookingId => _updatingBookingId;
  bool get isOffline => _isOffline;
  String? get customerError => _customerError;
  String? get incomingError => _incomingError;
  String? get actionError => _actionError;

  Future<void> loadCustomerBookings({bool silent = false}) async {
    if (!silent) {
      _isLoadingCustomer = true;
      _customerError = null;
      _isOffline = false;
      notifyListeners();
    }

    try {
      _customerBookings = await _repository.fetchCustomerBookings();
    } on ApiException catch (e) {
      if (!silent) {
        _customerError = e.message;
        _isOffline = e.isNetworkError;
      }
    } catch (_) {
      if (!silent) {
        _customerError = 'Unable to load your bookings. Please try again.';
      }
    } finally {
      if (!silent) {
        _isLoadingCustomer = false;
      }
      notifyListeners();
    }
  }

  Future<void> loadIncomingBookings({bool silent = false}) async {
    if (!silent) {
      _isLoadingIncoming = true;
      _incomingError = null;
      _isOffline = false;
      notifyListeners();
    }

    try {
      _incomingBookings = await _repository.fetchIncomingBookings();
    } on ApiException catch (e) {
      if (!silent) {
        _incomingError = e.message;
        _isOffline = e.isNetworkError;
      }
    } catch (_) {
      if (!silent) {
        _incomingError =
            'Unable to load incoming job requests. Please try again.';
      }
    } finally {
      if (!silent) {
        _isLoadingIncoming = false;
      }
      notifyListeners();
    }
  }

  Future<BookingModel?> fetchBookingById(String bookingId) async {
    try {
      final fresh = await _repository.fetchBookingById(bookingId);
      _upsertBookingInLists(fresh);
      notifyListeners();
      return fresh;
    } catch (_) {
      return null;
    }
  }

  Future<BookingModel?> createBooking({
    required String workerId,
    required String description,
    required String address,
    required DateTime scheduledDate,
    BookingUrgency urgency = BookingUrgency.today,
    int? priceMin,
    int? priceMax,
    String? aiDiagnosis,
    List<String> photoUrls = const [],
  }) async {
    _isCreating = true;
    _actionError = null;
    _busyAlternatives = const [];
    notifyListeners();

    try {
      final created = await _repository.createBooking(
        workerId: workerId,
        description: description,
        address: address,
        scheduledDate: scheduledDate,
        urgency: urgency,
        priceMin: priceMin,
        priceMax: priceMax,
        aiDiagnosis: aiDiagnosis,
        photoUrls: photoUrls,
      );
      _customerBookings = [created, ..._customerBookings];
      return created;
    } on ApiException catch (e) {
      _actionError = e.message;
      if (e.isWorkerBusy &&
          e.data is Map<String, dynamic> &&
          (e.data as Map<String, dynamic>)['alternatives'] is List) {
        final raw =
            (e.data as Map<String, dynamic>)['alternatives'] as List<dynamic>;
        _busyAlternatives = raw
            .whereType<Map<String, dynamic>>()
            .map(PublicWorkerModel.fromJson)
            .toList();
      }
      return null;
    } catch (_) {
      _actionError = 'Could not submit booking request. Please try again.';
      return null;
    } finally {
      _isCreating = false;
      notifyListeners();
    }
  }

  Future<BookingModel?> acceptIncomingBooking(String bookingId) async {
    return _runWorkerAction(
      bookingId,
      () => _repository.acceptBooking(bookingId),
    );
  }

  Future<BookingModel?> declineIncomingBooking(
    String bookingId, {
    String declineReasonCode = 'other',
    String? declineReason,
  }) async {
    return _runWorkerAction(
      bookingId,
      () => _repository.declineBooking(
        bookingId,
        declineReasonCode: declineReasonCode,
        declineReason: declineReason,
      ),
    );
  }

  Future<BookingModel?> markOnTheWay(
    String bookingId, {
    int etaMinutes = 15,
  }) async {
    return _runWorkerAction(
      bookingId,
      () => _repository.markOnTheWay(bookingId, etaMinutes: etaMinutes),
    );
  }

  Future<BookingModel?> startJobWithCode(
    String bookingId,
    String code,
  ) async {
    return _runWorkerAction(
      bookingId,
      () => _repository.startJobWithCode(bookingId, code),
    );
  }

  Future<BookingModel?> completeIncomingBooking(
    String bookingId, {
    int? cashReceived,
    Uint8List? completionPhotoBytes,
    String? completionPhotoName,
  }) async {
    return _runWorkerAction(
      bookingId,
      () => _repository.completeBooking(
        bookingId,
        cashReceived: cashReceived,
        completionPhotoBytes: completionPhotoBytes,
        completionPhotoName: completionPhotoName,
      ),
    );
  }

  Future<bool> updateIncomingStatus({
    required String bookingId,
    required BookingStatus status,
    String? declineReason,
  }) async {
    final res = await _runWorkerAction(
      bookingId,
      () => _repository.updateBookingStatus(
        bookingId: bookingId,
        status: status,
        declineReason: declineReason,
      ),
    );
    return res != null;
  }

  Future<BookingModel?> cancelCustomerBooking(
    String bookingId, {
    String? reason,
  }) async {
    _updatingBookingId = bookingId;
    _actionError = null;
    notifyListeners();

    try {
      final updated =
          await _repository.cancelCustomerBooking(bookingId, reason: reason);
      _upsertBookingInLists(updated);
      return updated;
    } on ApiException catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError = 'Could not cancel this booking. Please try again.';
      return null;
    } finally {
      _updatingBookingId = null;
      notifyListeners();
    }
  }

  Future<BookingModel?> _runWorkerAction(
    String bookingId,
    Future<BookingModel> Function() action,
  ) async {
    _updatingBookingId = bookingId;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await action();
      _upsertBookingInLists(updated);
      return updated;
    } on ApiException catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError = 'Could not update booking status. Please try again.';
      return null;
    } finally {
      _updatingBookingId = null;
      notifyListeners();
    }
  }

  void _upsertBookingInLists(BookingModel updated) {
    if (_customerBookings.any((b) => b.id == updated.id)) {
      _customerBookings = _customerBookings
          .map((item) => item.id == updated.id ? updated : item)
          .toList();
    }
    if (_incomingBookings.any((b) => b.id == updated.id)) {
      _incomingBookings = _incomingBookings
          .map((item) => item.id == updated.id ? updated : item)
          .toList();
    }
  }

  void clearActionError() {
    if (_actionError == null && _busyAlternatives.isEmpty) return;
    _actionError = null;
    _busyAlternatives = const [];
    notifyListeners();
  }

  void reset() {
    _customerBookings = const [];
    _incomingBookings = const [];
    _busyAlternatives = const [];
    _customerError = null;
    _incomingError = null;
    _actionError = null;
    _isOffline = false;
    notifyListeners();
  }
}
