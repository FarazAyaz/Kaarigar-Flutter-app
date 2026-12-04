import 'package:flutter/foundation.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
import '../data/booking_repository.dart';
import '../models/booking_model.dart';

class BookingProvider extends ChangeNotifier {
  BookingProvider({required this._repository});

  final BookingRepository _repository;

  List<BookingModel> _customerBookings = const [];
  List<BookingModel> _incomingBookings = const [];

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

  List<BookingModel> get activeCustomerBookings =>
      _customerBookings.where((b) => b.isActive).toList();
  List<BookingModel> get completedCustomerBookings => _customerBookings
      .where((b) => b.status == BookingStatus.completed)
      .toList();
  List<BookingModel> get cancelledCustomerBookings => _customerBookings
      .where((b) => b.status == BookingStatus.declined)
      .toList();

  bool get isLoadingCustomer => _isLoadingCustomer;
  bool get isLoadingIncoming => _isLoadingIncoming;
  bool get isCreating => _isCreating;
  String? get updatingBookingId => _updatingBookingId;
  bool get isOffline => _isOffline;
  String? get customerError => _customerError;
  String? get incomingError => _incomingError;
  String? get actionError => _actionError;

  Future<void> loadCustomerBookings() async {
    _isLoadingCustomer = true;
    _customerError = null;
    _isOffline = false;
    notifyListeners();

    try {
      _customerBookings = await _repository.fetchCustomerBookings();
    } on ApiException catch (e) {
      _customerError = e.message;
      _isOffline = e.isNetworkError;
    } catch (_) {
      _customerError = 'Unable to load your bookings. Please try again.';
    } finally {
      _isLoadingCustomer = false;
      notifyListeners();
    }
  }

  Future<void> loadIncomingBookings() async {
    _isLoadingIncoming = true;
    _incomingError = null;
    _isOffline = false;
    notifyListeners();

    try {
      _incomingBookings = await _repository.fetchIncomingBookings();
    } on ApiException catch (e) {
      _incomingError = e.message;
      _isOffline = e.isNetworkError;
    } catch (_) {
      _incomingError = 'Unable to load incoming job requests. Please try again.';
    } finally {
      _isLoadingIncoming = false;
      notifyListeners();
    }
  }

  Future<BookingModel?> createBooking({
    required String workerId,
    required String description,
    required String address,
    required DateTime scheduledDate,
  }) async {
    _isCreating = true;
    _actionError = null;
    notifyListeners();

    try {
      final created = await _repository.createBooking(
        workerId: workerId,
        description: description,
        address: address,
        scheduledDate: scheduledDate,
      );
      _customerBookings = [created, ..._customerBookings];
      return created;
    } on ApiException catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError = 'Could not submit booking request. Please try again.';
      return null;
    } finally {
      _isCreating = false;
      notifyListeners();
    }
  }

  Future<bool> updateIncomingStatus({
    required String bookingId,
    required BookingStatus status,
    String? declineReason,
  }) async {
    _updatingBookingId = bookingId;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await _repository.updateBookingStatus(
        bookingId: bookingId,
        status: status,
        declineReason: declineReason,
      );
      _incomingBookings = _incomingBookings
          .map((item) => item.id == bookingId ? updated : item)
          .toList();
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      return false;
    } catch (_) {
      _actionError = 'Could not update booking status. Please try again.';
      return false;
    } finally {
      _updatingBookingId = null;
      notifyListeners();
    }
  }

  Future<BookingModel?> cancelCustomerBooking(String bookingId) async {
    _updatingBookingId = bookingId;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await _repository.cancelCustomerBooking(bookingId);
      _customerBookings = _customerBookings
          .map((item) => item.id == bookingId ? updated : item)
          .toList();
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

  void clearActionError() {
    if (_actionError == null) return;
    _actionError = null;
    notifyListeners();
  }

  void reset() {
    _customerBookings = const [];
    _incomingBookings = const [];
    _customerError = null;
    _incomingError = null;
    _actionError = null;
    _isOffline = false;
    notifyListeners();
  }
}
