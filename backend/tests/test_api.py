import pytest
from fastapi.testclient import TestClient

from app import main
from app.data import DemoProvider


@pytest.fixture
def client():
    main.app.dependency_overrides[main.provider] = DemoProvider
    yield TestClient(main.app)
    main.app.dependency_overrides.clear()


def test_health(client):
    assert client.get("/api/health").json() == {"status": "ok", "source": "demo"}


def test_ohlc_shape_and_invariants(client):
    body = client.get("/api/ohlc/aapl?range=3M").json()
    assert body["symbol"] == "AAPL" and body["interval"] == "1d"
    candles = body["candles"]
    assert len(candles) == 63
    for c in candles:
        assert c["l"] <= min(c["o"], c["c"]) <= max(c["o"], c["c"]) <= c["h"]
    times = [c["t"] for c in candles]
    assert times == sorted(times)


def test_demo_is_deterministic(client):
    a = client.get("/api/ohlc/MSFT?range=1M").json()["candles"]
    b = client.get("/api/ohlc/MSFT?range=1M").json()["candles"]
    assert [x["c"] for x in a] == [x["c"] for x in b]


def test_watchlist(client):
    body = client.get("/api/watchlist").json()
    assert len(body["items"]) == 8 and body["errors"] == []
    assert {"symbol", "last", "change", "change_pct", "bar"} <= body["items"][0].keys()


@pytest.mark.parametrize("url,status", [
    ("/api/ohlc/AAPL?range=2W", 400),
    ("/api/ohlc/bad%20sym", 400),
    ("/api/quote/TOOLONGSYMBOL12345", 400),
])
def test_validation(client, url, status):
    assert client.get(url).status_code == status


def test_daily_bars_keep_exchange_date():
    import pandas as pd
    from datetime import datetime, timezone
    from app.data import _bar_time

    ts = pd.Timestamp("2026-12-17 00:00", tz="America/New_York")
    as_utc = datetime.fromtimestamp(_bar_time(ts, intraday=False) / 1000, timezone.utc)
    assert as_utc.date().isoformat() == "2026-12-17" and as_utc.hour == 0
    # Intraday bars keep the real instant.
    assert _bar_time(ts, intraday=True) == int(ts.timestamp() * 1000)
