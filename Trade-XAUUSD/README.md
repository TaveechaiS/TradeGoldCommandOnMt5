# XAUUSD Hybrid EA v1.5 — IUX Standard Edition (User Manual)

A professional MT5 Expert Advisor for **XAUUSD on IUX Standard accounts**, built for small
balances ($50–$100) with capital preservation first. Three strategy modules — **Trend
Following**, **Range/Reversal**, **Asian-Range Breakout** — feed a confidence-scored
signal engine with a hybrid execution policy, automatic CSV journaling, signal
screenshots, and Monte Carlo stability analysis.

Written for beginner-to-intermediate MT5 users. Sections:
[1 Installation](#1-installation) · [2 Folder Structure](#2-folder-structure) ·
[3 Initial Setup](#3-initial-setup) · [4 Input Parameters](#4-input-parameters) ·
[5 Dashboard](#5-dashboard-explanation) · [6 Signal Interpretation](#6-signal-interpretation) ·
[7 Signal Mode](#7-signal-mode-workflow) · [8 Semi-Auto](#8-semi-auto-workflow) ·
[9 Full Auto](#9-full-auto-workflow) · [10 CSV Journal](#10-csv-journal-usage) ·
[11 Screenshots](#11-screenshot-usage) · [12 Optimization](#12-optimization-guide) ·
[13 Monte Carlo](#13-monte-carlo-guide) · [14 Recommended Settings](#14-recommended-settings) ·
[15 Troubleshooting](#15-troubleshooting) · [16 FAQ](#16-frequently-asked-questions) ·
[17 Roadmap](#17-future-upgrade-roadmap)

---

## 1. Installation

1. In MT5: **File → Open Data Folder**, then go to `MQL5\Experts\`.
2. Copy the entire **`XAUUSD_Hybrid_EA`** folder there — keep the subfolders intact,
   the includes use relative paths.
3. Open MetaEditor (**F4**), open
   `MQL5\Experts\XAUUSD_Hybrid_EA\XAUUSD_Hybrid_EA.mq5`, press **F7 (Compile)**.
   It must report *0 errors, 0 warnings*.
4. In MT5, open an **XAUUSD M5 chart** and drag the EA from the Navigator onto it.
5. On the *Common* tab tick **Allow Algo Trading**, and make sure the terminal's
   **Algo Trading** toolbar button is ON (needed even in Signal mode for the
   breakeven/trailing management and journaling).

## 2. Folder Structure

```
XAUUSD_Hybrid_EA/
├── XAUUSD_Hybrid_EA.mq5        main EA: event handlers, signal lifecycle, OnTester
├── Core/
│   ├── Defs.mqh                enums, signal struct, global state, confidence tiers
│   └── Inputs.mqh              every user-adjustable parameter
├── Indicators/Indicators.mqh   indicator handles + candle pattern helpers
├── Signals/
│   ├── Regime.mqh              trend/range detection, Asian range, ATR S/R zones
│   └── Signals.mqh             the three setup modules + confidence scoring
├── Risk/Risk.mqh               growth-model lots, daily protection, filters
├── Trade/TradeManager.mqh      execution, breakeven, fixed-point trailing
├── Analytics/
│   ├── Journal.mqh             signals.csv / trades.csv, MFE/MAE tracking
│   └── Screenshot.mqh          per-signal PNG capture
├── Optimization/MonteCarlo.mqh Monte Carlo simulation + report
├── Dashboard/Dashboard.mqh     scalable panel + Mode/Execute/Skip buttons
└── Utils/Draw.mqh              lines, arrows, zones, alerts & push notifications
```

Data the EA writes (under `MQL5\Files\`):

```
XAUUSD_Hybrid_EA/
├── signals.csv                 every qualified signal
├── trades.csv                  every completed trade
├── montecarlo_report.csv       last Monte Carlo simulation
├── mc_status.txt               one-line MC verdict (shown on the dashboard)
└── Screenshots/                one PNG per signal
```

## 3. Initial Setup

- **Push notifications:** Tools → Options → Notifications → enable, enter your
  **MetaQuotes ID** (from the MT5 mobile app: Settings → Chat and Messages).
- **Server time check:** the Asian session inputs are in *server* hours. Compare the
  Market Watch clock with your local time; IUX servers typically run GMT+2/+3, which
  puts the Asian session near the default 01:00–08:00. Adjust
  `InpAsiaStartHour`/`InpAsiaEndHour` if your check disagrees.
- **First attach:** the defaults are exactly the Signal-Only, 0.01-lot configuration
  for a $50–$100 account — you can run them unchanged. The dashboard appears top-left;
  give it one M5 bar to fill in all values.

## 4. Input Parameters

### EA Mode
| Input | Default | Meaning |
|---|---|---|
| `InpEAMode` | Signal Only | Signal Only / Semi-Auto / Full Auto. **The Strategy Tester always forces Full Auto.** |
| `InpMagic` | 260610 | Magic number for EA orders. |
| `InpComment` | XAU-Hybrid | Order comment. |

### Strategy modules
`InpEnableTrend` / `InpEnableRange` / `InpEnableBreakout` — toggle each module
independently (test modules in isolation during optimization).

### Trend settings
| Input | Default | Meaning |
|---|---|---|
| `InpADXTrendMin` | 25 | H1 ADX threshold separating trend from range. |
| `InpRSIBuyMin` / `InpRSISellMax` | 55 / 45 | H1 RSI gates for longs/shorts (also the breakout momentum filter on M15). |
| `InpPullbackATR` | 0.50 | Max distance (× ATR-M5) of the pullback from the M5 EMA20. |

### Range / reversal settings
| Input | Default | Meaning |
|---|---|---|
| `InpRSIOversold` / `InpRSIOverbought` | 30 / 70 | M5 RSI extremes required at the zones. |
| `InpRangeLookback` | 50 | M15 bars scanned for the swing high/low anchoring the S/R zones. |
| `InpZoneATRMult` | 0.50 | Zone thickness (× ATR-M15). |

### Breakout settings
| Input | Default | Meaning |
|---|---|---|
| `InpAsiaStartHour` / `InpAsiaEndHour` | 1 / 8 | Asian session window (server hours). |
| `InpBreakoutCutoffHour` | 16 | No new breakout signals after this hour. |
| `InpATRExpansion` | 1.20 | ATR(M15) must exceed 1.2 × its 20-bar average. |

### Filters
| Input | Default | Meaning |
|---|---|---|
| `InpMaxSpreadPoints` | 35 | Skip signals/execution above this spread (35 pts = $0.35). |
| `InpMinATRPoints` | 60 | ATR(M5) volatility floor — below it the market is too dead. |

### Risk / lot sizing
| Input | Default | Meaning |
|---|---|---|
| `InpUseGrowthModel` | true | <$100→0.01, $100–200→0.02, $200–300→0.03, $300–500→0.04, >$500→0.05. |
| `InpFixedLot` | 0.01 | Used when the growth model is off. |
| `InpMaxLot` | 0.05 | Hard cap. |
| `InpMaxDailyLossPct` | 5.0 | Daily-loss pause threshold (% of day-start balance, incl. floating). |
| `InpMaxConsecLosses` | 3 | Consecutive-loss pause (resets next day). |
| `InpMaxOpenTrades` | 1 | Max simultaneous XAUUSD positions (manual ones count). |

### Trade management
| Input | Default | Meaning |
|---|---|---|
| `InpATRSLMult` | 1.5 | SL distance = 1.5 × ATR(M15). |
| `InpFixedSLPoints` | 300 | Fallback SL; also the reference risk for unprotected manual trades. |
| `InpMinSLPoints` / `InpMaxSLPoints` | 150 / 600 | SL distance clamp. |
| `InpRRMode` | 1:2 | TP = SL distance × RR (1:1, 1:1.5, 1:2, 1:3). **Headline optimization input.** |
| `InpUseBreakeven` / `InpBreakevenRR` | true / 1.0 | SL → entry (+10 pt buffer) at +1R. |
| `InpUseTrailing` / `InpTrailingPoints` | true / 200 | Fixed-point trail, activates only once it locks profit. |
| `InpTrailingStepPoints` | 20 | Minimum improvement before the SL actually moves. |
| `InpManageManualTrades` | true | Apply BE/trailing to your manual XAUUSD trades too. |

### Signals & alerts
| Input | Default | Meaning |
|---|---|---|
| `InpSignalExpiryBars` | 3 | Proposal dies after 3 M5 bars (15 min) if not taken. |
| `InpSignalCooldownBars` | 6 | 30-minute quiet period after each signal. |
| `InpPopupAlert` / `InpPushNotification` | true / true | Popup window / push to your phone. |

### Hybrid confidence execution (Phase 1.5)
| Input | Default | Meaning |
|---|---|---|
| `InpMinSignalConfidence` | 70 | Below this a setup is ignored completely — no alert, no drawing, no CSV row. |
| `InpAutoExecutionConfidence` | 85 | At/above this an *elite* signal becomes actionable: buttons in Semi-Auto, automatic execution in Full Auto. Between the two thresholds every mode is information-only. |

### Analytics & journal (Phase 1.5)
| Input | Default | Meaning |
|---|---|---|
| `InpEnableJournal` | true | Write signals.csv / trades.csv (auto-off during optimization). |
| `InpSaveScreenshots` | true | One PNG per signal (live charts only, not the tester). |
| `InpShotWidth` / `InpShotHeight` | 1366 / 768 | Screenshot size. |

### Monte Carlo (Phase 1.5)
| Input | Default | Meaning |
|---|---|---|
| `InpMCEnabled` | true | Run the simulation after a single tester run. |
| `InpMCIterations` | 1000 | 100–10,000 iterations. |
| `InpMCRemoveWinnersPct` | 5.0 | % of winning trades randomly removed per iteration. |
| `InpMCNoisePoints` | 30 | Random extra execution cost per trade (points). |
| `InpMCSizingVarPct` | 10 | Random ±% disturbance on each trade result (lot variation). |
| `InpMCRuinLossPct` | 50 | "Ruin" = equity loses this % of the deposit at any time. |

### Dashboard
`InpDashScale` (default 1.0, range 0.8–2.0) — scales the whole panel, fonts and
buttons. Use 1.3–1.5 on high-DPI / 4K monitors.

## 5. Dashboard Explanation

Top-left panel, refreshed every second:

| Row | Meaning |
|---|---|
| Balance / Equity | Account state. |
| Daily P/L | Today's closed + floating XAUUSD P/L (green/red). |
| Lot / RR | Next-trade lot (growth model) and active RR profile. |
| Open trades / Consec loss | Exposure and today's losing streak vs the limit. |
| Spread / ATR M5 | Live filter readings (green = OK). |
| ADX H1 / RSI H1+M5 | Regime indicators at a glance. |
| Market | TREND / RANGE / BREAKOUT / UNCLEAR. |
| Signal | Current proposal, colored by tier (see §6), or NONE / EXPIRED / DISMISSED. |
| EA Mode | SIGNAL ONLY / SEMI-AUTO / FULL AUTO. |
| Status | ACTIVE, a skip reason ("Spread too high"), or PAUSED + why. |
| Today Sig/Exe/Skip | Signals generated, manually executed, skipped today. |
| Auto / CSV / Shot | Auto-executions today; journal and screenshot status (ON/OFF/ERR). |
| MonteCarlo | Last MC verdict, e.g. `PASS 2026.06.09` (from mc_status.txt). |
| Confidence | The two thresholds, e.g. `min 70 / auto 85`. |

**Buttons:** **Mode** cycles the three modes at runtime. **EXECUTE / SKIP** appear only
in Semi-Auto when an elite signal is pending.

## 6. Signal Interpretation

Every qualified signal is drawn (blue entry line — thicker for elite, red dashed SL,
green dashed TP, arrow + tier tag), alerted, pushed, screenshotted and journaled:

```
BUY SIGNAL: XAUUSD
Entry: 3345.50
SL: 3341.00
TP: 3354.50
RR: 1:2.0
Reason: Trend BUY: H1 EMA50 > EMA200, ADX 31.2, H1 RSI 61.4, M5 pullback to EMA20 + bullish engulfing
Confidence Score: 78/100
```

Confidence tiers and colors:

| Score | Tier | Color | Treatment |
|---|---|---|---|
| < 70 | — | — | Ignored completely (Experts-log line only). |
| 70–79 | MEDIUM | khaki | Information only in every mode. |
| 80–84 | STRONG | orange | Information only in every mode. |
| 85–100 | ELITE | lime | Semi-Auto: buttons. Full Auto: auto-executed. |

Score composition: alignment/context 30, ADX 20, RSI 20, ATR 15, candle/breakout
quality 15. A proposal lives for 3 M5 bars and is invalidated early if price crosses
its SL line.

## 7. Signal Mode Workflow

1. Wait for the popup/push. Open the chart — entry, SL, TP are drawn.
2. Decide. If you take it, place the market order yourself with the drawn SL/TP
   (one-click trading or F9). The EA's protection still counts your trade: it
   enforces the position cap, daily loss, streak limits, and (if enabled) applies
   breakeven/trailing to it.
3. The signal row in `signals.csv` stays `WAITING` — your fill is captured later in
   `trades.csv` when the position closes.
4. If you pass, do nothing: the proposal expires after 15 minutes and the drawings
   clear.

## 8. Semi-Auto Workflow

1. Medium/strong signals behave exactly like Signal mode (information only).
2. When an **ELITE** signal (≥ 85) appears, **EXECUTE** and **SKIP** buttons show
   under the dashboard.
3. **EXECUTE** re-checks spread, price drift (≤ 0.5R from the proposed entry), margin
   and the position cap, then places the trade with the drawn SL/TP. The journal row
   becomes `EXECUTED`.
4. **SKIP** dismisses it (`SKIPPED` in the journal) and clears the chart.
5. Buttons disappear when the signal expires or you change modes.

## 9. Full Auto Workflow

1. Intended for **demo validation first** (see migration plan in §14 notes).
2. Elite signals (≥ 85) are executed automatically after all safety checks; the
   journal records `AUTO_EXECUTED` and the dashboard `Auto:` counter increments.
3. Medium/strong signals are still only alerted — set
   `InpAutoExecutionConfidence` = `InpMinSignalConfidence` if you want every
   qualified signal traded automatically (this is also the right setting for
   backtesting the full signal stream).
4. Daily protection pauses all new entries after a 5% daily loss or 3 straight
   losses; positions already open keep their management.

## 10. CSV Journal Usage

Files live in `MQL5\Files\XAUUSD_Hybrid_EA\` (File → Open Data Folder). Both are
append-only and open directly in Excel (comma-separated, one record per line).

**signals.csv** — one row per qualified signal: date/time, EA mode, market mode,
type, entry/SL/TP, RR, confidence, H1 trend direction, ATR/ADX/RSI values, spread,
reason, **User Decision** (`WAITING` / `EXECUTED` / `SKIPPED` / `AUTO_EXECUTED`) and
the screenshot file name. When you click EXECUTE or SKIP a second row is appended
with the updated decision — **the last row for a given timestamp is the final state**.

**trades.csv** — one row per completed trade: ticket, open/close time, direction,
lot, entry/exit, initial SL/TP, profit in USD and %, **R multiple** (profit ÷ initial
risk), duration, **exit reason** (`TP` / `SL` / `BREAKEVEN` / `TRAILING` / `MANUAL` /
`STOP_OUT`), market mode, confidence, and **MFE/MAE in points** (how far the trade
went in your favor / against you — gold for tuning TP and SL distances).

Practical reviews: pivot `signals.csv` by Market Mode × User Decision to see which
module you trust; pivot `trades.csv` by Exit Reason and compare average MFE against
your TP distance — if MFE routinely exceeds TP, your RR is too small.

Journaling is disabled automatically during optimization. If the dashboard shows
`CSV:ERR`, close the file in Excel (Excel locks it) — the EA resumes on the next write.

## 11. Screenshot Usage

One PNG per signal in `MQL5\Files\XAUUSD_Hybrid_EA\Screenshots\`, named
`YYYYMMDD_HHMMSS_SIGNALTYPE_CONFIDENCE.png` (e.g. `20260610_142530_BUY_84.png`).
The capture happens *after* the lines, arrow, zones and dashboard are drawn, so the
image is a complete record of what you saw. The file name is stored in the matching
`signals.csv` row — when reviewing the journal, open the PNG next to the row.
Disable with `InpSaveScreenshots` = false. Not available inside the Strategy Tester.

## 12. Optimization Guide

**Setup:** Symbol XAUUSD, Period **M5**, Modelling *Every tick based on real ticks*,
Deposit 100 USD, Leverage 1:3000, ≥ 12 months of data (keep the last 3 months
out-of-sample). **Optimization criterion = Custom max** — `OnTester()` implements
*40% PF + 25% DD stability + 20% Sharpe + 15% Expectancy* and returns **0** for any
run failing the gates (trades ≥ 30, WR ≥ 45%, PF ≥ 1.50, DD ≤ 10%, RF ≥ 2.00), so
score-0 rows are rejected by definition.

> For optimization, set `InpAutoExecutionConfidence` equal to your
> `InpMinSignalConfidence` so the tester trades the full signal stream, and turn
> `InpMCEnabled` off (it never runs during optimization anyway, but keep single
> verification runs clean and intentional).

| Parameter | Range | Step |
|---|---|---|
| `InpRRMode` | 1:1 … 1:3 | all 4 |
| `InpADXTrendMin` | 20 → 32 | 2 |
| `InpRSIBuyMin` / `InpRSISellMax` | 52→60 / 40→48 | 2 (symmetric) |
| `InpRSIOversold` / `InpRSIOverbought` | 25→35 / 65→75 | 5 |
| `InpATRSLMult` | 1.0 → 2.5 | 0.25 |
| `InpATRExpansion` | 1.1 → 1.5 | 0.1 |
| `InpMaxSpreadPoints` | 25 → 45 | 5 |
| `InpTrailingPoints` | 150 → 300 | 50 |
| `InpMinSignalConfidence` | 65 → 80 | 5 |

**Procedure (anti-curve-fitting):**
1. Optimize `InpRRMode` alone, one module enabled at a time — the highest-scoring RR
   is the EA's statistically recommended RR per module.
2. Genetic optimization over the table with all modules on.
3. Prefer parameter *neighborhoods* where small changes barely move the score;
   discard isolated "island" results.
4. Re-run the single best set on the held-out 3 months → the gates must still pass.
5. Then run it once more as a **single run** so Monte Carlo executes (§13) — only a
   set that passes both the gates *and* Monte Carlo moves to demo.

## 13. Monte Carlo Guide

After every single (non-optimization) tester run with ≥ 10 closed trades, the EA
re-simulates the trade list `InpMCIterations` times, each iteration applying:

1. **Trade sequence shuffle** — random reordering (tests drawdown-path luck).
2. **Execution noise** — random extra cost up to `InpMCNoisePoints` per trade
   (spread variation, slippage, delays).
3. **Outcome disturbance** — randomly deletes `InpMCRemoveWinnersPct`% of winners
   (what if your best trades never happened?).
4. **Sizing disturbance** — random ±`InpMCSizingVarPct`% on each result.

It then reports median return/drawdown, worst and 95th-percentile drawdown, Monte
Carlo PF and Sharpe, probability of ruin (equity −50% by default), probability of a
positive outcome, and the pass rate. **Pass requires:** P(ruin) < 5%,
P(positive) > 70%, 95th-pct DD ≤ 15%, MC PF ≥ 1.30.

Outputs: `montecarlo_report.csv` (header, per-iteration rows, summary block,
PASS/FAIL) and `mc_status.txt`, which the live dashboard reads at startup so the
**MonteCarlo** row always shows your last verdict. In the tester these files are
written under the tester's own `MQL5\Files` sandbox — the journal tab prints the full
summary line either way.

Interpretation: a strategy whose backtest passed the gates but whose MC 95th-pct DD
is 14% on a $100 account means a realistic bad-luck streak costs $14 — decide if you
can stomach that *before* going live, not after.

## 14. Recommended Settings

**$50 account (maximum caution)** — Signal Only, growth model on (0.01),
`InpMinSignalConfidence` 75, `InpMaxDailyLossPct` 4.0, RR 1:2,
`InpEnableRange` = false (reversals are the noisiest module), `InpMaxSpreadPoints` 30.

**$100 account (defaults)** — everything at default: Signal Only, growth model,
70/85 confidence, RR 1:2, all modules on, daily loss 5%.

**$200 account (validated, more activity)** — Semi-Auto, growth model (0.03 at
$200–300) or fixed 0.02 to under-size, confidence 70/85, RR from your own
optimization pass (start 1:2), `InpTrailingPoints` 250.

**Migration plan (Signal → Full Auto):** ① trade signals manually 4–6 weeks →
② Semi-Auto 2–4 weeks (validates EA order placement with you in the loop) →
③ Full Auto on an IUX **demo**, ≥ 1 month / ≥ 30 trades, results must match the
backtest gates → ④ Full Auto live, first two weeks at fixed 0.01 lots. Roll back one
phase if daily protection fires twice in a week or demo diverges from the backtest.
The execution path is identical in all modes, so migration is a confidence process,
not a code change.

## 15. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| No signals for days | Often correct — quality-first design. Check the Status row: `Spread too high` / `ATR too low` / `PAUSED`. Market UNCLEAR (strong ADX, flat EMA) also stands aside. |
| `CSV:ERR` on dashboard | The file is open in Excel (locked). Close it; writing resumes automatically. |
| No push notifications | Tools → Options → Notifications: enabled + correct MetaQuotes ID. The Experts log prints the SendNotification error code. |
| Screenshot files missing | `InpSaveScreenshots` on? Screenshots are never taken in the tester. Check the Experts log for the error code. |
| EXECUTE did nothing | Status row explains: AutoTrading disabled, spread too high, price drifted > 0.5R, max trades reached, or insufficient margin. |
| Dashboard too small/large | Set `InpDashScale` (0.8–2.0) and re-attach. |
| Breakouts never trigger | Asian hours don't match your server clock — fix `InpAsiaStartHour/EndHour`. Also: only ONE breakout attempt per side per day by design. |
| Tester opens no trades | Default elite threshold 85 filters most signals. For backtests set `InpAutoExecutionConfidence` = `InpMinSignalConfidence`. |
| `Quant gate FAIL` in tester journal | Working as intended — that configuration is statistically rejected. |

## 16. Frequently Asked Questions

**Q: Does the EA trade by itself in Signal mode?** No. It only draws, alerts, logs,
and manages protective stops. You place every order.

**Q: Why was a signal alerted but not auto-executed in Full Auto?** Its confidence
was below `InpAutoExecutionConfidence` (85). That's the hybrid policy: only elite
setups trade automatically.

**Q: Can I run it on other symbols or brokers?** It compiles and runs anywhere, but
every default (spread, ATR floors, SL ranges, session hours) is tuned for XAUUSD on
IUX Standard. Re-optimize before trusting it elsewhere.

**Q: Do my manual trades break the EA?** No — they're counted against the position
cap and daily protection, get BE/trailing if `InpManageManualTrades` is on, and are
journaled in trades.csv.

**Q: Where do tester files go?** Into the tester agent's sandbox
(`...\Tester\Agent-...\MQL5\Files\XAUUSD_Hybrid_EA\`), not your terminal's Files
folder. The journal tab prints the Monte Carlo summary regardless.

**Q: Is 1:3000 leverage dangerous here?** Leverage only loosens the margin
constraint; risk is set by lot × SL distance. At 0.01 lots and a 300-point SL you
risk $3 per trade regardless of leverage.

**Q: Why one breakout per side per day?** The first clean break of the Asian range
is the statistically meaningful one; re-entries after a failed break are where
breakout systems bleed.

## 17. Future Upgrade Roadmap

- **Phase 2 — Full Auto live deployment** after the demo validation period passes.
- **Equity-curve-based throttling** — halve size or pause after the live equity
  curve crosses below its own moving average.
- **Session/day-of-week statistics** in the journal (auto-aggregated weekly summary
  CSV) to discover when each module actually earns.
- **Walk-forward automation** — scripted rolling re-optimization with the existing
  custom criterion, promoting parameters only when consecutive windows agree.
- **Multi-symbol port** (XAGUSD first) once XAUUSD is stable for 3+ months.
- **Partial TP support** (currently disabled by spec) as an optional exit style to
  compare against the trailing model using MFE/MAE data already collected.
