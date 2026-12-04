import 'dart:async';
import 'package:flutter/widgets.dart';

/// Reusable HTTP polling controller that polls every [baseInterval] while the
/// app is foregrounded, pauses automatically when backgrounded/hidden, and
/// applies exponential backoff on transient failures (up to [maxBackoff]).
class PollingService with WidgetsBindingObserver {
  PollingService({
    required this.onPoll,
    this.baseInterval = const Duration(seconds: 4),
    this.maxBackoff = const Duration(seconds: 30),
  });

  final Future<void> Function() onPoll;
  final Duration baseInterval;
  final Duration maxBackoff;

  Timer? _timer;
  bool _running = false;
  bool _inFlight = false;
  bool _appVisible = true;
  int _consecutiveErrors = 0;

  bool get isRunning => _running;

  void start({bool immediate = false}) {
    if (_running) return;
    _running = true;
    _consecutiveErrors = 0;
    WidgetsBinding.instance.addObserver(this);
    if (immediate) {
      unawaited(_tick());
    } else {
      _scheduleNext();
    }
  }

  void stop() {
    if (!_running) return;
    _running = false;
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  void dispose() {
    stop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed;
    if (visible == _appVisible) return;
    _appVisible = visible;
    if (!_running) return;

    if (_appVisible) {
      _consecutiveErrors = 0;
      _timer?.cancel();
      unawaited(_tick());
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _tick() async {
    if (!_running || !_appVisible || _inFlight) return;
    _inFlight = true;
    try {
      await onPoll();
      _consecutiveErrors = 0;
    } catch (_) {
      _consecutiveErrors = (_consecutiveErrors + 1).clamp(1, 6);
    } finally {
      _inFlight = false;
      if (_running && _appVisible) {
        _scheduleNext();
      }
    }
  }

  void _scheduleNext() {
    _timer?.cancel();
    final multiplier = _consecutiveErrors == 0 ? 1 : (1 << (_consecutiveErrors - 1));
    final nextMs = (baseInterval.inMilliseconds * multiplier)
        .clamp(baseInterval.inMilliseconds, maxBackoff.inMilliseconds);
    _timer = Timer(Duration(milliseconds: nextMs), _tick);
  }
}
