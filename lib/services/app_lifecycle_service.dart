import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';

import '../screens/welcome_screen.dart';
import 'crypto_service.dart';
import 'navigation_service.dart';

class AppLifecycleService with WidgetsBindingObserver {
  AppLifecycleService._privateConstructor();

  static final AppLifecycleService instance =
      AppLifecycleService._privateConstructor();

  final ValueNotifier<bool> blurApp = ValueNotifier<bool>(false);

  bool _hasStarted = false;
  bool _shouldReturnToWelcome = false;
  bool _isBackgrounded = false;

  Timer? _backgroundLockTimer;
  DateTime? _lastMetricsChange;

  void start() {
    if (_hasStarted) {
      return;
    }

    WidgetsBinding.instance.addObserver(this);
    _hasStarted = true;
  }

  void stop() {
    if (!_hasStarted) {
      return;
    }

    WidgetsBinding.instance.removeObserver(this);
    _backgroundLockTimer?.cancel();
    blurApp.dispose();
    _hasStarted = false;
  }

  @override
  void didChangeMetrics() {
    /*
      This is called when screen size/orientation changes.
      We use it so rotation does not get treated like app switching.
    */
    _lastMetricsChange = DateTime.now();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      /*
        App switcher often triggers inactive first.
        Blur immediately so the app preview hides private data.
        Do NOT lock or navigate here, because rotation can also cause this.
      */
      blurApp.value = true;
      return;
    }

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      blurApp.value = true;
      _isBackgrounded = true;
      _startDelayedBackgroundLock();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      _isBackgrounded = false;
      blurApp.value = false;

      final shouldNavigate = _shouldReturnToWelcome;
      _shouldReturnToWelcome = false;

      if (shouldNavigate) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final navigator = NavigationService.navigatorKey.currentState;

          if (navigator == null) {
            return;
          }

          navigator.pushAndRemoveUntil(
            MaterialPageRoute<void>(
              builder: (_) => const WelcomeScreen(),
            ),
            (_) => false,
          );
        });
      }
    }
  }

  void _startDelayedBackgroundLock() {
    _backgroundLockTimer?.cancel();

    _backgroundLockTimer = Timer(const Duration(milliseconds: 900), () {
      if (!_isBackgrounded) {
        return;
      }

      if (_wasLikelyRotation()) {
        /*
          Rotation can briefly pause/resume the app.
          Do not lock or return to welcome for that.
        */
        return;
      }

      CryptoService.instance.lockVault();
      _shouldReturnToWelcome = true;
    });
  }

  bool _wasLikelyRotation() {
    final lastMetricsChange = _lastMetricsChange;

    if (lastMetricsChange == null) {
      return false;
    }

    final timeSinceMetricsChange = DateTime.now().difference(lastMetricsChange);

    return timeSinceMetricsChange.inMilliseconds < 2000;
  }
}