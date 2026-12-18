import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api.dart';
import '../candle_chart.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Chart, OHLC readout and recent-bars table for one symbol.
class DetailPanel extends StatefulWidget {
  const DetailPanel({super.key, required this.api, required this.symbol});

  final StockApi api;
  final String symbol;

  @override
  State<DetailPanel> createState() => _DetailPanelState();
}

class _DetailPanelState extends State<DetailPanel> {
  String _range = '6M';
  late Future<OhlcSeries> _future;
  Candle? _inspected;

  @override
  void initState() {
    super.initState();
    _future = widget.api.ohlc(widget.symbol, _range);
  }

  void _load() {
    setState(() {
      _inspected = null;
      _future = widget.api.ohlc(widget.symbol, _range);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<OhlcSeries>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorView(message: '${snap.error}', onRetry: _load);
        }
        final series = snap.data;
        final loading = snap.connectionState != ConnectionState.done;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (series != null && series.candles.isNotEmpty)
                _Header(series: series, inspected: _inspected),
              const SizedBox(height: 10),
              _RangeBar(
                selected: _range,
                onChanged: (r) {
                  _range = r;
                  _load();
                },
              ),
              const SizedBox(height: 8),
              Expanded(
                flex: 3,
                child: loading || series == null
                    ? const Center(child: CircularProgressIndicator())
                    : series.candles.isEmpty
                    ? const Center(child: Text('No data'))
                    : CandleChart(
                        candles: series.candles,
                        intraday: series.isIntraday,
                        onInspect: (c) => setState(() => _inspected = c),
                      ),
              ),
              const SizedBox(height: 12),
              if (!loading && series != null && series.candles.isNotEmpty)
                Expanded(flex: 2, child: _OhlcTable(series: series)),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.series, this.inspected});

  final OhlcSeries series;
  final Candle? inspected;

  @override
  Widget build(BuildContext context) {
    final candles = series.candles;
    final last = candles.last;
    final first = candles.first;
    final rangeChange = last.close - first.open;
    final rangePct = rangeChange / first.open * 100;
    final bar = inspected ?? last;
    final dateFmt = series.isIntraday
        ? DateFormat('EEE MMM d, HH:mm')
        : DateFormat('EEE MMM d, y');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Text(
              series.symbol,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            Text(
              fmtPrice(last.close),
              style: const TextStyle(fontSize: 22).merge(tabular),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                '${fmtSigned(rangeChange)} (${fmtPct(rangePct)}) ${series.range}',
                style: TextStyle(
                  color: AppColors.forChange(rangeChange),
                  fontSize: 13,
                ).merge(tabular),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                series.source.toUpperCase(),
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 10,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            Text(
              dateFmt.format(bar.time),
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
            _kv('O', fmtPrice(bar.open), bar),
            _kv('H', fmtPrice(bar.high), bar),
            _kv('L', fmtPrice(bar.low), bar),
            _kv('C', fmtPrice(bar.close), bar),
            _kv('V', fmtVolume(bar.volume), bar),
          ],
        ),
      ],
    );
  }

  Widget _kv(String k, String v, Candle bar) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$k ',
          style: const TextStyle(color: AppColors.textMuted),
        ),
        TextSpan(
          text: v,
          style: TextStyle(color: bar.isUp ? AppColors.up : AppColors.down),
        ),
      ],
    ),
    style: const TextStyle(fontSize: 12).merge(tabular),
  );
}

class _RangeBar extends StatelessWidget {
  const _RangeBar({required this.selected, required this.onChanged});

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      children: [
        for (final r in ranges)
          TextButton(
            onPressed: r == selected ? null : () => onChanged(r),
            style: TextButton.styleFrom(
              minimumSize: const Size(40, 30),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              backgroundColor: r == selected
                  ? AppColors.surface
                  : Colors.transparent,
              disabledForegroundColor: AppColors.accent,
              foregroundColor: AppColors.textMuted,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
                side: BorderSide(
                  color: r == selected ? AppColors.border : Colors.transparent,
                ),
              ),
            ),
            child: Text(r, style: const TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}

/// Newest bars first.
class _OhlcTable extends StatelessWidget {
  const _OhlcTable({required this.series});

  final OhlcSeries series;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, box) => _table(box.maxWidth >= 520));

  /// [full] adds the CHG % and VOLUME columns, which don't fit on phones.
  Widget _table(bool full) {
    final rows = series.candles.reversed.toList();
    final dateFmt = series.isIntraday
        ? DateFormat('MM/dd HH:mm')
        : DateFormat('yyyy-MM-dd');
    const head = TextStyle(
      color: AppColors.textMuted,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.8,
    );

    Widget row(List<Widget> cells) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(flex: 3, child: cells[0]),
          for (final c in cells.skip(1))
            Expanded(
              flex: 2,
              child: Align(alignment: Alignment.centerRight, child: c),
            ),
          const SizedBox(width: 8),
        ],
      ),
    );

    return Column(
      children: [
        row([
          Text('DATE', style: head),
          Text('OPEN', style: head),
          Text('HIGH', style: head),
          Text('LOW', style: head),
          Text('CLOSE', style: head),
          if (full) ...[
            Text('CHG %', style: head),
            Text('VOLUME', style: head),
          ],
        ]),
        const Divider(height: 1, color: AppColors.border),
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final c = rows[i];
              final prev = i + 1 < rows.length ? rows[i + 1].close : c.open;
              final pct = (c.close - prev) / prev * 100;
              const cell = TextStyle(fontSize: 12);
              final s = cell.merge(tabular);
              return row([
                Text(
                  dateFmt.format(c.time),
                  style: s.copyWith(color: AppColors.textMuted),
                ),
                Text(fmtPrice(c.open), style: s),
                Text(fmtPrice(c.high), style: s),
                Text(fmtPrice(c.low), style: s),
                Text(
                  fmtPrice(c.close),
                  style: s.copyWith(
                    color: c.isUp ? AppColors.up : AppColors.down,
                  ),
                ),
                if (full) ...[
                  Text(
                    fmtPct(pct),
                    style: s.copyWith(color: AppColors.forChange(pct)),
                  ),
                  Text(
                    fmtVolume(c.volume),
                    style: s.copyWith(color: AppColors.textMuted),
                  ),
                ],
              ]);
            },
          ),
        ),
      ],
    );
  }
}
