//+------------------------------------------------------------------+
//|                                                       Inputs.mqh |
//|          XAUUSD Hybrid EA - every user-adjustable parameter      |
//|                                                                  |
//| Defaults are tuned for IUX Standard, XAUUSD, $50-$100 balance.   |
//| All "points" values assume point = 0.01 USD (XAUUSD, 2 digits):  |
//| 300 points = a $3.00 price move.                                 |
//+------------------------------------------------------------------+
#ifndef XHE_INPUTS_MQH
#define XHE_INPUTS_MQH

input group "=== EA Mode ==="
input ENUM_EA_MODE InpEAMode   = MODE_SIGNAL_ONLY;  // Operating mode
input long         InpMagic    = 260610;            // Magic number
input string       InpComment  = "XAU-Hybrid";      // Order comment

input group "=== Strategy modules ==="
input bool   InpEnableTrend    = true;   // Enable trend-following module
input bool   InpEnableRange    = true;   // Enable range/reversal module
input bool   InpEnableBreakout = true;   // Enable Asian-range breakout module

input group "=== Trend settings (H1 bias / M15 confirm / M5 entry) ==="
input double InpADXTrendMin = 25.0;      // H1 ADX threshold for trend mode
input double InpRSIBuyMin   = 55.0;      // H1 RSI minimum for longs
input double InpRSISellMax  = 45.0;      // H1 RSI maximum for shorts
input double InpPullbackATR = 0.50;      // Max pullback distance from M5 EMA20 (x ATR M5)

input group "=== Range / reversal settings ==="
input double InpRSIOversold   = 30.0;    // M5 RSI oversold level
input double InpRSIOverbought = 70.0;    // M5 RSI overbought level
input int    InpRangeLookback = 50;      // M15 bars used to find S/R zones
input double InpZoneATRMult   = 0.50;    // S/R zone width (x ATR M15)

input group "=== Breakout settings ==="
input int    InpAsiaStartHour      = 1;     // Asian session start (server hour)
input int    InpAsiaEndHour        = 8;     // Asian session end (server hour)
input int    InpBreakoutCutoffHour = 16;    // Stop hunting breakouts after (server hour)
input double InpATRExpansion       = 1.20;  // Required ATR(M15) expansion vs 20-bar average

input group "=== Filters ==="
input double InpMaxSpreadPoints = 35.0;  // Max allowed spread (points)
input double InpMinATRPoints    = 60.0;  // Min ATR M5 (points) - volatility floor

input group "=== Risk / lot sizing ==="
input bool   InpUseGrowthModel  = true;  // Use balance-based growth model
input double InpFixedLot        = 0.01;  // Fixed lot (when growth model is off)
input double InpMaxLot          = 0.05;  // Hard lot cap
input double InpMaxDailyLossPct = 5.0;   // Max daily loss (% of day-start balance)
input int    InpMaxConsecLosses = 3;     // Max consecutive losses per day
input int    InpMaxOpenTrades   = 1;     // Max simultaneous positions on symbol

input group "=== Trade management ==="
input double       InpATRSLMult            = 1.5;     // SL distance (x ATR M15)
input int          InpFixedSLPoints        = 300;     // Fallback SL when ATR unavailable (points)
input int          InpMinSLPoints          = 150;     // Minimum SL distance (points)
input int          InpMaxSLPoints          = 600;     // Maximum SL distance (points)
input ENUM_RR_MODE InpRRMode               = RR_2_0;  // Risk : Reward profile (optimize!)
input bool         InpUseBreakeven         = true;    // Move SL to entry at trigger R
input double       InpBreakevenRR          = 1.0;     // Breakeven trigger (R multiple)
input int          InpBreakevenBufferPoints= 10;      // Breakeven buffer beyond entry (points)
input bool         InpUseTrailing          = true;    // Fixed-point trailing stop
input int          InpTrailingPoints       = 200;     // Trailing distance (points)
input int          InpTrailingStepPoints   = 20;      // Min improvement before SL moves (points)
input bool         InpManageManualTrades   = true;    // Also manage manual XAUUSD trades (BE/trail)

input group "=== Signals & alerts ==="
input int    InpSignalExpiryBars   = 3;     // Signal lifetime (M5 bars)
input int    InpSignalCooldownBars = 6;     // Cooldown after a signal (M5 bars)
input bool   InpPopupAlert         = true;  // Popup alert when a signal appears
input bool   InpPushNotification   = true;  // MT5 push notification when a signal appears

input group "=== Hybrid confidence execution (Phase 1.5) ==="
input int    InpMinSignalConfidence     = 70; // Min confidence to signal (alert/draw/log)
input int    InpAutoExecutionConfidence = 85; // Min confidence for buttons / auto-execution

input group "=== Analytics & journal (Phase 1.5) ==="
input bool   InpEnableJournal   = true;  // Write signals.csv / trades.csv
input bool   InpSaveScreenshots = true;  // Save a PNG screenshot per signal
input int    InpShotWidth       = 1366;  // Screenshot width (px)
input int    InpShotHeight      = 768;   // Screenshot height (px)

input group "=== Monte Carlo analysis (single tester run) ==="
input bool   InpMCEnabled          = true;   // Run Monte Carlo after a backtest
input int    InpMCIterations       = 1000;   // Iterations (100 - 10000)
input double InpMCRemoveWinnersPct = 5.0;    // % of winning trades randomly removed
input double InpMCNoisePoints      = 30.0;   // Execution noise: extra cost per trade (points)
input double InpMCSizingVarPct     = 10.0;   // Lot size disturbance +/- %
input double InpMCRuinLossPct      = 50.0;   // Ruin = equity loses this % of deposit

input group "=== Dashboard ==="
input double InpDashScale = 1.0;             // Dashboard scale factor (0.8 - 2.0)

#endif // XHE_INPUTS_MQH
