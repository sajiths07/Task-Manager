import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../services/device_id_service.dart';
import '../utils/constants.dart';

class AuthController extends ChangeNotifier {
  AuthController({
    AuthService? authService,
    DeviceIdService? deviceIdService,
  })  : _auth = authService ?? AuthService(),
        _deviceIds = deviceIdService ?? DeviceIdService.instance {
    _subscription = _auth.authStateChanges().listen(_onAuthState);
    _user = _auth.currentUser;
    unawaited(_bootstrap());
  }

  final AuthService _auth;
  final DeviceIdService _deviceIds;
  StreamSubscription<User?>? _subscription;

  User? _user;
  bool _skippedAuth = false;
  bool _forceAuthScreen = false;
  bool _busy = false;
  bool _ready = false;
  String? _errorMessage;
  String? _guestOwnerId;
  String? _pendingMigrationOwnerId;

  User? get user => _user;
  bool get isSignedIn => _user != null && !(_user!.isAnonymous);
  bool get isAnonymousGuest => _user?.isAnonymous == true;
  bool get skippedAuth => _skippedAuth || isAnonymousGuest;
  bool get busy => _busy;
  bool get isReady => _ready;
  String? get errorMessage => _errorMessage;
  bool get canEnterApp =>
      !_forceAuthScreen && (isSignedIn || skippedAuth);

  /// Cloud + local ownership key: Firebase uid for accounts, `guest_<deviceId>` for guests.
  String? get ownerId {
    if (isSignedIn) return _user!.uid;
    return _guestOwnerId;
  }

  String? get email => _user?.email;
  String? get displayName => _user?.displayName;

  /// Consumed once after guest → account sign-in so tasks can move to the new uid.
  String? takePendingMigrationOwnerId() {
    final id = _pendingMigrationOwnerId;
    _pendingMigrationOwnerId = null;
    return id;
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> _bootstrap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedGuest =
          prefs.getBool(AppConstants.guestModePrefsKey) ?? false;

      // Prefer a real signed-in account if Firebase restored one.
      if (_user != null && !_user!.isAnonymous) {
        await _setGuestModePersisted(false);
        _skippedAuth = false;
        _guestOwnerId = null;
        _forceAuthScreen = false;
        return;
      }

      // Firebase anonymous session survives normal app restarts.
      if (_user?.isAnonymous == true) {
        _skippedAuth = true;
        _forceAuthScreen = false;
        await _ensureGuestOwnerId();
        await _setGuestModePersisted(true);
        return;
      }

      // Local-only / previous guest choice — restore after restart even if
      // anonymous auth was unavailable or not yet restored.
      if (savedGuest) {
        await _restoreGuestSession(showError: false);
      }
    } catch (e) {
      debugPrint('Auth bootstrap failed: $e');
    } finally {
      _ready = true;
      notifyListeners();
    }
  }

  Future<void> _restoreGuestSession({required bool showError}) async {
    await _ensureGuestOwnerId();
    _forceAuthScreen = false;

    try {
      if (_auth.currentUser == null) {
        await _auth.signInAnonymously();
      }
      _skippedAuth = true;
      await _setGuestModePersisted(true);
    } catch (e) {
      // Still enter the app as a local guest so restart does not kick
      // the user back to the login/setup screen.
      _skippedAuth = true;
      await _setGuestModePersisted(true);
      if (showError) {
        _errorMessage =
            'Guest cloud backup unavailable. Tasks stay on this device. '
            '(${_auth.mapError(e)})';
      }
    }
  }

  void _onAuthState(User? user) {
    _user = user;
    if (user != null && !user.isAnonymous) {
      _skippedAuth = false;
      _guestOwnerId = null;
      unawaited(_setGuestModePersisted(false));
    } else if (user != null && user.isAnonymous) {
      _skippedAuth = true;
      unawaited(_ensureGuestOwnerId().then((_) async {
        await _setGuestModePersisted(true);
        notifyListeners();
      }));
    }
    notifyListeners();
  }

  Future<void> _ensureGuestOwnerId() async {
    _guestOwnerId ??= await _deviceIds.getGuestOwnerId();
  }

  Future<void> _setGuestModePersisted(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.guestModePrefsKey, value);
  }

  Future<void> continueAsGuest() async {
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      if (_auth.currentUser != null && !_auth.currentUser!.isAnonymous) {
        _skippedAuth = false;
        return;
      }
      await _restoreGuestSession(showError: true);
    } finally {
      _forceAuthScreen = false;
      _busy = false;
      notifyListeners();
    }
  }

  void requestSignIn() {
    _forceAuthScreen = true;
    _skippedAuth = false;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    return _runAuth(() => _auth.signIn(email: email, password: password));
  }

  Future<bool> signUp({
    required String email,
    required String password,
  }) async {
    return _runAuth(() => _auth.signUp(email: email, password: password));
  }

  Future<bool> signInWithGoogle() async {
    return _runAuth(_auth.signInWithGoogle);
  }

  Future<void> signOut() async {
    _busy = true;
    notifyListeners();
    try {
      await _auth.signOut();
      _skippedAuth = false;
      _forceAuthScreen = true;
      _guestOwnerId = null;
      _pendingMigrationOwnerId = null;
      _errorMessage = null;
      await _setGuestModePersisted(false);
    } catch (e) {
      _errorMessage = _auth.mapError(e);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> _runAuth(Future<UserCredential> Function() action) async {
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final previousOwner = ownerId;
      final wasGuest = skippedAuth || isAnonymousGuest;

      // Leave anonymous session before account sign-in so credentials apply cleanly.
      if (_auth.currentUser?.isAnonymous == true) {
        await _auth.signOut();
      }

      await action();
      _skippedAuth = false;
      _forceAuthScreen = false;
      if (wasGuest &&
          previousOwner != null &&
          previousOwner.startsWith('guest_') &&
          ownerId != null &&
          ownerId != previousOwner) {
        _pendingMigrationOwnerId = previousOwner;
      }
      _guestOwnerId = null;
      await _setGuestModePersisted(false);
      return true;
    } catch (e) {
      _errorMessage = _auth.mapError(e);
      // If account sign-in failed after leaving a guest session, put guest back.
      final prefs = await SharedPreferences.getInstance();
      final savedGuest =
          prefs.getBool(AppConstants.guestModePrefsKey) ?? false;
      if (savedGuest && _auth.currentUser == null) {
        await _restoreGuestSession(showError: false);
        _forceAuthScreen = true;
      }
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
