import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Override at build/run time:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
/// (10.0.2.2 is the host machine from the Android emulator.)
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8000',
);

const List<String> ranges = ['1D', '5D', '1M', '3M', '6M', '1Y', '5Y'];

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class StockApi {
  StockApi({http.Client? client, this.baseUrl = apiBaseUrl})
    : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  Future<Map<String, dynamic>> _get(String path) async {
    final uri = Uri.parse('$baseUrl$path');
    final http.Response res;
    try {
      res = await _client.get(uri).timeout(const Duration(seconds: 20));
    } catch (e) {
      throw ApiException('Cannot reach backend at $baseUrl ($e)');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      throw ApiException(
        body['detail']?.toString() ?? 'HTTP ${res.statusCode}',
      );
    }
    return body;
  }

  Future<List<Quote>> watchlist() async {
    final body = await _get('/api/watchlist');
    return (body['items'] as List)
        .map((q) => Quote.fromJson(q as Map<String, dynamic>))
        .toList();
  }

  Future<Quote> quote(String symbol) async =>
      Quote.fromJson(await _get('/api/quote/${Uri.encodeComponent(symbol)}'));

  Future<OhlcSeries> ohlc(String symbol, String range) async =>
      OhlcSeries.fromJson(
        await _get('/api/ohlc/${Uri.encodeComponent(symbol)}?range=$range'),
      );
}
