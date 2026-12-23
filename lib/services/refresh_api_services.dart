// lib/services/api_client.dart
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/constant/api_constant.dart';
import '../core/constant/local_storage.dart';

class ApiClient {
  // Prevents multiple simultaneous refresh calls if several requests
  // fail with 401 at the same time (e.g. parallel API calls on one screen)
  static Future<String>? _refreshInFlight;

  // Optional: set this from AuthProvider so ApiClient can notify it
  // when the session dies (see AuthProvider below for wiring)
  /// Called when the session is definitively over. The message is the
  /// server's own — "You were signed out because your account was accessed on
  /// another device" tells the student something a generic "session expired"
  /// does not, and it is the whole reason the backend distinguishes these
  /// codes.
  /// Null message means "no session", not "your session ended".
  ///
  /// Signing out, or opening the app with nothing stored, is not an event
  /// worth explaining — the login screen already says where you are. Only a
  /// session that was taken away carries a sentence.
  static void Function(String? message)? onSessionExpired;

  /// Fired the first time an authenticated request actually succeeds.
  ///
  /// This is what separates "the session died while you were using the app"
  /// from "you opened the app and the token was already dead". A cold start
  /// with a revoked session never gets a 200, so it never fires — and the
  /// student is not met by a modal before touching anything.
  static void Function()? onAuthenticatedSuccess;

  /// Test seam: when set, every request (including /refresh) goes through
  /// this client instead of a fresh one per call.
  @visibleForTesting
  static http.Client? httpClient;

  /// How long /refresh may take before it counts as a network failure.
  /// Generous on purpose: the backend sleeps when idle and a cold start can
  /// take most of a minute. Giving up early is worse than waiting — the
  /// server may still rotate the token, and the next attempt would then
  /// replay the old one (REFRESH_TOKEN_REUSED) and end the session for real.
  static const Duration refreshTimeout = Duration(seconds: 60);

  /// Same behaviour as the top-level `http.get` etc.: one client per call,
  /// closed afterwards — unless a test client is installed.
  static Future<T> _withClient<T>(Future<T> Function(http.Client c) fn) async {
    final injected = httpClient;
    if (injected != null) return fn(injected);
    final client = http.Client();
    try {
      return await fn(client);
    } finally {
      client.close();
    }
  }

  static Future<http.Response> get(String url) => _sendWithAuth((token) =>
      _withClient((c) => c.get(Uri.parse(url), headers: _headers(token))));

  static Future<http.Response> post(String url, {Map<String, dynamic>? body}) =>
      _sendWithAuth((token) => _withClient((c) => c.post(
            Uri.parse(url),
            headers: _headers(token),
            body: jsonEncode(body ?? {}),
          )));

  static Future<http.Response> put(String url, {Map<String, dynamic>? body}) =>
      _sendWithAuth((token) => _withClient((c) => c.put(
            Uri.parse(url),
            headers: _headers(token),
            body: jsonEncode(body ?? {}),
          )));

  static Future<http.Response> patch(String url, {Map<String, dynamic>? body}) =>
      _sendWithAuth((token) => _withClient((c) => c.patch(
            Uri.parse(url),
            headers: _headers(token),
            body: jsonEncode(body ?? {}),
          )));

  static Future<http.Response> delete(String url) => _sendWithAuth((token) =>
      _withClient((c) => c.delete(Uri.parse(url), headers: _headers(token))));

  /// One authenticated POST that never touches the session: no refresh on a
  /// 401, no sign-out callback, no change to the stored tokens.
  ///
  /// For /auth/logout. A refresh started from inside a logout could rotate
  /// the tokens after they were cleared and write them back, and a 401 there
  /// must not announce a session end the student asked for. Best-effort:
  /// null when there is no access token, or the call fails or times out.
  static Future<http.Response?> postWithoutRefresh(
    String url, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final token = await LocalStorage.getAccessToken();
    if (token == null || token.isEmpty) return null;
    try {
      final response = await _withClient((c) => c.post(
            Uri.parse(url),
            headers: _headers(token),
            body: jsonEncode(const {}),
          )).timeout(timeout);
      if (kDebugMode) {
        debugPrint('API  POST  ${response.statusCode}  ${Uri.parse(url).path}');
      }
      return response;
    } catch (e) {
      if (kDebugMode) debugPrint('API  POST $url failed: $e');
      return null;
    }
  }

  static Map<String, String> _headers(String token) => {
    "Content-Type": "application/json",
    "Authorization": "Bearer $token",
  };

  static Future<http.Response> _sendWithAuth(
      Future<http.Response> Function(String accessToken) requestFn,
      ) async {
    final accessToken = await LocalStorage.getAccessToken();

    if (accessToken == null) {
      // No token at all: nothing ended, so nothing to announce. Without
      // this, a background request firing just after a deliberate logout put
      // "Please log in to continue" on the login screen the student had
      // chosen to go to.
      _handleSessionExpired(null);
      throw SessionExpiredException("Not signed in");
    }

    final startedAt = DateTime.now();
    var response = await requestFn(accessToken);
    if (kDebugMode) {
      final ms = DateTime.now().difference(startedAt).inMilliseconds;
      // Debug only, and never the body — it carries the tokens. Enough to
      // tell a slow server from a slow app.
      // The method matters: GET and POST on /quiz-attempts are the history
      // fetch and the attempt start, and they are very different calls.
      debugPrint('API ${ms}ms  ${response.request?.method}  '
          '${response.statusCode}  ${response.bodyBytes.length}b  '
          '${response.request?.url.path}');
    }

    // 403 is its own ending: the account is disabled, and no amount of
    // refreshing fixes that. Without this the response fell through as if it
    // were ordinary data.
    if (response.statusCode == 403) {
      final blocked = _errorCode(response) == "ACCOUNT_BLOCKED";
      if (blocked) {
        await LocalStorage.clearAll();
        final message = _errorMessage(response) ??
            "This account has been disabled. Please contact support.";
        _handleSessionExpired(message);
        throw SessionExpiredException(message);
      }
      // Any other 403 is a permission answer about one resource — a locked
      // lesson, someone else's comment — and belongs to the caller.
      return response;
    }

    if (response.statusCode != 401) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        onAuthenticatedSuccess?.call();
      }
      return response;
    }

    // Got a 401 — three different things share that status, and only one of
    // them is worth a refresh.
    final code = _errorCode(response);

    // These mean the session is definitively dead. Refreshing here is the bug
    // this design exists to prevent: /refresh answers 401 too, so the app
    // would spin instead of telling the student why they were signed out.
    //
    // USER_NOT_FOUND belongs with them: the account is gone, and a refresh
    // for a student who no longer exists can only fail a second time.
    if (code == "SESSION_ENDED" ||
        code == "SESSION_NOT_FOUND" ||
        code == "REFRESH_TOKEN_REUSED" ||
        code == "USER_NOT_FOUND") {
      await LocalStorage.clearAll();
      final message = signedOutMessage(code);
      _handleSessionExpired(message);
      throw SessionExpiredException(message);
    }

    // Otherwise assume the access token just expired naturally — refresh and retry once
    final String newAccessToken;
    try {
      newAccessToken = await _refreshAccessToken();
    } on SessionExpiredException catch (e) {
      // The refresh was refused. Nearly always a token that simply ran out —
      // the server's own words for it are "Invalid or expired refresh token",
      // which reads like a fault rather than a timeout. A blocked account is
      // the exception: its own message says why.
      _handleSessionExpired(
          e is AccountBlockedException ? e.message : timedOutMessage);
      rethrow;
    }
    // Anything else from the refresh (RefreshUnavailableException: no
    // network, timeout, 5xx, a gateway page) propagates untouched. The
    // session may well be fine: the caller shows its usual "try again" state,
    // the tokens stay, and the next request simply refreshes again. Signing
    // the student out over a flaky connection was the bug.

    // Same for the retry itself: a network error here is a network error.
    response = await requestFn(newAccessToken);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      onAuthenticatedSuccess?.call();
    }
    return response;
  }

  /// The server's `error.code`, or null on a body that is not the usual
  /// envelope.
  static String? _errorCode(http.Response response) =>
      _error(response)?["code"]?.toString();

  static String? _errorMessage(http.Response response) {
    final message = _error(response)?["message"]?.toString();
    return (message == null || message.isEmpty) ? null : message;
  }

  static Map<String, dynamic>? _error(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map && body["error"] is Map) {
        return Map<String, dynamic>.from(body["error"] as Map);
      }
    } catch (_) {
      // A gateway error page is not JSON. Not knowing the code is fine; it
      // just means no special handling.
    }
    return null;
  }

  static Future<String> _refreshAccessToken() {
    // Dedup: if a refresh is already in progress (from a parallel request),
    // reuse its result instead of firing a second /refresh call
    _refreshInFlight ??= _doRefresh();
    return _refreshInFlight!.whenComplete(() => _refreshInFlight = null);
  }

  static Future<String> _doRefresh() async {
    final refreshToken = await LocalStorage.getRefreshToken();

    if (refreshToken == null) {
      throw SessionExpiredException("No refresh token found. Please sign in again.");
    }

    final http.Response response;
    try {
      response = await _withClient((c) => c.post(
            Uri.parse(ApiConstant.refresh),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({"refreshToken": refreshToken}),
          )).timeout(refreshTimeout);
    } catch (e) {
      // SocketException, TimeoutException, ClientException, ... — we never
      // heard the server's answer, so we know nothing about the session.
      throw RefreshUnavailableException(cause: e);
    }

    if (response.statusCode == 200) {
      final String access;
      final String refresh;
      try {
        final data = jsonDecode(response.body);
        access = data["accessToken"] as String;
        refresh = data["refreshToken"] as String;
      } catch (e) {
        throw RefreshUnavailableException(statusCode: 200, cause: e);
      }

      // Signed out while the refresh was in flight (sign-out gives up on a
      // slow call and clears storage). Saving now would sign the student
      // back in behind their back.
      if (await LocalStorage.getRefreshToken() != refreshToken) {
        throw RefreshUnavailableException(statusCode: 200);
      }

      // Save BOTH — backend rotates the refresh token on every use
      await LocalStorage.saveAccessToken(access);
      await LocalStorage.saveRefreshToken(refresh);

      return access;
    }

    // Only a definitive answer ends the session: 401 (expired, invalid,
    // reused, session gone, user gone) or 400 (no token sent). A 5xx, a 429,
    // or a gateway's 502/503 while the server wakes up says nothing about
    // the session.
    if (response.statusCode == 401 || response.statusCode == 400) {
      await LocalStorage.clearAll();
      throw SessionExpiredException(
        _errorMessage(response) ?? "Session expired. Please sign in again.",
      );
    }

    // A blocked account is as definitive as a 401 — /refresh answers it with
    // the same 403 ACCOUNT_BLOCKED envelope as every other endpoint.
    if (response.statusCode == 403 &&
        _errorCode(response) == "ACCOUNT_BLOCKED") {
      await LocalStorage.clearAll();
      throw AccountBlockedException(
        _errorMessage(response) ??
            "This account has been disabled. Please contact support.",
      );
    }

    throw RefreshUnavailableException(statusCode: response.statusCode);
  }

  /// What a student is told when their session ends, in the app's words.
  ///
  /// The server sends one sentence for five different causes — a logout, an
  /// admin revoking sessions, a block, a reused token, a sign-in elsewhere —
  /// and that sentence blames another device. A student who simply logged out
  /// themselves was being told something untrue, which reads worse than
  /// saying less. So the app says only what it is sure of.
  ///
  /// A sign-in that genuinely displaced another device still says so: that
  /// comes back from the sign-in call itself, not from here.
  @visibleForTesting
  static String signedOutMessage(String? code) => switch (code) {
        "USER_NOT_FOUND" => "This account is no longer available.",
        _ => "You have been signed out. Please sign in again.",
      };

  /// The ordinary ending: nobody did anything, the session aged out.
  @visibleForTesting
  static const String timedOutMessage =
      "Your session has timed out. Please sign in again.";

  static void _handleSessionExpired(String? message) {
    onSessionExpired?.call(message);
  }
}


// lib/exceptions/session_expired_exception.dart
class SessionExpiredException implements Exception {
  final String message;
  SessionExpiredException(this.message);

  @override
  String toString() => message;
}

/// /refresh answered 403 ACCOUNT_BLOCKED. Still a [SessionExpiredException]
/// (every service already maps that to "signed out"), but its message is the
/// server's and is shown as-is.
class AccountBlockedException extends SessionExpiredException {
  AccountBlockedException(super.message);
}

/// The token refresh could not be completed for a reason that says nothing
/// about the session — no network, a timeout, a 5xx/429, or a body that was
/// not the expected JSON. Tokens are kept and nobody is signed out.
///
/// Deliberately NOT a [SessionExpiredException]: every service maps that to
/// "signed out", and anything else to its usual network / "try again" kind.
class RefreshUnavailableException implements Exception {
  final int? statusCode;
  final Object? cause;
  RefreshUnavailableException({this.statusCode, this.cause});

  String get message =>
      'Could not reach the server. Check your connection and try again.';

  @override
  String toString() => message;
}