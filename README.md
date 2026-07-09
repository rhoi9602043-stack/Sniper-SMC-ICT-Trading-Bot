# Sniper SMC-AI Bridge — V1.04b

**Institutional-grade MQL5 Expert Advisor + Python News/Sentiment Bridge**  
Symbol-agnostic SMC/ICT architecture with VPIN toxicity filter, Hurst regime detection, OB Liquidity Decay (LD), Tick-Density Chrono-Expansion (TDCE), Adaptive Risk Pulse Engine (ARPE), and an AI-driven news Flash state machine.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                        PYTHON BRIDGE                                 │
│  news_to_mt5_bridge_V104.py                                          │
│                                                                      │
│  ┌──────────────┐   ┌───────────────┐   ┌─────────────────────────┐ │
│  │ ForexFactory │ → │ OpenRouter LLM│ → │ Bias: [-1.0, +1.0]      │ │
│  │ Scraper      │   │ Sentiment     │   │ VPIN & Hurst from ticks │ │
│  └──────────────┘   └───────────────┘   └────────────┬────────────┘ │
│                                                       │              │
│                ┌──────────────────────────────────────┘              │
│                ▼                                                      │
│  Writes via file I/O:           g_news_bias.txt (JSON)               │
│                                 news_signal.txt  (0/1)               │
│                                 tick_feed.txt    (price,volume)      │
└──────────────────────────────────────────────────────────────────────┘
                              │
                              ▼ MQL5\Files\ (sandboxed)
┌──────────────────────────────────────────────────────────────────────┐
│                         MQL5 EA                                       │
│  Sniper_SMC_EA_V1.04.mq5                                             │
│                                                                      │
│  ┌──────────────┐  ┌───────────────┐  ┌───────────────────────────┐ │
│  │ SMC Engine    │  │ VPIN + Hurst  │  │ Chrono-Switch (Killzones)│ │
│  │ (POI, FVG, OB,│  │ (tick-level)  │  │ London 08-10              │ │
│  │  MSS, Sweeps) │  │              │  │ NY     13-16              │ │
│  └───────┬────────┘  └──────┬────────┘  │ Asia   01-04              │ │
│         │                  │            └───────────────────────────┘ │
│         ▼                  ▼                                            │
│  ┌────────────────────────────────────────────────────────────────┐   │
│  │  State Machine: OUTSIDE_POI → INSIDE_POI → TRIGGERED           │   │
│  │  Entry triggered on CHoCH (Low-TF) within POI (High-TF)        │   │
│  │  News-Flash: PRE_EVENT → SPIKE → RETRACEMENT → entry           │   │
│  └────────────────────────────────────────────────────────────────┘   │
│                                                                      │
│  Outputs:  trade_history.csv  |  sniper_activity.log                   │
└──────────────────────────────────────────────────────────────────────┘
```

---

## File Structure

| File / Path | Role |
|---|---|
| `Sniper_SMC_EA_V1.04.mq5` | Main EA (2950+ lines). Compile → .ex5 @ 117,140 bytes. |
| `news_to_mt5_bridge_V104.py` | Python bridge (284 lines). Runs continuously, polls ForexFactory, calls OpenRouter for sentiment, writes control files every ~5s. |
| `Compile_Sniper_V104.bat` | One-click MetaEditor compile script. |
| `Run_Sniper_Bridge_V104.bat` | Launches the Python bridge from Sniper_Bot_Project. |
| `vpin_engine.py` | VPIN calculation (25 lines). Used by bridge. |
| `hurst_engine.py` | Hurst exponent via Variance-Ratio method (29 lines). Used by bridge. |
| `README.md` | This file. |

### File Exchange (MQL5\Files\)

| File | Direction | Format | Description |
|---|---|---|---|
| `tick_feed.txt` | EA → Bridge | `price,volume` | Every tick written by EA, read by bridge for VPIN+Hurst |
| `g_news_bias.txt` | Bridge → EA | JSON `{"bias":0.0,"vpin":0.5,"hurst":0.5}` | AI sentiment + VPIN/Hurst state |
| `news_signal.txt` | Bridge → EA | `"0"` or `"1"` | 1 = high-impact news active (block entries) |
| `trade_history.csv` | EA → File | CSV | All closed deals logged by EA |
| `sniper_activity.log` | EA + Bridge | Timestamped lines | State transitions, errors, trade opens/closes |

---

## SMC Entry Logic (EA)

The EA uses a 4-stage pipeline every tick:

### 1. Liquidity Detection (High TF)
- **Previous Daily** high/low
- **Previous Session** high/low (configurable start/end hours)
- **Equal Highs / Equal Lows** (within 2.0 pip tolerance, min 3 bars apart)

### 2. Liquidity Sweep + MSS
- Sweep detected when price pierces a liquidity level by 1.0–25.0 pips **and** has a rejection wick (wick ≥ 2.0 pips, wick/body ≥ 1.5, wick/range ≥ 0.45)
- Market Structure Shift (MSS): within 12 bars after sweep, a sharp displacement candle (body ≥ 1.15× avg range, body/range ≥ 0.60) closes beyond the nearest swing

### 3. POI Construction (Order Block / FVG)
After sweep → MSS is confirmed, the EA looks backward for:
- **Standard OB**: Last bearish (for buy) or bullish (for sell) candle before MSS
- **Breaker OB**: Opposite-side OB that has been broken
- **Rejection OB**: The sweep candle's own wick-based OB
- **FVG**: Gap between consecutive candle wicks (standard, inversion, or implied)

### 4. Entry on CHoCH (Low-TF M1)
- State `OUTSIDE_POI` → enters `INSIDE_POI` when price touches the zone
- State `INSIDE_POI` → triggers `TRIGGERED` on a CHoCH (Change of Character) on M1
- CHoCH = a break of the most recent swing on the low timeframe after POI contact

### Entry Rules (Production Parameters)
- Trend bias determined by EMA(50) on H4 + H1
- Lot size: dynamic via risk % + snowball growth + ARPE toxicity scalar
- ATR-based SL (1× ATR) and partial TP (50% at 2× ATR, rest at 1× trailing)
- VPIN gate: VPIN > 0.75 blocks entries; VPIN > 0.55 + normal spread → 0.25× lot
- Hurst regime: H < 0.45 (mean-reversion) or H > 0.55 (trending) adjusts TP/SL multiplier
- ARPE: spread > 2× average → lot × 0.25; spread > 3× average → skip trade entirely

---

## ICT Killzone Default Offsets (Broker Server Time)

| Killzone | Start | End | Inputs |
|---|---|---|---|
| London | 08:00 | 10:00 | `InpLondonKZStartHour=8`, `InpLondonKZEndHour=10` |
| New York | 13:00 | 16:00 | `InpNewYorkKZStartHour=13`, `InpNewYorkKZEndHour=16` |
| Asia | 01:00 | 04:00 | `InpAsianKZStartHour=1`, `InpAsianKZEndHour=4` |

- Uses `TimeCurrent()` — broker server time, **not** GMT/Local.
- Adjust if broker is at a different UTC offset.
- Tick-Density Gate (TDCE) disables ICT mode if current ticks/second < 50% of rolling average (filters low-activity periods).

---

## News Bias Logic (Bridge)

### Data Sources (in order of preference)
1. **ForexFactory.com** — scraped for USD high-impact events with current timestamps
2. **Fallback Calendar** — hardcoded weekday schedule for NFP, FOMC, CPI, ADP, etc.

### Sentiment Analysis
- Each new event title is sent to **OpenRouter (meta-llama/llama-3.1-70b-instruct)`
- Returns a float `[-1.0, +1.0]`: +1 = bullish USD (bearish XAUUSD), -1 = bearish USD (bullish XAUUSD)
- Bias is written as JSON to `g_news_bias.txt` with `{"bias": N, "vpin": N, "hurst": N}`
- When no event is detected, bias resets to 0.0

### News-Flash State Machine (EA-side)
- `|bias| ≥ 0.7` → **PRE_EVENT** (5-min pause on new entries)
- After pause → **SPIKE** (120s wait for volatility to settle)
- After spike → **RETRACEMENT** (waits for price to re-enter the active POI in the bias direction, then enters)
- If bias returns to 0.0 at any stage → aborts back to NORMAL

### Staleness Guard
- If `g_news_bias.txt` is older than 300s, the EA falls back to bias = 0.0

---

## Setup Instructions

### 1. Place EA in MT5
```
%APPDATA%\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\MQL5\Experts\
```
Compile in MetaEditor (or run `Compile_Sniper_V104.bat`).  
Expected EX5 size: **117,140 bytes** — 0 errors, 0 warnings.

### 2. API Keys (edit lines 8–10 of bridge)
```python
OPENROUTER_API_KEY = "sk-or-..."   # required for LLM sentiment
GEMINI_API_KEY     = "AQ...."       # optional, for weekly reports
```

### 3. Run the Bridge
```
Run_Sniper_Bridge_V104.bat
```
Or: `python news_to_mt5_bridge_V104.py`

### 4. Attach EA
- Drag onto any MT5 chart (symbol-agnostic)
- Enable AutoTrading (Alt+T)
- Verify `sniper_activity.log` appears in `MQL5\Files\`

### 5. Dependencies
```bash
pip install numpy   # for hurst_engine.py
```

---

## Compilation Target

| Property | Value |
|---|---|
| Compiler | MetaEditor 5.00 (build 4500+) |
| File | `Sniper_SMC_EA_V1.04.mq5` |
| EX5 size | 117,140 bytes |
| Errors | 0 |
| Warnings | 0 |
| Terminal hash | `D0E8209F77C8CF37AD8BF550E51FF075` |

---

## Log Sample (`sniper_activity.log`)

```
2026-07-09 10:00:00 | EA initialised — V1.04a
2026-07-09 10:01:00 | State: OUTSIDE_POI -> INSIDE_POI
2026-07-09 10:02:30 | NEWS-FLASH: Strong bias (-0.85) — PRE-EVENT (5min pause)
2026-07-09 10:07:30 | NEWS-FLASH: Pause ended — SPIKE wait (120s)
2026-07-09 10:09:30 | NEWS-FLASH: Spike settled — RETRACEMENT watch active
2026-07-09 10:15:00 | CHoCH triggered — executing entry
2026-07-09 10:17:30 | NEWS-FLASH ARPE: VPIN=0.72 sprd=2.3x — blocked
```

```
2026-07-09 10:00:00 | BRIDGE | EURUSD → bias=bearish score=-2 high_impact=False
2026-07-09 10:02:30 | BRIDGE | HIGH IMPACT event — blocking trades for 30 min
```

---

## Risk Disclaimer

This software is provided for educational and research purposes only. Trading financial markets carries significant risk. Past performance does not guarantee future results. Never trade with money you cannot afford to lose.