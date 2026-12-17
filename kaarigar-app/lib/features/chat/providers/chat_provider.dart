import 'package:flutter/foundation.dart';
import '../../../core/network/api_exception.dart';
import '../data/chat_repository.dart';
import '../models/chat_message_model.dart';

class ChatProvider extends ChangeNotifier {
  ChatProvider({required ChatRepository repository}) : _repo = repository;

  final ChatRepository _repo;

  String? _activeBookingId;
  List<ChatMessageModel> _messages = const [];
  List<PriceOfferModel> _offers = const [];
  List<ChatThreadSummary> _threads = const [];
  String _bookingStatus = 'pending';
  int? _agreedPrice;
  int? _priceMin;
  int? _priceMax;
  String? _lastServerTimestamp;
  bool _isLoading = false;
  bool _isSending = false;
  String? _error;

  List<ChatMessageModel> get messages => _messages;
  List<PriceOfferModel> get offers => _offers;
  List<ChatThreadSummary> get threads => _threads;
  String get bookingStatus => _bookingStatus;
  int? get agreedPrice => _agreedPrice;
  int? get priceMin => _priceMin;
  int? get priceMax => _priceMax;
  bool get isLoading => _isLoading;
  bool get isSending => _isSending;
  String? get error => _error;

  PriceOfferModel? get pendingOffer {
    for (final offer in _offers) {
      if (offer.isPending) return offer;
    }
    return null;
  }

  int get totalUnreadCount =>
      _threads.fold<int>(0, (sum, item) => sum + item.unreadCount);

  Future<void> loadInitial(String bookingId) async {
    _activeBookingId = bookingId;
    _isLoading = true;
    _error = null;
    _messages = const [];
    _offers = const [];
    _lastServerTimestamp = null;
    notifyListeners();

    try {
      final res = await _repo.getMessages(bookingId);
      if (_activeBookingId != bookingId) return;
      _messages = res.messages;
      _offers = res.offers;
      _bookingStatus = res.bookingStatus;
      _agreedPrice = res.agreedPrice;
      _priceMin = res.priceMin;
      _priceMax = res.priceMax;
      _lastServerTimestamp = _messages.isNotEmpty
          ? _messages.last.createdAt.toUtc().toIso8601String()
          : res.serverTime;
      await _repo.markRead(bookingId);
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Unable to load conversation.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> pollNewMessages(String bookingId) async {
    if (_activeBookingId != bookingId) return;
    final res = await _repo.getMessages(
      bookingId,
      after: _lastServerTimestamp,
    );
    if (_activeBookingId != bookingId) return;

    var changed = false;
    if (res.messages.isNotEmpty) {
      final existingIds = _messages.map((m) => m.id).toSet();
      final additions =
          res.messages.where((m) => !existingIds.contains(m.id)).toList();
      if (additions.isNotEmpty) {
        _messages = [..._messages, ...additions];
        _lastServerTimestamp =
            _messages.last.createdAt.toUtc().toIso8601String();
        changed = true;
        try {
          await _repo.markRead(bookingId);
        } catch (_) {}
      }
    }

    if (res.bookingStatus != _bookingStatus ||
        res.agreedPrice != _agreedPrice ||
        res.offers.length != _offers.length ||
        (res.offers.isNotEmpty &&
            _offers.isNotEmpty &&
            res.offers.first.status != _offers.first.status)) {
      _offers = res.offers;
      _bookingStatus = res.bookingStatus;
      _agreedPrice = res.agreedPrice;
      _priceMin = res.priceMin;
      _priceMax = res.priceMax;
      changed = true;
    }

    if (changed) {
      notifyListeners();
    }
  }

  Future<bool> sendText(String bookingId, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    _isSending = true;
    _error = null;
    notifyListeners();
    try {
      final msg = await _repo.sendTextMessage(bookingId, trimmed);
      _appendUniqueMessage(msg);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Could not send message.';
      return false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  Future<bool> sendVoice(
    String bookingId, {
    required Uint8List audioBytes,
    required String fileName,
    int? durationSec,
  }) async {
    _isSending = true;
    _error = null;
    notifyListeners();
    try {
      final msg = await _repo.sendVoiceMessage(
        bookingId,
        audioBytes: audioBytes,
        fileName: fileName,
        durationSec: durationSec,
      );
      _appendUniqueMessage(msg);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Could not upload voice note.';
      return false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  Future<bool> sendPriceOffer(String bookingId, int amount) async {
    _isSending = true;
    _error = null;
    notifyListeners();
    try {
      await _repo.createPriceOffer(bookingId, amount);
      await pollNewMessages(bookingId);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Could not send price offer.';
      return false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  Future<bool> respondOffer(
    String bookingId,
    String offerId,
    String action,
  ) async {
    _isSending = true;
    _error = null;
    notifyListeners();
    try {
      await _repo.respondToOffer(offerId, action);
      await pollNewMessages(bookingId);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Could not update offer.';
      return false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  Future<void> loadThreads() async {
    try {
      _threads = await _repo.listThreads();
      notifyListeners();
    } catch (_) {
      // Silent refresh for notification badge
    }
  }

  void _appendUniqueMessage(ChatMessageModel msg) {
    if (_messages.any((m) => m.id == msg.id)) return;
    _messages = [..._messages, msg];
    _lastServerTimestamp = msg.createdAt.toUtc().toIso8601String();
  }

  /// Clears all cached private conversations and threads on logout.
  void reset() {
    _activeBookingId = null;
    _messages = const [];
    _offers = const [];
    _threads = const [];
    _bookingStatus = 'pending';
    _agreedPrice = null;
    _priceMin = null;
    _priceMax = null;
    _lastServerTimestamp = null;
    _isLoading = false;
    _isSending = false;
    _error = null;
    notifyListeners();
  }
}
