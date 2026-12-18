import 'package:flutter/material.dart';

import 'api.dart';
import 'screens/detail.dart';
import 'screens/watchlist.dart';
import 'theme.dart';

void main() => runApp(StockApp(api: StockApi()));

class StockApp extends StatelessWidget {
  const StockApp({super.key, required this.api});

  final StockApi api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Stock OHLC',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: HomePage(api: api),
    );
  }
}

/// Wide screens: watchlist and chart side by side.
/// Narrow screens: watchlist, tap a row to push the chart.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.api});

  final StockApi api;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? _selected;

  static const double wideBreakpoint = 900;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= wideBreakpoint;
        final list = WatchlistPanel(
          api: widget.api,
          selected: wide ? _selected : null,
          onSelect: (s) {
            if (wide) {
              setState(() => _selected = s);
            } else {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: Text(s)),
                    body: DetailPanel(api: widget.api, symbol: s),
                  ),
                ),
              );
            }
          },
          onLoaded: (symbols) {
            if (wide && _selected == null && symbols.isNotEmpty) {
              setState(() => _selected = symbols.first);
            }
          },
        );

        if (!wide) {
          return Scaffold(
            appBar: AppBar(title: const Text('Watchlist')),
            body: list,
          );
        }
        return Scaffold(
          body: SafeArea(
            child: Row(
              children: [
                SizedBox(width: 300, child: list),
                const VerticalDivider(width: 1, color: AppColors.border),
                Expanded(
                  child: _selected == null
                      ? const SizedBox.shrink()
                      : DetailPanel(
                          key: ValueKey(_selected),
                          api: widget.api,
                          symbol: _selected!,
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
