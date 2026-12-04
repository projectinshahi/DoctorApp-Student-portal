import 'dart:convert';
// lib/providers/auth_provider.dart
import 'package:flutter/foundation.dart';

import '../View_model/auth_result_model.dart';
import '../core/constant/api_constant.dart';
import '../core/constant/local_storage.dart';
import '../services/Auth_services.dart';
import '../services/refresh_api_services.dart';
import '../services/selection_content_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  /// The signed-in student's id, read from the stored access token.
  ///
  /// The token is the one place the id is known both right after a sign-in
  /// and on an app launch with the session restored — the sign-in response
  /// only covers the first, and that is the rarer of the two.
  static Future<int?> currentStudentId() async =>
      userIdFromToken(await LocalStorage.getAccessToken());

  /// The `userId` claim of a JWT. Read, not verified — the server verifies
  /// every request; this only needs to know whose token it is.
  @visibleForTesting
  static int? userIdFromToken(String? token) {
    if (token == null) return null;
    final parts = token.split('.');
    if (parts.length != 3) return null;
    try {
      final claims = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      if (claims is! Map) return null;
      final id = claims['userId'];
      return id is int ? id : int.tryParse('${id ?? ''}');
    } catch (_) {
      return null;
    }
  }

  AuthStatus _status = AuthStatus.unknown;
  String? _sessionMessage;
  bool _isLoggingOut = false;

  /// The server's sentence about a device that was just signed out, held
  /// until a screen has shown it. Null except right after a sign-in that
  /// displaced another device.
  String? _signInNotice;
  bool _hasSelectedExam = false; // NEW

  /// True while the server is being asked whether this account already has a
  /// course. The gate shows the splash meanwhile — without it the selection
  /// screen flashes up for a student who has one.
  bool _resolvingSelection = false;

  /// True from the moment a sign-in is accepted until the app is ready to
  /// show what comes next. The gate renders the loading screen throughout.
  bool _signingIn = false;

  final AuthService _authService = AuthService();

  /// True once an authenticated request has succeeded in this run.
  ///
  /// A session that dies *while in use* deserves an interruption — the
  /// student was mid-something and needs to know why it stopped. A session
  /// already dead at launch does not: they have touched nothing, and the
  /// login screen's own banner says it without a modal in the way.
  bool _sessionWasLive = false;

  bool get sessionWasLive => _sessionWasLive;

  AuthProvider() {
    ApiClient.onSessionExpired = _onSessionExpired;
    ApiClient.onAuthenticatedSuccess = () => _sessionWasLive = true;
    _checkInitialAuthState();
  }

  AuthStatus get status => _status;
  String? get sessionMessage => _sessionMessage;
  bool get isLoggingOut => _isLoggingOut;

  String? get signInNotice => _signInNotice;

  void clearSignInNotice() {
    _signInNotice = null;
    notifyListeners();
  }
  bool get hasSelectedExam => _hasSelectedExam; // NEW
  bool get isResolvingSelection => _resolvingSelection;
  bool get isSigningIn => _signingIn;

  /// Whether the account already has a course, asking the server when the
  /// local flag says no.
  ///
  /// `hasSelectedExam` is a local boolean set only by finishing the selection
  /// screen, so it is missing on a reinstall, on a cleared cache and on every
  /// new device — and the app then asked a student who chose their course
  /// months ago to choose it again. The server knows; ask it.
  ///
  /// Returns true when the student can go straight to the home screen.
  Future<bool> resolveExamSelection() async {
    if (_hasSelectedExam) return true;

    if (!_resolvingSelection) {
      _resolvingSelection = true;
      notifyListeners();
    }

    final result = await SelectionContentService().fetchSelectionContent();
    _resolvingSelection = false;

    // Only a definite "yes" is worth writing down. A failed call means we do
    // not know, and sending a returning student to the selection screen
    // because their connection dropped is the same bug again.
    if (result.isSuccess && result.content?.hasSelection == true) {
      await LocalStorage.setHasSelectedExam(true);
      _hasSelectedExam = true;
      notifyListeners();
      return true;
    }

    notifyListeners();
    return false;
  }

  Future<void> _checkInitialAuthState() async {
    final accessToken = await LocalStorage.getAccessToken();

    if (accessToken != null && accessToken.isNotEmpty) {
      _hasSelectedExam = await LocalStorage.getHasSelectedExam(); // NEW
      _status = AuthStatus.authenticated;
      // A returning student on a reinstalled app has a token but no flag.
      if (!_hasSelectedExam) {
        notifyListeners();
        await resolveExamSelection();
      }
    } else {
      _status = AuthStatus.unauthenticated;
    }

    notifyListeners();
  }

  /// The server's own wording, not a generic line.
  ///
  /// "You were signed out because your account was accessed on another
  /// device" is the difference between a student understanding what happened
  /// and one who thinks the app is broken — and it is why the backend
  /// distinguishes SESSION_ENDED from a plain expiry at all.
  void _onSessionExpired(String? message) {
    _status = AuthStatus.unauthenticated;
    // Only overwrite when there is something to say. A null means the app
    // simply has no session — after a logout, or on a fresh install — and
    // the login screen needs no banner for that.
    if (message != null) _sessionMessage = message;
    notifyListeners();
  }

  /// Consumed by the gate after it has shown the interruption, so the next
  /// sign-in starts from a clean slate.
  void markSessionEndShown() => _sessionWasLive = false;

  Future<AuthResultModel> signInWithGoogle() async {
    final result = await _authService.signInWithGoogle();
    await adoptSession(result);
    return result;
  }

  /// Takes a session that another provider obtained.
  ///
  /// The login screens sign in through GoogleSignInIntergration, which stores
  /// the tokens but knows nothing about this provider — so without this call
  /// the status stayed `unauthenticated`, AuthGate went on rendering the
  /// login screen, and the student only reached home on some later unrelated
  /// rebuild. That was the "login, see the login screen, then it refreshes
  /// into home" flicker.
  Future<void> adoptSession(AuthResultModel result) async {
    _signingIn = true;
    notifyListeners();

    // Shown verbatim, and only when the server sent one. It is null on a new
    // account and on a same-device re-login — telling a student they were
    // signed out on "another device" when it was this phone is worse than
    // saying nothing.
    _signInNotice = result.notice;

    // A brand new account has no course, so there is nothing to ask the
    // server about. Skipping the round trip sends them straight to the
    // picker instead of through a spinner first.
    _hasSelectedExam =
        result.isNewUser ? false : await LocalStorage.getHasSelectedExam();

    // Signing in on a new phone: the flag is local, the course is not, so
    // the server has to be asked.
    final mustResolve = !result.isNewUser && !_hasSelectedExam;

    // Raised *before* the notify, not inside resolveExamSelection.
    //
    // The status flip rebuilds AuthGate immediately. If this were still
    // false, the gate would render the course picker for the one frame
    // before the request starts — picker, then splash, then home. Setting it
    // first means the student sees a loading screen for the whole wait.
    _resolvingSelection = mustResolve;

    _status = AuthStatus.authenticated;
    _sessionMessage = null;
    notifyListeners();

    if (mustResolve) await resolveExamSelection();

    // No floor: the loading screen ends the moment the work does. A fast
    // sign-in will flash it briefly, which is the trade for never making
    // anyone wait on a timer rather than on the server.
    _signingIn = false;
    notifyListeners();
  }

  /// Call this from ExamSelectionScreen right after a successful save,
  /// instead of navigating manually — AuthGate will react automatically.
  Future<void> markExamSelected() async {
    await LocalStorage.setHasSelectedExam(true);
    _hasSelectedExam = true;
    notifyListeners();
  }

  /// Deletes the account on the server, then forgets it here.
  ///
  /// No logout call afterwards: the session dies with the account, so
  /// /auth/logout would only answer 401. A non-200 throws with the server's
  /// message and nothing is cleared — the account is still there.
  Future<void> deleteAccount() async {
    final response =
        await ApiClient.delete('${ApiConstant.baseUrl}/users/me');
    if (response.statusCode != 200) {
      String? message;
      try {
        message = jsonDecode(response.body)['error']?['message']?.toString();
      } catch (_) {}
      throw Exception(message ?? 'Could not delete the account. Try again.');
    }
    await signOut(notifyServer: false);
  }

  /// The student's own sign-out (and the end of [deleteAccount]).
  ///
  /// [AuthService.signOut] removes the FCM token and ends the session on the
  /// server before clearing local storage. A session the server ended itself
  /// (SESSION_ENDED, REFRESH_TOKEN_REUSED, a blocked account) never comes
  /// through here: ApiClient clears storage and reports it via
  /// onSessionExpired, so there is no logout call to loop on.
  Future<void> signOut({bool notifyServer = true}) async {
    _isLoggingOut = true;
    notifyListeners();

    await _authService.signOut(notifyServer: notifyServer);

    _status = AuthStatus.unauthenticated;
    _sessionMessage = null;
    _hasSelectedExam = false; // NEW — reset so next login re-checks properly
    _isLoggingOut = false;
    notifyListeners();
  }
}