import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiResponse {
  final dynamic data;
  final int statusCode;
  const ApiResponse({required this.data, required this.statusCode});
}

class HttpJsonAdapter {
  final ApiClient _owner;
  HttpJsonAdapter(this._owner);

  Uri _buildUri(String path, [Map<String, dynamic>? queryParameters]) {
    final base = _owner.baseUrl.replaceAll(RegExp(r'/$'), '');
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$base$cleanPath');
    if (queryParameters == null || queryParameters.isEmpty) return uri;
    final qp = <String, String>{};
    queryParameters.forEach((k, v) {
      if (v != null) qp[k] = v.toString();
    });
    return uri.replace(queryParameters: qp);
  }

  Map<String, String> _headers() {
    final h = <String, String>{'Content-Type': 'application/json'};
    if (_owner.token != null && _owner.token!.isNotEmpty) {
      h['Authorization'] = 'Bearer ${_owner.token}';
    }
    return h;
  }

  ApiResponse _parse(http.Response res) {
    final bodyStr = utf8.decode(res.bodyBytes);
    final decoded = bodyStr.isNotEmpty ? jsonDecode(bodyStr) : null;
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return ApiResponse(data: decoded, statusCode: res.statusCode);
    }
    String errMsg = '请求失败 (${res.statusCode})';
    if (decoded is Map && decoded['message'] != null) {
      final m = decoded['message'];
      errMsg = m is List ? m.join('；') : m.toString();
    }
    throw ApiException(errMsg, res.statusCode);
  }

  Future<ApiResponse> get(String path, {Map<String, dynamic>? queryParameters}) async {
    final res = await http
        .get(_buildUri(path, queryParameters), headers: _headers())
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }

  Future<ApiResponse> post(String path, {dynamic data}) async {
    final res = await http
        .post(_buildUri(path), headers: _headers(), body: jsonEncode(data ?? {}))
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }

  Future<ApiResponse> patch(String path, {dynamic data}) async {
    final res = await http
        .patch(_buildUri(path), headers: _headers(), body: jsonEncode(data ?? {}))
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }

  Future<ApiResponse> delete(String path) async {
    final res = await http
        .delete(_buildUri(path), headers: _headers())
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }
}

class ApiClient {
  late final HttpJsonAdapter dio;
  String _baseUrl = defaultBaseUrl();
  String? _token;

  static final ApiClient instance = ApiClient._internal();

  ApiClient._internal() {
    dio = HttpJsonAdapter(this);
  }

  static String defaultBaseUrl() {
    if (kIsWeb) {
      return 'http://localhost:3000/api';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://192.168.101.155:3000/api';
    }
    return 'http://localhost:3000/api';
  }

  String get baseUrl => _baseUrl;
  String? get token => _token;

  Future<void> init() async {}

  Future<void> setBaseUrl(String url) async {
    _baseUrl = url.trim().replaceAll(RegExp(r'/$'), '');
  }

  Future<void> setToken(String? token) async {
    _token = token;
  }

  static String extractError(Object error) {
    if (error is ApiException) {
      return error.message;
    }
    return '无法连接后端服务(${instance.baseUrl})，请确认服务端已启动或检查右上角服务器地址';
  }
}
