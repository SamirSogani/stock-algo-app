"""FastAPI service exposing OHLC stock data to the Flutter client.

Run:  uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
"""

from __future__ import annotations

import os
import re

from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware

from .data import DEFAULT_WATCHLIST, RANGES, DataError, Provider, get_provider

SYMBOL_RE = re.compile(r"^[A-Z0-9.\-^=]{1,15}$")

app = FastAPI(title="Stock OHLC API", version="0.1.0")

# Flutter web runs on a random localhost port during development.
app.add_middleware(
    CORSMiddleware,
    allow_origins=os.environ.get("CORS_ORIGINS", "*").split(","),
    allow_methods=["GET"],
    allow_headers=["*"],
)

_provider: Provider | None = None


def provider() -> Provider:
    global _provider
    if _provider is None:
        _provider = get_provider()
    return _provider


def _symbol(symbol: str) -> str:
    s = symbol.upper()
    if not SYMBOL_RE.match(s):
        raise HTTPException(status_code=400, detail=f"Invalid symbol: {symbol}")
    return s


def _summary(symbol: str, p: Provider) -> dict:
    """Latest daily bar plus change vs. the previous close."""
    bars = p.candles(symbol, "5D" if p.name == "demo" else "1M")
    last = bars[-1]
    prev_close = bars[-2].c if len(bars) > 1 else last.o
    change = last.c - prev_close
    return {
        "symbol": symbol,
        "last": last.c,
        "change": round(change, 4),
        "change_pct": round(change / prev_close * 100, 4) if prev_close else 0.0,
        "bar": last.to_dict(),
    }


@app.get("/api/health")
def health(p: Provider = Depends(provider)) -> dict:
    return {"status": "ok", "source": p.name}


@app.get("/api/ranges")
def ranges() -> dict:
    return {"ranges": [{"id": k, "interval": v[1]} for k, v in RANGES.items()]}


@app.get("/api/watchlist")
def watchlist(p: Provider = Depends(provider)) -> dict:
    symbols = [s.strip().upper() for s in
               os.environ.get("WATCHLIST", ",".join(DEFAULT_WATCHLIST)).split(",") if s.strip()]
    items, errors = [], []
    for s in symbols:
        try:
            items.append(_summary(s, p))
        except DataError as exc:
            errors.append({"symbol": s, "error": str(exc)})
    return {"source": p.name, "items": items, "errors": errors}


@app.get("/api/quote/{symbol}")
def quote(symbol: str, p: Provider = Depends(provider)) -> dict:
    s = _symbol(symbol)
    try:
        return _summary(s, p)
    except DataError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


@app.get("/api/ohlc/{symbol}")
def ohlc(
    symbol: str,
    range: str = Query("6M", description=f"One of {', '.join(RANGES)}"),  # noqa: A002
    p: Provider = Depends(provider),
) -> dict:
    s = _symbol(symbol)
    r = range.upper()
    if r not in RANGES:
        raise HTTPException(status_code=400, detail=f"range must be one of {list(RANGES)}")
    try:
        bars = p.candles(s, r)
    except DataError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc
    return {
        "symbol": s,
        "range": r,
        "interval": RANGES[r][1],
        "source": p.name,
        "candles": [b.to_dict() for b in bars],
    }
