import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class WatchlistPanel extends StatefulWidget {
  const WatchlistPanel({
    super.key,
    required this.api,
    required this.onSelect,
    this.onLoaded,
    this.selected,
  });

  final StockApi api;
  final String? selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<List<String>>? onLoaded;

  @override
  State<WatchlistPanel> createState() => _WatchlistPanelState();
}

class _WatchlistPanelState extends State<WatchlistPanel> {
  late Future<List<Quote>> _future;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
    // Backend caches for 60s, so polling faster gains nothing.
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _load());
  }

  Future<List<Quote>> _fetch() {
    final f = widget.api.watchlist();
    f.then((qs) {
      if (mounted) widget.onLoaded?.call(qs.map((q) => q.symbol).toList());
    }, onError: (_) {});
    return f;
  }

  void _load() => setState(() => _future = _fetch());

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Quote>>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorView(message: '${snap.error}', onRetry: _load);
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final quotes = snap.data!;
        return RefreshIndicator(
          onRefresh: () async {
            _load();
            await _future;
          },
          child: ListView.separated(
            itemCount: quotes.length,
            separatorBuilder: (_, _) =>
                const Divider(height: 1, color: AppColors.border),
            itemBuilder: (context, i) => _Row(
              quote: quotes[i],
              selected: quotes[i].symbol == widget.selected,
              onTap: () => widget.onSelect(quotes[i].symbol),
            ),
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.quote,
    required this.selected,
    required this.onTap,
  });

  final Quote quote;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.forChange(quote.change);
    final b = quote.bar;
    return Material(
      color: selected ? AppColors.surface : Colors.black,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quote.symbol,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'O ${fmtPrice(b.open)}  H ${fmtPrice(b.high)}  L ${fmtPrice(b.low)}',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ).merge(tabular),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    fmtPrice(quote.last),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ).merge(tabular),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    fmtPct(quote.changePct),
                    style: TextStyle(color: color, fontSize: 12).merge(tabular),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
