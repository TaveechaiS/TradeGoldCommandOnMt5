# CLAUDE.md

## Project Overview

Build and maintain a professional MT5 Expert Advisor (EA) for XAUUSD specifically optimized for IUX Standard accounts.

This project prioritizes capital preservation, consistency, robustness, and practical real-world usability over maximizing backtest profits.

The EA should evolve from a signal assistant into a fully automated trading system.

---

# User Profile

Broker: IUX

Account Type: Standard

Symbol: XAUUSD

Leverage: 1:3000

Account Size: $50–$100

Account Type: Personal

Preferred Lot Size:

* 0.01–0.05

Trading Style:

* Trend Following
* Breakout
* Reversal
* Scalping
* Hybrid Approach

Chart Monitoring Frequency:

* Every 5–30 minutes

Trading Philosophy:

* High-quality setups only.
* It is acceptable to skip trading days.
* Avoid overtrading.
* Preserve capital first.
* Grow consistently.

Target Performance:

* Win Rate: 45–65%
* Controlled Drawdown
* Stable returns

---

# Development Principles

Always prioritize:

1. Capital preservation.
2. Statistical robustness.
3. Readable and maintainable code.
4. Modular architecture.
5. Low CPU usage.
6. Real trading practicality.
7. Future extensibility.

Avoid:

* Overfitting.
* Martingale.
* Grid systems.
* Revenge trading logic.
* Excessive indicators.
* Curve fitting.

---

# EA Operating Modes

## Signal Mode (Current)

Default mode.

The EA must NOT open trades automatically.

When a setup appears:

* Draw Entry, SL, and TP.
* Display confirmation popup.
* Send MT5 notification.
* Update dashboard.
* Wait for manual confirmation.

This is the preferred mode for live accounts.

---

## Semi-Automatic Mode

Optional future mode.

The EA prepares everything and allows quick execution after confirmation.

---

## Fully Automatic Mode (Future Demo)

Future implementation.

Requirements:

* Uses identical logic as Signal Mode.
* Executes trades automatically.
* Intended for demo validation before live deployment.

---

# Trading Architecture

Higher Bias:

* H1

Confirmation:

* M15

Entry:

* M5

---

# Market Regime Detection

## Trend Mode

Conditions:

* H1 ADX(14) >= 25
* EMA50 direction is clear

### Trend Buy

Conditions:

* EMA50 > EMA200
* RSI(14) > 55
* M5 pullback toward EMA20
* Bullish engulfing OR breakout candle

Generate BUY signal.

### Trend Sell

Conditions:

* EMA50 < EMA200
* RSI(14) < 45
* M5 pullback toward EMA20
* Bearish engulfing OR breakout candle

Generate SELL signal.

---

## Range/Reversal Mode

Activate when:

* ADX(14) < 25

### Buy Reversal

Conditions:

* RSI <= 30
* Price reaches ATR support zone
* Bullish engulfing forms

Generate BUY signal.

### Sell Reversal

Conditions:

* RSI >= 70
* Price reaches ATR resistance zone
* Bearish engulfing forms

Generate SELL signal.

---

## Breakout Mode

Requirements:

* Detect Asian session range automatically.
* Candle closes outside range.
* ATR expansion confirms momentum.
* RSI filters false breakouts.

Generate breakout signals only when quality is sufficient.

---

# Filters

Required:

* ADX Filter
* RSI Filter
* ATR Volatility Filter
* Spread Filter

Do NOT implement:

* News Filter

Skip trades when:

* Spread exceeds threshold.
* ATR indicates low volatility.
* Market structure is unclear.

---

# Risk Management

Default Lot:

* 0.01

Allowed Range:

* 0.01–0.05

Maximum One Trade Per Symbol.

Prevent:

* Duplicate entries.
* Multiple entries from the same signal.
* Excessive exposure.

---

# Growth Model

Balance < $100:

* 0.01 Lot

$100–$200:

* 0.02 Lot

$200–$300:

* 0.03 Lot

$300–$500:

* 0.04 Lot

Above $500:

* 0.05 Lot

Users can override these values.

---

# Trade Management

Stop Loss:

* ATR-based protection.
* Fixed-point fallback.

Default Fixed SL:

* 300 points.

Take Profit:

Optimize among:

* 1:1
* 1:1.5
* 1:2
* 1:3

Recommend the statistically strongest RR.

Breakeven:

* Enabled.
* Move SL to entry at RR = 1.

Partial Take Profit:

* Disabled.

Trailing Stop:

* Fixed points.

Default:

* 200 points.

User configurable.

---

# Daily Protection

Maximum Daily Loss:

* 5%

Maximum Consecutive Losses:

* 3

Pause new signals after limits are reached.

---

# Dashboard Requirements

Dashboard must remain clean and easy to read.

Display:

* Balance
* Equity
* Daily P/L
* Current Lot
* Current RR
* Active Trades
* Consecutive Losses
* Spread
* ATR Status
* ADX Status
* RSI Status
* Market Mode
* Signal Status
* EA Mode

Avoid clutter.

---

# Signal Format

BUY SIGNAL

Entry:
SL:
TP:
RR:
Reason:
Confidence Score:

SELL SIGNAL

Entry:
SL:
TP:
RR:
Reason:
Confidence Score:

Confidence Score:
0–100

Factors:

* Trend Alignment
* ATR Confirmation
* RSI Confirmation
* ADX Strength
* Breakout Quality

Default Minimum Confidence:

* 70

Only notify when confidence exceeds the threshold.

---

# Optimization Philosophy

Use MT5 Strategy Tester.

Optimize:

* RR
* ADX Threshold
* RSI Levels
* ATR Multipliers
* Spread Filter
* SL Distance
* Trailing Stop
* Confidence Threshold

Generate:

* Total Trades
* Win Rate
* Profit Factor
* Sharpe Ratio
* Maximum Drawdown
* Expectancy
* Recovery Factor
* Consecutive Wins/Losses
* Monthly Returns

Ranking Formula:

40% Profit Factor
25% Drawdown Stability
20% Sharpe Ratio
15% Expectancy

Reject statistically weak configurations.

Accept only configurations satisfying:

* Win Rate >= 45%
* Profit Factor >= 1.50
* Maximum Drawdown <= 10%
* Recovery Factor >= 2.00

---

# Coding Standards

Requirements:

* Professional MQL5 architecture.
* Separate files by responsibility.
* Extensive comments.
* No compile warnings.
* No compile errors.
* Proper error handling.
* Defensive programming.
* Efficient execution.
* Suitable for real trading.
* Easy future expansion.

Suggested Structure:

/Core
/Indicators
/Signals
/Risk
/Dashboard
/Optimization
/Utils

Always refactor duplicated logic.

Never sacrifice code quality for speed of implementation.

# PHASE 1.5 – ADVANCED ANALYTICS & HYBRID EXECUTION

Enhance the existing XAUUSD_Hybrid_EA without changing its current trading logic.

The goal is to improve reviewability, statistical robustness, and execution quality while maintaining compatibility with Signal Mode, Semi-Auto Mode, and Full Auto Mode.

---

# 1. Automatic Trade Journal (CSV Export)

Implement a complete automatic trade journal.

Every generated signal and every executed trade must be recorded into CSV files.

Save location:

MQL5/Files/XAUUSD_Hybrid_EA/

Files:

signals.csv
trades.csv

---

signals.csv

Log every signal, even if not executed.

Fields:

Date
Time
Symbol
EA Mode
Market Mode
Signal Type
Entry Price
Stop Loss
Take Profit
Risk Reward
Confidence Score
Trend Direction
ATR Value
ADX Value
RSI Value
Spread
Reason
User Decision
Screenshot File Name

User Decision:

WAITING
EXECUTED
SKIPPED
AUTO_EXECUTED

---

trades.csv

Log completed trades.

Fields:

Ticket
Open Time
Close Time
Direction
Lot Size
Entry
Exit
Stop Loss
Take Profit
Profit USD
Profit %
R Multiple
Duration Minutes
Exit Reason
Market Mode
Confidence Score
Maximum Favorable Excursion
Maximum Adverse Excursion

Exit Reason:

TP
SL
BREAKEVEN
TRAILING
MANUAL
DAILY_STOP

---

CSV Requirements

* Create files automatically.
* Append records without overwriting.
* Support Excel compatibility.
* Handle file errors safely.

---

# 2. Screenshot Capture System

Automatically save screenshots whenever a signal is generated.

Save location:

MQL5/Files/XAUUSD_Hybrid_EA/Screenshots/

File naming format:

YYYYMMDD_HHMMSS_SIGNALTYPE_CONFIDENCE.png

Example:

20260610_142530_BUY_84.png

---

Screenshot Requirements

Capture chart with:

* Entry line
* Stop Loss line
* Take Profit line
* Signal arrow
* Dashboard
* Asian Range
* ATR Support/Resistance Zones

Save screenshot name into CSV records.

Allow enable/disable via input.

Default:

Enabled.

---

# 3. Hybrid Confidence Execution

Add confidence-based execution logic.

Inputs:

InpMinSignalConfidence = 70
InpAutoExecutionConfidence = 85

Execution Rules:

Confidence < 70

Ignore.

No alert.

No signal.

---

70 <= Confidence < 85

Signal Mode.

Actions:

* Popup Alert
* Push Notification
* Draw Chart Objects
* Save Screenshot
* Log CSV

Wait for manual confirmation.

---

Confidence >= 85

If EA Mode = Semi-Auto:

* Highlight signal.
* Show EXECUTE/SKIP buttons.

If EA Mode = Full Auto:

* Execute automatically.
* Apply all safety checks.

Log execution type.

---

Display confidence color coding.

70–79:

Medium

80–84:

Strong

85–100:

Elite

---

# 4. Monte Carlo Stability Analysis

Extend optimization capabilities.

After Strategy Tester optimization:

Perform Monte Carlo simulation.

Purpose:

Evaluate robustness and avoid overfitting.

---

Simulation Requirements

Use:

1,000 iterations by default.

User configurable.

Range:

100–10,000.

---

Randomization Methods

Trade Sequence Shuffle

Randomly reorder trades.

---

Execution Noise

Random spread variations.

Random slippage.

Small execution delays.

---

Outcome Disturbance

Randomly remove a percentage of winning trades.

Default:

5%.

---

Position Sizing Disturbance

Introduce minor lot-size variations.

---

Metrics

Calculate:

Median Return
Median Drawdown
Worst Drawdown
95% Drawdown Percentile
Monte Carlo Profit Factor
Monte Carlo Sharpe Ratio
Probability of Ruin
Probability of Positive Return
Pass Rate

---

Monte Carlo Pass Criteria

Pass only if:

Probability of Ruin < 5%

Probability of Positive Return > 70%

95th Percentile Drawdown <= 15%

Monte Carlo Profit Factor >= 1.30

---

Generate Report:

montecarlo_report.csv

Include:

Summary Statistics
Simulation Results
Pass/Fail Status

---

# 5. Enhanced Dashboard

Add compact analytics section.

Display:

Signals Today
Executed Today
Skipped Today
Auto Executed Today
CSV Status
Screenshot Status
Monte Carlo Status
Confidence Thresholds

Keep layout clean.

Avoid clutter.

Allow dashboard scaling.

---

# 6. User Manual Generation

Create a detailed user guide.

Output as:

README.md

Sections:

1. Installation
2. Folder Structure
3. Initial Setup
4. Input Parameters
5. Dashboard Explanation
6. Signal Interpretation
7. Signal Mode Workflow
8. Semi-Auto Workflow
9. Full Auto Workflow
10. CSV Journal Usage
11. Screenshot Usage
12. Optimization Guide
13. Monte Carlo Guide
14. Recommended Settings
15. Troubleshooting
16. Frequently Asked Questions
17. Future Upgrade Roadmap

Write for users with beginner-to-intermediate MT5 knowledge.

Include examples and screenshots references.

---

# 7. Development Constraints

Do not modify the existing signal logic.

Only extend functionality.

Maintain:

* Modular architecture
* Low CPU usage
* Professional coding standards
* Backward compatibility
* No compile warnings
* No compile errors

All new features must work correctly in:

Signal Mode
Semi-Auto Mode
Full Auto Mode
Strategy Tester
Optimization Mode
