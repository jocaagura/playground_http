import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:jocaagura_domain/jocaagura_domain.dart';

import 'infrastructure/gateways/my_gateway_http_impl.dart';
import 'infrastructure/services/real_http_request_service.dart';

void main() {
  runApp(const HttpPlaygroundApp());
}

class HttpPlaygroundApp extends StatelessWidget {
  const HttpPlaygroundApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HTTP Playground',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blueGrey),
      home: const HttpPlaygroundPage(),
    );
  }
}

enum RequestMethodUi { get, post }

class RequestHistoryItem {
  const RequestHistoryItem({
    required this.requestKey,
    required this.method,
    required this.url,
    required this.headers,
    required this.bodyText,
    required this.createdAt,
    required this.responseRaw,
    required this.wasError,
  });

  final String requestKey;
  final RequestMethodUi method;
  final String url;
  final Map<String, String> headers;
  final String bodyText;
  final DateTime createdAt;
  final String responseRaw;
  final bool wasError;
}

class HttpPlaygroundPage extends StatefulWidget {
  const HttpPlaygroundPage({super.key});

  @override
  State<HttpPlaygroundPage> createState() => _HttpPlaygroundPageState();
}

class _HttpPlaygroundPageState extends State<HttpPlaygroundPage> {
  late final BlocHttpRequest _blocHttpRequest;
  StreamSubscription<Set<String>>? _activeSub;

  final TextEditingController _urlController = TextEditingController(
    text: 'http://localhost:8080/echo',
  );
  final TextEditingController _headersController = TextEditingController(
    text: '{\n  "Content-Type": "application/json"\n}',
  );
  final TextEditingController _bodyController = TextEditingController(
    text: '{\n  "hello": "world"\n}',
  );

  RequestMethodUi _selectedMethod = RequestMethodUi.post;
  Set<String> _activeRequests = <String>{};
  String _responseRaw = 'Sin respuesta aún';
  String _requestPreview = 'Sin solicitud ejecutada aún';
  final List<RequestHistoryItem> _history = <RequestHistoryItem>[];

  @override
  void initState() {
    super.initState();

    const ServiceHttpRequest service = RealHttpRequestService();

    const GatewayHttpRequest gateway = MyGatewayHttpImpl(
      service: service,
      errorMapper: DefaultHttpErrorMapper(),
    );

    const RepositoryHttpRequest repository = RepositoryHttpRequestImpl(gateway);

    const FacadeHttpRequestUsecases facade = FacadeHttpRequestUsecases(
      get: UsecaseHttpRequestGet(repository),
      post: UsecaseHttpRequestPost(repository),
      put: UsecaseHttpRequestPut(repository),
      delete: UsecaseHttpRequestDelete(repository),
      retry: UsecaseHttpRequestRetry(repository),
    );

    _blocHttpRequest = BlocHttpRequest(facade);

    _activeSub = _blocHttpRequest.stream.listen((Set<String> active) {
      setState(() {
        _activeRequests = active;
      });
    });
  }

  @override
  void dispose() {
    _activeSub?.cancel();
    _blocHttpRequest.dispose();
    _urlController.dispose();
    _headersController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _sendRequest() async {
    final String rawUrl = _urlController.text.trim();
    if (rawUrl.isEmpty) {
      _setResponseText('URL vacía');
      return;
    }

    final Uri? uri = Uri.tryParse(rawUrl);
    if (uri == null) {
      _setResponseText('URL inválida: $rawUrl');
      return;
    }

    final Map<String, String> headers = _parseHeaders();
    if (headers.containsKey('__error__')) {
      _setResponseText(headers['__error__'] ?? 'Headers inválidos');
      return;
    }

    Map<String, dynamic>? body;
    try {
      body = _parseBody();
    } catch (error) {
      _setResponseText('$error');
      return;
    }

    final String requestKey =
        'playground.${DateTime.now().microsecondsSinceEpoch}';

    setState(() {
      _requestPreview = _buildRequestPreview(
        requestKey: requestKey,
        method: _selectedMethod,
        url: rawUrl,
        headers: headers,
        bodyText: _bodyController.text,
      );
    });

    final Either<dynamic, dynamic> result = switch (_selectedMethod) {
      RequestMethodUi.get => await _blocHttpRequest.get(
        requestKey: requestKey,
        uri: uri,
        headers: headers,
        metadata: <String, dynamic>{
          'source': 'http_playground',
          'sentAt': DateTime.now().toIso8601String(),
        },
      ),
      RequestMethodUi.post => await _blocHttpRequest.post(
        requestKey: requestKey,
        uri: uri,
        headers: headers,
        body: body ?? <String, dynamic>{},
        metadata: <String, dynamic>{
          'source': 'http_playground',
          'sentAt': DateTime.now().toIso8601String(),
        },
      ),
    };

    final String responseText = result.fold(
      (dynamic error) => _formatError(error),
      (dynamic config) => _formatSuccess(config),
    );

    setState(() {
      _responseRaw = responseText;
      _history.insert(
        0,
        RequestHistoryItem(
          requestKey: requestKey,
          method: _selectedMethod,
          url: rawUrl,
          headers: headers,
          bodyText: _bodyController.text,
          createdAt: DateTime.now(),
          responseRaw: responseText,
          wasError: result.fold((dynamic _) => true, (dynamic _) => false),
        ),
      );
    });
  }

  Map<String, String> _parseHeaders() {
    final String raw = _headersController.text.trim();
    if (raw.isEmpty) {
      return <String, String>{};
    }

    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, String>{
          '__error__': 'Los headers deben ser un JSON object',
        };
      }

      final Map<String, String> result = <String, String>{};
      for (final MapEntry<String, dynamic> entry in decoded.entries) {
        result[entry.key] = '${entry.value}';
      }
      return result;
    } catch (error) {
      return <String, String>{'__error__': 'Headers inválidos: $error'};
    }
  }

  Map<String, dynamic>? _parseBody() {
    final String raw = _bodyController.text.trim();
    if (_selectedMethod == RequestMethodUi.get || raw.isEmpty) {
      return null;
    }

    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('El body debe ser un JSON object');
      }
      return decoded;
    } catch (error) {
      throw FormatException('Body inválido: $error');
    }
  }

  String _formatError(dynamic error) {
    if (error is ErrorItem) {
      return const JsonEncoder.withIndent('  ').convert(
        <String, dynamic>{'type': 'error', 'code': null}.map((
          String key,
          dynamic value,
        ) {
          switch (key) {
            case 'code':
              return MapEntry<String, dynamic>(key, error.code);
            default:
              return MapEntry<String, dynamic>(key, value);
          }
        })..addAll(<String, dynamic>{
          'title': error.title,
          'description': error.description,
          'meta': error.meta,
        }),
      );
    }

    return 'Error no tipado: $error';
  }

  String _formatSuccess(dynamic config) {
    if (config is ModelConfigHttpRequest) {
      return const JsonEncoder.withIndent('  ').convert(<String, dynamic>{
        'type': 'success',
        'method': config.method.name,
        'uri': config.uri.toString(),
        'requestHeaders': config.headers,
        'requestBody': config.body,
        'timeoutMs': config.timeout?.inMilliseconds,
        'metadata': config.metadata,
        'statusCode': config.metadata['statusCode'],
        'reasonPhrase': config.metadata['reasonPhrase'],
        'responseHeaders': config.metadata['responseHeaders'],
        'responseBody': config.metadata['body'],
        'responseRawBody': config.metadata['rawBody'],
      });
    }

    return 'Respuesta no tipada: $config';
  }

  String _buildRequestPreview({
    required String requestKey,
    required RequestMethodUi method,
    required String url,
    required Map<String, String> headers,
    required String bodyText,
  }) {
    return const JsonEncoder.withIndent('  ').convert(<String, dynamic>{
      'requestKey': requestKey,
      'method': method.name.toUpperCase(),
      'url': url,
      'headers': headers,
      'bodyText': method == RequestMethodUi.get ? '' : bodyText,
    });
  }

  void _loadHistoryItem(RequestHistoryItem item) {
    setState(() {
      _selectedMethod = item.method;
      _urlController.text = item.url;
      _headersController.text = const JsonEncoder.withIndent(
        '  ',
      ).convert(item.headers);
      _bodyController.text = item.bodyText;
      _responseRaw = item.responseRaw;
      _requestPreview = _buildRequestPreview(
        requestKey: item.requestKey,
        method: item.method,
        url: item.url,
        headers: item.headers,
        bodyText: item.bodyText,
      );
    });
  }

  void _setResponseText(String value) {
    setState(() {
      _responseRaw = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('HTTP Playground')),
      body: Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ListView(
                children: <Widget>[
                  DropdownButtonFormField<RequestMethodUi>(
                    initialValue: _selectedMethod,
                    decoration: const InputDecoration(
                      labelText: 'Method',
                      border: OutlineInputBorder(),
                    ),
                    items: RequestMethodUi.values
                        .map(
                          (RequestMethodUi item) =>
                              DropdownMenuItem<RequestMethodUi>(
                                value: item,
                                child: Text(item.name.toUpperCase()),
                              ),
                        )
                        .toList(),
                    onChanged: (RequestMethodUi? value) {
                      if (value == null) {
                        return;
                      }
                      setState(() {
                        _selectedMethod = value;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _urlController,
                    decoration: const InputDecoration(
                      labelText: 'URL',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _headersController,
                    minLines: 6,
                    maxLines: 10,
                    decoration: const InputDecoration(
                      labelText: 'Headers (JSON object)',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _bodyController,
                    minLines: 8,
                    maxLines: 14,
                    enabled: _selectedMethod == RequestMethodUi.post,
                    decoration: const InputDecoration(
                      labelText: 'Body (JSON)',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      FilledButton.icon(
                        onPressed: _sendRequest,
                        icon: const Icon(Icons.send),
                        label: const Text('Enviar'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _history.clear();
                          });
                        },
                        icon: const Icon(Icons.delete_sweep_outlined),
                        label: const Text('Limpiar historial'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text('Solicitudes activas'),
                          const SizedBox(height: 8),
                          SelectableText(
                            _activeRequests.isEmpty
                                ? 'Sin solicitudes activas'
                                : _activeRequests.join('\n'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text('Vista previa de la solicitud'),
                          const SizedBox(height: 8),
                          SelectableText(_requestPreview),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text('Respuesta raw'),
                          const SizedBox(height: 8),
                          SelectableText(_responseRaw),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(width: 1, color: Theme.of(context).dividerColor),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Historial',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _history.isEmpty
                        ? const Center(child: Text('Sin solicitudes previas'))
                        : ListView.separated(
                            itemCount: _history.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (BuildContext context, int index) {
                              final RequestHistoryItem item = _history[index];
                              return Card(
                                child: ListTile(
                                  title: Text(
                                    '${item.method.name.toUpperCase()} ${item.url}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    '${item.createdAt.toIso8601String()}\n${item.wasError ? 'Error' : 'OK'}',
                                  ),
                                  isThreeLine: true,
                                  trailing: IconButton(
                                    icon: const Icon(Icons.restore),
                                    onPressed: () => _loadHistoryItem(item),
                                  ),
                                  onTap: () => _loadHistoryItem(item),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
