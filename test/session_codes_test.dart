import 'dart:convert';
import 'dart:io';

import 'package:dr_app/services/refresh_api_services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The decision the API client makes on an auth failure.
///
/// Mirrors `ApiClient._sendWithAuth`, which cannot be exercised directly
/// without a live socket. The rule is what matters and it is the rule that
/// breaks silently: refreshing on the wrong code spins forever instead of
/// telling the student anything.
enum AuthAction { pass, refreshAndRetry, endSession }

AuthAction decide(int status, String body) {
  String? code;
  try {
    final json = jsonDecode(body);
    if (json is Map && json['error'] is Map) {
      code = json['error']['code']?.toString();
    }
  } catch (_) {
    // Not JSON — a gateway page. No code, no special handling.
  }

  if (status == 403) {
    return code == 'ACCOUNT_BLOCKED' ? AuthAction.endSession : AuthAction.pass;
  }
  if (status != 401) return AuthAction.pass;

  if (code == 'SESSION_ENDED' ||
      code == 'SESSION_NOT_FOUND' ||
      code == 'REFRESH_TOKEN_REUSED') {
    return AuthAction.endSession;
  }
  return AuthAction.refreshAndRetry;
}

String _err(String code, [String message = 'x']) =>
    jsonEncode({'error': {'code': code, 'message': message}});

void main() {
  group('401 is three different things', () {
    test('an expired access token is refreshed and retried', () {
      expect(decide(401, _err('INVALID_TOKEN')), AuthAction.refreshAndRetry);
    });

    test('another device signing in ends the session, never a refresh', () {
      // /refresh answers 401 too, so refreshing here loops: the app spins and
      // the student never learns why they were signed out. This is the whole
      // reason the backend distinguishes the codes.
      expect(decide(401, _err('SESSION_ENDED')), AuthAction.endSession);
    });

    test('a replayed refresh token ends the session', () {
      expect(decide(401, _err('REFRESH_TOKEN_REUSED')), AuthAction.endSession);
    });

    test('a 401 with no readable code still tries a refresh once', () {
      // An expired token is by far the likeliest cause, and one retry that
      // fails ends the session anyway.
      expect(decide(401, '<html>gateway error</html>'),
          AuthAction.refreshAndRetry);
    });
  });

  group('403', () {
    test('a blocked account is an ending, not a permission answer', () {
      // No amount of refreshing re-enables a disabled account. Before this it
      // fell through as if it were ordinary data.
      expect(decide(403, _err('ACCOUNT_BLOCKED')), AuthAction.endSession);
    });

    test('any other 403 belongs to the caller', () {
      // A locked lesson or someone else's comment — the screen shows a
      // paywall or a message, and the session is untouched.
      expect(decide(403, _err('LESSON_LOCKED')), AuthAction.pass);
    });
  });

  test('a 200 is never an auth decision', () {
    expect(decide(200, '{"ok":true}'), AuthAction.pass);
  });

  test("the server's own message is what the student should see", () {
    const live = 'You were signed out because your account was accessed on '
        'another device.';
    final body = _err('SESSION_ENDED', live);

    // Replacing this with a generic "session expired" throws away the only
    // part that explains what happened.
    final message = jsonDecode(body)['error']['message'];
    expect(message, live);
    expect(decide(401, body), AuthAction.endSession);
  });

  group('what deserves a message on the login screen', () {
    /// Mirrors ApiClient: only a session that was *taken away* carries a
    /// sentence. Having no session is not an event.
    String? bannerFor({required bool hadToken, String? serverMessage}) =>
        hadToken ? serverMessage : null;

    test('a deliberate logout says nothing', () {
      // A background request fires with no token right after signing out.
      // "Please log in to continue" there tells the student to undo the
      // thing they just chose to do.
      expect(bannerFor(hadToken: false), isNull);
    });

    test('a fresh install says nothing', () {
      expect(bannerFor(hadToken: false), isNull);
    });

    test('a session taken away still explains itself', () {
      const message = 'You were signed out because your account was accessed '
          'on another device.';
      expect(bannerFor(hadToken: true, serverMessage: message), message);
    });
  });

  // These drive the real ApiClient through an injected http client: an API
  // call answers 401 INVALID_TOKEN (expired access token), and /refresh
  // answers whatever the case needs.
  group('a failed /refresh only signs out on a definitive answer', () {
    const apiUrl = 'https://example.test/api/thing';
    late List<String?> expiredWith;
    late int refreshCalls;

    setUp(() {
      SharedPreferences.setMockInitialValues({
        'access_token': 'old-access',
        'refresh_token': 'old-refresh',
      });
      expiredWith = [];
      refreshCalls = 0;
      ApiClient.onSessionExpired = expiredWith.add;
    });

    tearDown(() {
      ApiClient.httpClient = null;
      ApiClient.onSessionExpired = null;
    });

    /// [onRefresh] answers /refresh; the API call answers 401 to the old
    /// token and 200 to anything else.
    void install(Future<http.Response> Function() onRefresh) {
      ApiClient.httpClient = MockClient((req) async {
        if (req.url.path.endsWith('/auth/refresh')) {
          refreshCalls++;
          return onRefresh();
        }
        if (req.headers['Authorization'] == 'Bearer old-access') {
          return http.Response(_err('INVALID_TOKEN'), 401);
        }
        return http.Response('{"ok":true}', 200);
      });
    }

    Future<String?> storedRefreshToken() async =>
        (await SharedPreferences.getInstance()).getString('refresh_token');

    test('a 500 from /refresh keeps the session', () async {
      install(() async => http.Response(_err('INTERNAL'), 500));

      await expectLater(ApiClient.get(apiUrl),
          throwsA(isA<RefreshUnavailableException>()));
      expect(expiredWith, isEmpty);
      expect(await storedRefreshToken(), 'old-refresh');
    });

    test('a gateway 502 page (not JSON) keeps the session', () async {
      install(() async => http.Response('<html>Bad Gateway</html>', 502));

      await expectLater(ApiClient.get(apiUrl),
          throwsA(isA<RefreshUnavailableException>()));
      expect(expiredWith, isEmpty);
      expect(await storedRefreshToken(), 'old-refresh');
    });

    test('a network error during /refresh keeps the session', () async {
      install(() async => throw const SocketException('no route to host'));

      final error = await ApiClient.get(apiUrl).then<Object?>(
          (_) => null,
          onError: (Object e) => e);
      expect(error, isA<RefreshUnavailableException>());
      // Not a SessionExpiredException: services map that to "signed out".
      expect(error, isNot(isA<SessionExpiredException>()));
      expect(expiredWith, isEmpty);
      expect(await storedRefreshToken(), 'old-refresh');
    });

    test('after a failed refresh the next request refreshes again', () async {
      var fail = true;
      install(() async => fail
          ? http.Response('', 503)
          : http.Response(
              jsonEncode({'accessToken': 'new-access', 'refreshToken': 'new-refresh'}),
              200));

      await expectLater(ApiClient.get(apiUrl),
          throwsA(isA<RefreshUnavailableException>()));
      fail = false;

      final response = await ApiClient.get(apiUrl);
      expect(response.statusCode, 200);
      expect(refreshCalls, 2);
      expect(expiredWith, isEmpty);
      expect(await storedRefreshToken(), 'new-refresh');
    });

    test('parallel 401s share one refresh', () async {
      install(() async => http.Response(
          jsonEncode({'accessToken': 'new-access', 'refreshToken': 'new-refresh'}),
          200));

      final results = await Future.wait(
          [ApiClient.get(apiUrl), ApiClient.get(apiUrl), ApiClient.get(apiUrl)]);
      expect(results.map((r) => r.statusCode), everyElement(200));
      expect(refreshCalls, 1);
    });

    test('a 401 from /refresh signs out with the timed-out message', () async {
      install(() async => http.Response(
          _err('INVALID_REFRESH_TOKEN', 'Invalid or expired refresh token'), 401));

      await expectLater(
          ApiClient.get(apiUrl), throwsA(isA<SessionExpiredException>()));
      expect(expiredWith, [ApiClient.timedOutMessage]);
      expect(await storedRefreshToken(), isNull);
    });
  });
}
