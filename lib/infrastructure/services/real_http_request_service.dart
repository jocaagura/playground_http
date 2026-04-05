import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:jocaagura_domain/jocaagura_domain.dart';

/// Real HTTP service using `dart:io`.
///
/// Intended for desktop/mobile/local execution.
/// This implementation is not for Flutter Web.
///
/// Example:
/// ```dart
/// final ServiceHttpRequest service = RealHttpRequestService();
/// ```
class RealHttpRequestService implements ServiceHttpRequest {
  /// Creates a real HTTP request service.
  const RealHttpRequestService({
    this.defaultTimeout = const Duration(seconds: 20),
  });

  /// Default timeout used when none is provided.
  final Duration defaultTimeout;

  @override
  Future<Map<String, dynamic>> get(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    return _send(
      method: 'GET',
      uri: uri,
      headers: headers,
      timeout: timeout,
      metadata: metadata,
    );
  }

  @override
  Future<Map<String, dynamic>> post(
    Uri uri, {
    Map<String, String>? headers,
    Map<String, dynamic>? body,
    Duration? timeout,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    return _send(
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
      timeout: timeout,
      metadata: metadata,
    );
  }

  @override
  Future<Map<String, dynamic>> put(
    Uri uri, {
    Map<String, String>? headers,
    Map<String, dynamic>? body,
    Duration? timeout,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    return _send(
      method: 'PUT',
      uri: uri,
      headers: headers,
      body: body,
      timeout: timeout,
      metadata: metadata,
    );
  }

  @override
  Future<Map<String, dynamic>> delete(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    return _send(
      method: 'DELETE',
      uri: uri,
      headers: headers,
      timeout: timeout,
      metadata: metadata,
    );
  }

  Future<Map<String, dynamic>> _send({
    required String method,
    required Uri uri,
    required Map<String, dynamic> metadata,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
    Duration? timeout,
  }) async {
    final HttpClient client = HttpClient();
    final Duration effectiveTimeout = timeout ?? defaultTimeout;
    final Map<String, String> effectiveHeaders = headers ?? <String, String>{};

    try {
      final HttpClientRequest request = await client
          .openUrl(method, uri)
          .timeout(effectiveTimeout);

      for (final MapEntry<String, String> entry in effectiveHeaders.entries) {
        request.headers.set(entry.key, entry.value);
      }

      if (body != null) {
        final bool hasContentType = effectiveHeaders.keys.any(
          (String key) =>
              key.toLowerCase() == HttpHeaders.contentTypeHeader.toLowerCase(),
        );

        if (!hasContentType) {
          request.headers.set(
            HttpHeaders.contentTypeHeader,
            ContentType.json.mimeType,
          );
        }

        final String encodedBody = jsonEncode(body);
        request.write(encodedBody);
      }

      final HttpClientResponse response = await request.close().timeout(
        effectiveTimeout,
      );

      final String rawBody = await response.transform(utf8.decoder).join();

      final Map<String, dynamic> responseHeaders = <String, dynamic>{};
      response.headers.forEach((String name, List<String> values) {
        responseHeaders[name] = values.length == 1 ? values.first : values;
      });

      return <String, dynamic>{
        'ok': response.statusCode >= 200 && response.statusCode < 300,
        'method': method,
        'uri': uri.toString(),
        'statusCode': response.statusCode,
        'reasonPhrase': response.reasonPhrase,
        'requestHeaders': effectiveHeaders,
        'requestBody': body,
        'responseHeaders': responseHeaders,
        'rawBody': rawBody,
        'body': _tryDecodeJson(rawBody),
        'metadata': <String, dynamic>{
          ...metadata,
          'transport': 'dart:io',
          'receivedAt': DateTime.now().toIso8601String(),
        },
      };
    } on TimeoutException catch (error) {
      throw HttpException('Request timeout: $error', uri: uri);
    } on SocketException catch (error) {
      throw HttpException('Network error: $error', uri: uri);
    } finally {
      client.close(force: true);
    }
  }

  Object? _tryDecodeJson(String rawBody) {
    if (rawBody.trim().isEmpty) {
      return null;
    }

    try {
      return jsonDecode(rawBody);
    } catch (_) {
      return rawBody;
    }
  }
}
