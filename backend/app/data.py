"""Market data providers.

Two providers share one interface:

* ``YahooProvider`` pulls real OHLC bars through ``yfinance``.
* ``DemoProvider`` generates a deterministic random walk, so the app works
  offline and in tests.

``get_provider()`` picks one from the ``DATA_SOURCE`` env var
(``yahoo`` | ``demo``; default ``yahoo``).
"""

from __future__ import annotations

import hashlib
import math
import os
import random
import time
from dataclasses import asdict, dataclass
from datetime import datetime, timedelta, timezone
from typing import Protocol

# Ranges the API accepts, mapped to (yfinance period, bar interval).
RANGES: dict[str, tuple[str, str]] = {
    "1D": ("1d", "5m"),
    "5D": ("5d", "30m"),
    "1M": ("1mo", "1d"),
    "3M": ("3mo", "1d"),
    "6M": ("6mo", "1d"),
    "1Y": ("1y", "1d"),
    "5Y": ("5y", "1wk"),
}

DEFAULT_WATCHLIST = ["AAPL", "MSFT", "NVDA", "AMZN", "GOOGL", "META", "TSLA", "SPY"]


@dataclass
class Candle:
    t: int  # bar open time, unix epoch milliseconds (UTC)
    o: float
    h: float
    l: float  # noqa: E741
    c: float
    v: int

    def to_dict(self) -> dict:
        return asdict(self)


class DataError(Exception):
    """The provider could not return data for the request."""


class Provider(Protocol):
    name: str

    def candles(self, symbol: str, range_: str) -> list[Candle]: ...


class YahooProvider:
    name = "yahoo"

    def __init__(self, ttl_seconds: int = 60) -> None:
        import yfinance  # imported lazily so demo mode needs no network deps

        self._yf = yfinance
        self._ttl = ttl_seconds
        self._cache: dict[tuple[str, str], tuple[float, list[Candle]]] = {}

    def candles(self, symbol: str, range_: str) -> list[Candle]:
        key = (symbol, range_)
        hit = self._cache.get(key)
        if hit and time.monotonic() - hit[0] < self._ttl:
            return hit[1]

        period, interval = RANGES[range_]
        try:
            df = self._yf.Ticker(symbol).history(
                period=period, interval=interval, auto_adjust=False
            )
        except Exception as exc:  # yfinance raises many exception types
            raise DataError(f"Yahoo request failed for {symbol}: {exc}") from exc
        if df is None or df.empty:
            raise DataError(f"No data for {symbol}")

        intraday = interval.endswith("m")
        out = [
            Candle(
                t=_bar_time(ts, intraday),
                o=round(float(row["Open"]), 4),
                h=round(float(row["High"]), 4),
                l=round(float(row["Low"]), 4),
                c=round(float(row["Close"]), 4),
                v=int(row["Volume"]) if not math.isnan(row["Volume"]) else 0,
            )
            for ts, row in df.iterrows()
            if not math.isnan(row["Close"])
        ]
        self._cache[key] = (time.monotonic(), out)
        return out


def _bar_time(ts, intraday: bool) -> int:
    """Epoch ms for a bar.

    Intraday bars keep their real instant. Daily/weekly bars are stamped at
    UTC midnight of the exchange-local trading date, so clients format them
    in UTC and show the right day in any time zone (Yahoo stamps them at
    midnight New York time, which is the previous evening further west).
    """
    if intraday:
        return int(ts.timestamp() * 1000)
    d = ts.date()
    return int(datetime(d.year, d.month, d.day, tzinfo=timezone.utc).timestamp() * 1000)


class DemoProvider:
    """Deterministic synthetic OHLC data: same symbol -> same series."""

    name = "demo"

    _STEP = {"5m": timedelta(minutes=5), "30m": timedelta(minutes=30),
             "1d": timedelta(days=1), "1wk": timedelta(weeks=1)}
    _COUNT = {"1D": 78, "5D": 65, "1M": 21, "3M": 63, "6M": 126, "1Y": 252, "5Y": 260}

    def candles(self, symbol: str, range_: str) -> list[Candle]:
        _, interval = RANGES[range_]
        step, count = self._STEP[interval], self._COUNT[range_]
        seed = int(hashlib.sha256(f"{symbol}:{range_}".encode()).hexdigest()[:12], 16)
        rng = random.Random(seed)

        price = 50 + (seed % 450)
        vol = 0.004 if interval in ("5m", "30m") else 0.018
        end = datetime.now(timezone.utc).replace(second=0, microsecond=0)
        if interval not in ("5m", "30m"):
            end = end.replace(hour=0, minute=0)  # daily bars sit on UTC midnight
        start = end - step * count

        out: list[Candle] = []
        for i in range(count):
            o = price
            c = max(1.0, o * (1 + rng.gauss(0.0004, vol)))
            h = max(o, c) * (1 + abs(rng.gauss(0, vol / 2)))
            l = min(o, c) * (1 - abs(rng.gauss(0, vol / 2)))  # noqa: E741
            out.append(Candle(
                t=int((start + step * i).timestamp() * 1000),
                o=round(o, 2), h=round(h, 2), l=round(l, 2), c=round(c, 2),
                v=int(rng.uniform(2e6, 4e7)),
            ))
            price = c
        return out


def get_provider() -> Provider:
    source = os.environ.get("DATA_SOURCE", "yahoo").lower()
    if source == "demo":
        return DemoProvider()
    if source == "yahoo":
        return YahooProvider()
    raise ValueError(f"Unknown DATA_SOURCE {source!r}; use 'yahoo' or 'demo'")
