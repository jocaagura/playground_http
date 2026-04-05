import 'package:jocaagura_domain/jocaagura_domain.dart';

/// Default implementation of [GatewayHttpRequest] that delegates to a
/// low-level [ServiceHttpRequest] and uses an [ErrorMapper] to produce
/// domain-level [ErrorItem] instances.
///
/// Responsibilities:
/// - Invoke [ServiceHttpRequest] for each HTTP method.
/// - Map transport errors (timeouts, sockets, etc.) through
///   [ErrorMapper.fromException].
/// - Inspect successful payloads through [ErrorMapper.fromPayload] to detect
///   business-level failures.
///
/// This gateway never throws. All failures are returned as:
/// `Either.left(ErrorItem)`.
class MyGatewayHttpImpl implements GatewayHttpRequest {
  /// Creates a new [MyGatewayHttpImpl] instance.
  ///
  /// - [service]: low-level HTTP service used for transport.
  /// - [errorMapper]: maps exceptions and payload-level failures to [ErrorItem].
  /// - [location]: diagnostic location tag added to mapped errors.
  const MyGatewayHttpImpl({
    required ServiceHttpRequest service,
    ErrorMapper? errorMapper,
    this.location = 'MyGatewayHttpImpl',
  }) : _service = service,
       _errorMapper = errorMapper ?? const DefaultErrorMapper();

  final ServiceHttpRequest _service;
  final ErrorMapper _errorMapper;
  final String location;

  @override
  Future<Either<ErrorItem, Map<String, dynamic>>> get(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
    Duration? timeout,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    return _wrap(
      methodLabel: 'GET',
      uri: uri,
      invoke: () => _service.get(
        uri,
        headers: headers.isEmpty ? null : headers,
        timeout: timeout,
        metadata: metadata,
      ),
    );
  }

  @override
  Future<Either<ErrorItem, Map<String, dynamic>>> post(
    Uri uri, {
    Map<String, String>? headers,
    Map<String, dynamic> body = const <String, dynamic>{},
    Duration? timeout,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    return _wrap(
      methodLabel: 'POST',
      uri: uri,
      invoke: () => _service.post(
        uri,
        headers: headers,
        body: body.isEmpty ? null : body,
        timeout: timeout,
        metadata: metadata,
      ),
    );
  }

  @override
  Future<Either<ErrorItem, Map<String, dynamic>>> put(
    Uri uri, {
    Map<String, String>? headers,
    Map<String, dynamic> body = const <String, dynamic>{},
    Duration? timeout,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    return _wrap(
      methodLabel: 'PUT',
      uri: uri,
      invoke: () => _service.put(
        uri,
        headers: headers,
        body: body.isEmpty ? null : body,
        timeout: timeout,
        metadata: metadata,
      ),
    );
  }

  @override
  Future<Either<ErrorItem, Map<String, dynamic>>> delete(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    return _wrap(
      methodLabel: 'DELETE',
      uri: uri,
      invoke: () => _service.delete(
        uri,
        headers: headers,
        timeout: timeout,
        metadata: metadata,
      ),
    );
  }

  Future<Either<ErrorItem, Map<String, dynamic>>> _wrap({
    required String methodLabel,
    required Uri uri,
    required Future<Map<String, dynamic>> Function() invoke,
  }) async {
    try {
      final Map<String, dynamic> payload = await invoke();

      final ErrorItem? businessError = _errorMapper.fromPayload(
        payload,
        location: _buildLocation(methodLabel, uri),
      );
      if (businessError != null) {
        return Left<ErrorItem, Map<String, dynamic>>(businessError);
      }

      return Right<ErrorItem, Map<String, dynamic>>(payload);
    } catch (error, stackTrace) {
      final ErrorItem mapped = _errorMapper.fromException(
        error,
        stackTrace,
        location: _buildLocation(methodLabel, uri),
      );
      return Left<ErrorItem, Map<String, dynamic>>(mapped);
    }
  }

  String _buildLocation(String methodLabel, Uri uri) {
    return '$location.$methodLabel($uri)';
  }
}
