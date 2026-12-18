import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:stock_app/api.dart';
import 'package:stock_app/candle_chart.dart';
import 'package:stock_app/main.dart';

Map<String, dynamic> _bar(int i, double base) => {
  't': DateTime(2026, 1, 1).add(Duration(days: i)).millisecondsSinceEpoch,
  'o': base + i,
  'h': base + i + 2,
  'l': base + i - 1,
  'c': base + i + (i.isEven ? 1 : -0.5),
  'v': 1000000 + i,
};

MockClient _fakeBackend() => MockClient((req) async {
  final path = req.url.path;
  if (path == '/api/watchlist') {
    return http.Response(
      jsonEncode({
        'source': 'demo',
        'errors': [],
        'items': [
          for (final s in ['AAPL', 'MSFT'])
            {
              'symbol': s,
              'last': 101.0,
              'change': 1.0,
              'change_pct': 1.0,
              'bar': _bar(0, 100),
            },
        ],
      }),
      200,
    );
  }
  if (path.startsWith('/api/ohlc/')) {
    final sym = path.split('/').last;
    return http.Response(
      jsonEncode({
        'symbol': sym,
        'range': req.url.queryParameters['range'],
        'interval': '1d',
        'source': 'demo',
        'candles': [for (var i = 0; i < 30; i++) _bar(i, 100)],
      }),
      200,
    );
  }
  return http.Response('{"detail":"not found"}', 404);
});

void main() {
  testWidgets('wide layout shows watchlist and chart with OHLC readout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(StockApp(api: StockApi(client: _fakeBackend())));
    await tester.pumpAndSettle();

    expect(find.text('MSFT'), findsOneWidget);
    expect(find.byType(CandleChart), findsOneWidget);
    expect(find.text('DATE'), findsOneWidget); // OHLC table header

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    final theme = Theme.of(tester.element(find.byType(Scaffold).first));
    expect(
      scaffold.backgroundColor ?? theme.scaffoldBackgroundColor,
      Colors.black,
    );

    // Switching range refetches and still renders.
    await tester.tap(find.text('1Y'));
    await tester.pumpAndSettle();
    expect(find.byType(CandleChart), findsOneWidget);
  });

  testWidgets('narrow layout pushes detail on tap', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(StockApp(api: StockApi(client: _fakeBackend())));
    await tester.pumpAndSettle();
    expect(find.byType(CandleChart), findsNothing);

    await tester.tap(find.text('AAPL'));
    await tester.pumpAndSettle();
    expect(find.byType(CandleChart), findsOneWidget);
  });

  testWidgets('shows error and retry when backend is down', (tester) async {
    final api = StockApi(
      client: MockClient((_) async => throw Exception('connection refused')),
    );
    await tester.pumpWidget(StockApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
  });
}
