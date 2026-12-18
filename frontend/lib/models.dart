/// One OHLC bar. `time` is the bar's open time.
class Candle {
  final DateTime time;
  final double open, high, low, close;
  final int volume;

  const Candle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
  });

  bool get isUp => close >= open;

  /// Daily/weekly bars arrive stamped at UTC midnight of the trading date;
  /// pass [utc] so they render as that date in every local time zone.
  factory Candle.fromJson(Map<String, dynamic> j, {bool utc = false}) => Candle(
    time: DateTime.fromMillisecondsSinceEpoch(
      (j['t'] as num).toInt(),
      isUtc: utc,
    ),
    open: (j['o'] as num).toDouble(),
    high: (j['h'] as num).toDouble(),
    low: (j['l'] as num).toDouble(),
    close: (j['c'] as num).toDouble(),
    volume: (j['v'] as num).toInt(),
  );
}

class Quote {
  final String symbol;
  final double last, change, changePct;
  final Candle bar;

  const Quote({
    required this.symbol,
    required this.last,
    required this.change,
    required this.changePct,
    required this.bar,
  });

  factory Quote.fromJson(Map<String, dynamic> j) => Quote(
    symbol: j['symbol'] as String,
    last: (j['last'] as num).toDouble(),
    change: (j['change'] as num).toDouble(),
    changePct: (j['change_pct'] as num).toDouble(),
    bar: Candle.fromJson(j['bar'] as Map<String, dynamic>, utc: true),
  );
}

class OhlcSeries {
  final String symbol, range, interval, source;
  final List<Candle> candles;

  const OhlcSeries({
    required this.symbol,
    required this.range,
    required this.interval,
    required this.source,
    required this.candles,
  });

  /// Intraday intervals end in "m" (5m, 30m); daily/weekly do not.
  bool get isIntraday => interval.endsWith('m');

  factory OhlcSeries.fromJson(Map<String, dynamic> j) {
    final interval = j['interval'] as String;
    final daily = !interval.endsWith('m');
    return OhlcSeries(
      symbol: j['symbol'] as String,
      range: j['range'] as String,
      interval: interval,
      source: j['source'] as String,
      candles: (j['candles'] as List)
          .map((c) => Candle.fromJson(c as Map<String, dynamic>, utc: daily))
          .toList(),
    );
  }
}
