// lib/services/selection_content_service.dart
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/constant/api_constant.dart';
import '../models/selection_content_model.dart';
import 'refresh_api_services.dart';

class SelectionContentResult {
  final bool isSuccess;
  final SelectionContentModel? content;

  /// The response exactly as it arrived, for writing to disk. The model has
  /// no toJson, and replaying the server's own bytes cannot drift from it.
  final String? rawJson;
  final String? errorMessage;
  final bool sessionExpired; // true when refresh also failed — caller should log out

  SelectionContentResult.success(this.content, {this.rawJson})
      : isSuccess = true,
        errorMessage = null,
        sessionExpired = false;

  SelectionContentResult.failure(this.errorMessage, {this.sessionExpired = false})
      : isSuccess = false,
        content = null,
        rawJson = null;
}

class SelectionContentService {
  static const String _baseUrl = ApiConstant.baseUrl;

  /// Goes through [ApiClient] like every other authenticated call. It used to
  /// run its own /auth/refresh, and at launch it raced the notification feed:
  /// both saw the expired access token, both sent the same refresh token, the
  /// server rotated on the first and treated the second as reuse — signing
  /// the student out. ApiClient shares one in-flight refresh between callers.
  Future<SelectionContentResult> fetchSelectionContent() async {
    final http.Response response;
    try {
      response = await ApiClient.get('$_baseUrl/users/me/selection/content');
    } on SessionExpiredException catch (e) {
      // No token, a dead session, a refused refresh, or a blocked account.
      // ApiClient has already cleared storage and notified the app.
      return SelectionContentResult.failure(e.message, sessionExpired: true);
    } on RefreshUnavailableException catch (e) {
      // Network trouble during refresh says nothing about the session: keep
      // the tokens and let the caller show its usual "try again" state.
      return SelectionContentResult.failure(e.message);
    } catch (_) {
      return SelectionContentResult.failure(
        'Could not reach the server. Check your connection and try again.',
      );
    }

    // Still 401 after ApiClient's refresh-and-retry: the session is over.
    if (response.statusCode == 401) {
      return SelectionContentResult.failure(
        'Your session has ended. Please sign in again.',
        sessionExpired: true,
      );
    }

    dynamic data;
    try {
      data = response.body.isNotEmpty ? jsonDecode(response.body) : {};
    } catch (_) {
      data = {};
    }

    if (response.statusCode == 200) {
      return SelectionContentResult.success(
        SelectionContentModel.fromJson(data),
        rawJson: response.body,
      );
    }

    final message = (data is Map && data['error'] is Map)
        ? (data['error']['message'] ?? 'Failed to load selected course content')
        : 'Failed to load selected course content';
    return SelectionContentResult.failure(message);
  }
}
