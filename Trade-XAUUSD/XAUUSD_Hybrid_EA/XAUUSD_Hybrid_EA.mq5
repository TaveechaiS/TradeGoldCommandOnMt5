//+------------------------------------------------------------------+
//|                                             XAUUSD_Hybrid_EA.mq5 |
//|        Hybrid Trend / Range / Breakout signal & trading EA       |
//|                 Optimized for XAUUSD on IUX Standard             |
//|                                                                  |
//| Timeframes : H1 bias -> M15 confirmation -> M5 entry             |
//| Modes      : Signal Only / Semi-Automatic / Fully Automatic      |
//|                                                                  |
//| Phase 1.5  : CSV trade journal, signal screenshots, hybrid       |
//|              confidence execution (min 70 to signal, 85+ for     |
//|              buttons / auto-execution), Monte Carlo stability    |
//|              analysis, enhanced dashboard.                       |
//|                                                                  |
//| IMPORTANT  : In the Strategy Tester the EA always trades         |
//|              automatically (FULL AUTO is forced) so that the     |
//|              identical signal logic can be backtested and        |
//|              optimized. On a live chart the input mode rules.    |
//+------------------------------------------------------------------+
#property copyright "Built for IUX Standard / XAUUSD small accounts"
#property link      ""
#property version   "1.50"
#property description "Hybrid trend/range/breakout EA with signal-confirmation workflow,"
#property description "confidence scoring, daily protection, CSV journal, screenshots,"
#property description "Monte Carlo analysis and a chart dashboard."

#include "Core\Defs.mqh"
#include "Core\Inputs.mqh"
#include "Indicators\Indicators.mqh"
#include "Utils\Draw.mqh"
#include "Signals\Regime.mqh"
#include "Risk\Risk.mqh"
#include "Signals\Signals.mqh"
#include "Trade\TradeManager.mqh"
#include "Analytics\Journal.mqh"
#include "Analytics\Screenshot.mqh"
#include "Optimization\MonteCarlo.mqh"
#include "Dashboard\Dashboard.mqh"

//+------------------------------------------------------------------+
//| Expert initialization                                            |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_isTester  = (bool)MQLInfoInteger(MQL_TESTER);
   g_uiEnabled = !g_isTester || (bool)MQLInfoInteger(MQL_VISUAL_MODE);
   // the tester must be able to open trades to evaluate the strategy
   g_eaMode    = g_isTester ? MODE_FULL_AUTO : InpEAMode;

   if(StringFind(_Symbol, "XAU") < 0)
      Print("WARNING: this EA was designed for XAUUSD; current symbol is ", _Symbol);

   if(InpAsiaStartHour < 0 || InpAsiaStartHour >= InpAsiaEndHour ||
      InpAsiaEndHour > InpBreakoutCutoffHour || InpBreakoutCutoffHour > 23)
     {
      Print("ERROR: invalid session hours (need start < end <= cutoff <= 23)");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpMinSLPoints <= 0 || InpMaxSLPoints < InpMinSLPoints)
     {
      Print("ERROR: invalid SL distance limits");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpMinSignalConfidence < 0 || InpMinSignalConfidence > 100 ||
      InpAutoExecutionConfidence < InpMinSignalConfidence)
     {
      Print("ERROR: invalid confidence thresholds (need 0 <= min <= auto <= 100)");
      return INIT_PARAMETERS_INCORRECT;
     }

   if(!IndicatorsInit())
     {
      Print("ERROR: failed to create indicator handles");
      return INIT_FAILED;
     }

   TradeInit();
   SignalReset(g_signal);
   ResetDailyState(true);

   //--- Phase 1.5 services
   ScreenshotInit();
   JournalInit();
   MCStatusLoad();

   if(g_uiEnabled)
     {
      DashboardCreate();
      DashboardUpdate();
     }
   if(!g_isTester)
      EventSetTimer(1);          // keeps the dashboard fresh between ticks

   Print("XAUUSD Hybrid EA v1.5 initialised. Mode=", ModeName(g_eaMode),
         ", lot=", DoubleToString(DetermineLot(), 2),
         ", RR=1:", DoubleToString(RRValue(InpRRMode), 1),
         ", confidence min/auto=", InpMinSignalConfidence, "/", InpAutoExecutionConfidence,
         ", journal=", g_journalEnabled ? "ON" : "OFF");
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//| Expert deinitialization                                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   if(!g_isTester)
      EventKillTimer();
   IndicatorsDeinit();
   if(g_uiEnabled)
     {
      ObjectsDeleteAll(0, XHE_PREFIX);
      ChartRedraw();
     }
  }

//+------------------------------------------------------------------+
//| Main tick handler                                                |
//|                                                                  |
//| Heavy work (regime detection, history scans, signal search) only |
//| runs on a new M5/M15 bar; per-tick work is limited to position   |
//| management and MFE/MAE tracking over at most a couple positions. |
//+------------------------------------------------------------------+
void OnTick()
  {
   ResetDailyState(false);       // rolls counters on a new trading day
   ManagePositions();            // breakeven / trailing every tick
   TrackPositions();             // journal: discover positions, MFE/MAE

   if(IsNewBar(PERIOD_M15, g_lastM15Bar))
     {
      UpdateAsianRange();
      UpdateSRZones();
     }

   if(IsNewBar(PERIOD_M5, g_lastM5Bar))
     {
      g_regime = DetectRegime();
      UpdateProtection();
      CheckSignalLifetime();

      if(CanSearchForSignal())
        {
         SSignal s;
         SignalReset(s);
         if(EvaluateSignals(s))
           {
            if(s.confidence >= InpMinSignalConfidence)
              {
               g_signal = s;
               OnSignalFound();
              }
            else
              {
               // hybrid policy: below the minimum the setup is ignored -
               // no alert, no drawing, no journal entry (log file only)
               Print("Setup ignored: confidence ", s.confidence,
                     " < ", InpMinSignalConfidence, " (", s.reason, ")");
              }
           }
        }
      if(g_uiEnabled)
         DashboardUpdate();
     }
  }

//+------------------------------------------------------------------+
//| Timer: dashboard refresh between ticks (live charts only)        |
//+------------------------------------------------------------------+
void OnTimer()
  {
   if(g_uiEnabled)
      DashboardUpdate();
  }

//+------------------------------------------------------------------+
//| Trade transactions: feed the trades.csv journal                  |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
   JournalOnTradeTransaction(trans);
  }

//+------------------------------------------------------------------+
//| All preconditions that must hold before hunting a new setup      |
//+------------------------------------------------------------------+
bool CanSearchForSignal()
  {
   if(g_paused)
      return false;                                  // daily protection active
   if(g_signal.active)
      return false;                                  // a proposal is already pending
   if(CountSymbolPositions() >= InpMaxOpenTrades)
      return false;                                  // exposure cap
   if(g_lastSignalBar > 0 &&
      iTime(_Symbol, PERIOD_M5, 0) <
      g_lastSignalBar + (datetime)(InpSignalCooldownBars * PeriodSeconds(PERIOD_M5)))
      return false;                                  // cooldown after last signal
   if(g_regime == MARKET_UNCLEAR)
      return false;                                  // ambiguous structure
   if(!FiltersOK())
      return false;                                  // spread / volatility filters
   return true;
  }

//+------------------------------------------------------------------+
//| Expire or invalidate the pending proposal                        |
//+------------------------------------------------------------------+
void CheckSignalLifetime()
  {
   if(!g_signal.active)
      return;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   bool invalidated = (g_signal.direction > 0 && bid <= g_signal.sl) ||
                      (g_signal.direction < 0 && ask >= g_signal.sl);
   bool expired = (TimeCurrent() > g_signal.expiry);

   if(expired || invalidated)
     {
      g_signal.active = false;
      g_signalStatus  = invalidated ? "INVALIDATED" : "EXPIRED";
      ClearSignalDrawings();
      ShowConfirmButtons(false);
     }
  }

//+------------------------------------------------------------------+
//| A qualified setup was found. Hybrid confidence execution:        |
//|   min..auto-1 : information only (alert, push, draw, shot, CSV)  |
//|   auto+ elite : Semi-Auto -> EXECUTE/SKIP buttons,               |
//|                 Full Auto -> automatic execution                 |
//| Signal-Only mode never trades, regardless of confidence.         |
//+------------------------------------------------------------------+
void OnSignalFound()
  {
   g_lastSignalBar = g_signal.barTime;
   g_cntSignals++;

   g_signalStatus = StringFormat("%s %d/100 %s @%s",
                                 (g_signal.direction > 0) ? "BUY" : "SELL",
                                 g_signal.confidence,
                                 ConfTierName(g_signal.confidence),
                                 DoubleToString(g_signal.entry, _Digits));
   DrawSignalObjects(g_signal);
   NotifySignal(g_signal);
   g_lastShotFile = CaptureSignalScreenshot(g_signal);

   string decision = "WAITING";
   bool elite = (g_signal.confidence >= InpAutoExecutionConfidence);

   if(elite && g_eaMode == MODE_FULL_AUTO)
     {
      if(ExecuteSignal(g_signal))
        {
         g_signal.active   = false;
         g_signal.executed = true;
         g_cntAuto++;
         decision        = "AUTO_EXECUTED";
         g_signalStatus += " AUTO-EXEC";
        }
      else
         g_signalStatus += " EXEC FAILED";
     }
   else if(elite && g_eaMode == MODE_SEMI_AUTO)
     {
      ShowConfirmButtons(true);
      g_signalStatus += " CONFIRM?";
     }
   // medium/strong tiers (and Signal-Only mode at any tier) are
   // information only: the user decides manually

   LogSignal(g_signal, decision, g_lastShotFile);
  }

//+------------------------------------------------------------------+
//| Chart events: dashboard buttons                                  |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam,
                  const double &dparam, const string &sparam)
  {
   if(id != CHARTEVENT_OBJECT_CLICK)
      return;

   if(sparam == BTN_MODE)
     {
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      if(!g_isTester)
        {
         g_eaMode = (ENUM_EA_MODE)(((int)g_eaMode + 1) % 3);
         Print("EA mode switched to ", ModeName(g_eaMode));
         // dismiss any pending confirmation if we left semi-auto
         if(g_eaMode != MODE_SEMI_AUTO)
            ShowConfirmButtons(false);
        }
      DashboardUpdate();
     }
   else if(sparam == BTN_EXEC)
     {
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      if(g_signal.active && !g_signal.executed)
        {
         if(ExecuteSignal(g_signal))
           {
            g_signal.active   = false;
            g_signal.executed = true;
            g_cntExecuted++;
            g_signalStatus   += " EXECUTED";
            LogSignal(g_signal, "EXECUTED", g_lastShotFile);
           }
        }
      ShowConfirmButtons(false);
      DashboardUpdate();
     }
   else if(sparam == BTN_SKIP)
     {
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      if(g_signal.active)
        {
         g_signal.active = false;
         g_cntSkipped++;
         g_signalStatus  = "DISMISSED BY USER";
         LogSignal(g_signal, "SKIPPED", g_lastShotFile);
         ClearSignalDrawings();
        }
      ShowConfirmButtons(false);
      DashboardUpdate();
     }
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Custom optimization criterion implementing the quant ranking:    |
//|   40% Profit Factor + 25% Drawdown Stability +                   |
//|   20% Sharpe Ratio  + 15% Expectancy                             |
//| Hard gates (score = 0 when violated):                            |
//|   trades >= 30, win rate >= 45%, PF >= 1.50,                     |
//|   max equity DD <= 10%, recovery factor >= 2.00                  |
//| After a single (non-optimization) run the Monte Carlo stability  |
//| analysis also executes and writes montecarlo_report.csv.         |
//+------------------------------------------------------------------+
double OnTester()
  {
   // Monte Carlo runs regardless of the gate outcome, but never
   // during optimization passes (file I/O would slow the agents)
   if(!(bool)MQLInfoInteger(MQL_OPTIMIZATION))
      RunMonteCarlo();

   double trades = TesterStatistics(STAT_TRADES);
   if(trades < 30.0)
      return 0.0;                                // statistically meaningless

   double pf      = TesterStatistics(STAT_PROFIT_FACTOR);
   double winRate = TesterStatistics(STAT_PROFIT_TRADES) / trades * 100.0;
   double ddPct   = TesterStatistics(STAT_EQUITY_DDREL_PERCENT);
   double rf      = TesterStatistics(STAT_RECOVERY_FACTOR);
   double sharpe  = TesterStatistics(STAT_SHARPE_RATIO);
   double expect  = TesterStatistics(STAT_EXPECTED_PAYOFF);
   double deposit = TesterStatistics(STAT_INITIAL_DEPOSIT);

   bool pass = (winRate >= 45.0 && pf >= 1.50 && ddPct <= 10.0 && rf >= 2.00);
   PrintFormat("Quant gate %s: trades=%.0f WR=%.1f%% PF=%.2f DD=%.1f%% RF=%.2f Sharpe=%.2f Exp=%.2f",
               pass ? "PASS" : "FAIL", trades, winRate, pf, ddPct, rf, sharpe, expect);
   if(!pass)
      return 0.0;

   // normalized component scores
   double pfScore  = MathMin(pf / 3.0, 1.0) * 40.0;             // PF 3.0 = full marks
   double ddScore  = MathMax(0.0, (10.0 - ddPct) / 10.0) * 25.0; // lower DD = higher score
   double shScore  = MathMin(MathMax(sharpe, 0.0) / 2.0, 1.0) * 20.0; // Sharpe 2.0 = full
   double expScore = 0.0;
   if(deposit > 0.0)                                            // 0.5% of deposit per trade = full
      expScore = MathMin(MathMax(expect, 0.0) / (deposit * 0.005), 1.0) * 15.0;

   double score = pfScore + ddScore + shScore + expScore;
   PrintFormat("Quant score %.1f (PF %.1f + DD %.1f + Sharpe %.1f + Exp %.1f)",
               score, pfScore, ddScore, shScore, expScore);
   return score;
  }
//+------------------------------------------------------------------+
