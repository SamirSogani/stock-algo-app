# stock-algo-app

Flutter client (black theme, OHLC candlestick charts) backed by a Python
FastAPI service.

```
backend/    FastAPI service: /api/watchlist, /api/ohlc/{symbol}, ...
frontend/   Flutter app: watchlist, candlestick + volume chart, OHLC table
```

## Backend

```bash
cd backend
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt -r requirements-dev.txt
.venv/bin/uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

| Env var       | Default                              | Purpose                                   |
|---------------|--------------------------------------|-------------------------------------------|
| `DATA_SOURCE` | `yahoo`                              | `yahoo` (live, via yfinance) or `demo` (offline synthetic data) |
| `WATCHLIST`   | `AAPL,MSFT,NVDA,AMZN,GOOGL,META,TSLA,SPY` | Comma-separated symbols                 |
| `CORS_ORIGINS`| `*`                                  | Allowed origins for Flutter web           |

Endpoints (interactive docs at http://localhost:8000/docs):

- `GET /api/health`: status and active data source
- `GET /api/watchlist`: latest bar plus day change for each watchlist symbol
- `GET /api/quote/{symbol}`: same, for one symbol
- `GET /api/ohlc/{symbol}?range=6M`: candles; range is one of `1D 5D 1M 3M 6M 1Y 5Y`

Candle JSON: `{"t": epoch_ms, "o", "h", "l", "c", "v"}`. Daily and weekly
bars are stamped at UTC midnight of the trading date; intraday bars carry
their real time.

Tests: `.venv/bin/python -m pytest`

## Frontend

```bash
cd frontend
flutter pub get
flutter run -d linux            # or chrome, or an emulator/device
```

The API URL defaults to `http://localhost:8000`. Override it with:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000   # Android emulator
flutter run --dart-define=API_BASE_URL=http://<your-lan-ip>:8000   # physical phone
```

Widths of 900 px or more show the watchlist and chart side by side. Narrower
screens push the chart on tap. Hover (desktop) or drag (touch) over the chart
to inspect a bar's OHLC.

Tests: `flutter analyze && flutter test`
