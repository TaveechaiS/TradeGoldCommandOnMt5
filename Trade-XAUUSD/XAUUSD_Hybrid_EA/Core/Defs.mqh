//+------------------------------------------------------------------+
//|                                                         Defs.mqh |
//|        XAUUSD Hybrid EA - core types, enums and global state     |
//|                                                                  |
//| This file contains everything that the other modules share:     |
//| enumerations, the signal structure, global runtime state and    |
//| a couple of tiny utilities that have no other natural home.     |
//+------------------------------------------------------------------+
#ifndef XHE_DEFS_MQH
#define XHE_DEFS_MQH

//--- prefix used by every chart object the EA creates (one-call cleanup)
#define XHE_PREFIX "XHE_"

//+------------------------------------------------------------------+
//| Operating mode of the EA                                         |
//+------------------------------------------------------------------+
enum ENUM_EA_MODE
  {
   MODE_SIGNAL_ONLY = 0,   // Signal Only (manual execution)
   MODE_SEMI_AUTO   = 1,   // Semi-Automatic (one-click confirm)
   MODE_FULL_AUTO   = 2    // Fully Automatic (demo validation)
  };

//+------------------------------------------------------------------+
//| Detected market regime                                           |
//+------------------------------------------------------------------+
enum ENUM_MARKET_MODE
  {
   MARKET_UNCLEAR  = 0,    // Unclear / warming up - stand aside
   MARKET_TREND    = 1,    // Trending (H1 ADX above threshold, clear slope)
   MARKET_RANGE    = 2,    // Ranging - mean reversion conditions
   MARKET_BREAKOUT = 3     // Asian session breakout in progress
  };

//+------------------------------------------------------------------+
//| Selectable risk:reward profiles (optimize this input)            |
//+------------------------------------------------------------------+
enum ENUM_RR_MODE
  {
   RR_1_0 = 0,             // 1 : 1.0
   RR_1_5 = 1,             // 1 : 1.5
   RR_2_0 = 2,             // 1 : 2.0
   RR_3_0 = 3              // 1 : 3.0
  };

//+------------------------------------------------------------------+
//| A fully described trade setup                                    |
//+------------------------------------------------------------------+
struct SSignal
  {
   bool              active;       // a setup is currently proposed
   bool              executed;     // setup has been turned into a position
   int               direction;    // +1 buy / -1 sell
   double            entry;        // proposed entry price
   double            sl;           // stop loss price
   double            tp;           // take profit price
   double            rr;           // risk:reward used for the TP
   int               confidence;   // 0..100 quality score
   string            reason;       // human readable explanation
   ENUM_MARKET_MODE  mode;         // regime that produced the setup
   datetime          barTime;      // M5 bar that produced the setup
   datetime          expiry;       // setup is invalid after this time
  };

//+------------------------------------------------------------------+
//| Global runtime state                                             |
//+------------------------------------------------------------------+
ENUM_EA_MODE     g_eaMode       = MODE_SIGNAL_ONLY; // current (runtime) mode
bool             g_isTester     = false;            // running in strategy tester
bool             g_uiEnabled    = true;             // chart objects allowed
SSignal          g_signal;                          // current proposed setup
string           g_signalStatus = "NONE";           // dashboard signal line
string           g_statusNote   = "";               // dashboard status line
ENUM_MARKET_MODE g_regime       = MARKET_UNCLEAR;   // last detected regime

datetime         g_lastM5Bar    = 0;                // new-bar detection (M5)
datetime         g_lastM15Bar   = 0;                // new-bar detection (M15)
datetime         g_lastSignalBar= 0;                // M5 bar of the last signal

//--- daily protection state
datetime         g_curDay          = 0;             // open time of current D1 bar
double           g_dayStartBalance = 0.0;           // balance at start of day
double           g_dailyPL         = 0.0;           // closed + floating P/L today
int              g_consecLosses    = 0;             // consecutive losses today
bool             g_paused          = false;         // protection pause flag
string           g_pauseReason     = "";            // why the EA is paused

//--- Asian session range / breakout state
bool             g_asiaValid  = false;
double           g_asiaHigh   = 0.0;
double           g_asiaLow    = 0.0;
bool             g_boDoneBuy  = false;              // one breakout attempt per side/day
bool             g_boDoneSell = false;

//--- range-mode ATR support/resistance zones (computed on M15)
bool             g_srValid  = false;
double           g_srResTop = 0.0, g_srResBot = 0.0;
double           g_srSupTop = 0.0, g_srSupBot = 0.0;

//--- Phase 1.5: analytics state (counters reset daily)
int              g_cntSignals  = 0;       // qualified signals today
int              g_cntExecuted = 0;       // manually confirmed (EXECUTE button)
int              g_cntSkipped  = 0;       // dismissed (SKIP button)
int              g_cntAuto     = 0;       // auto-executed (full auto, elite conf)
string           g_mcStatus    = "N/A";   // last Monte Carlo verdict
string           g_lastShotFile= "";      // screenshot of the current signal
bool             g_journalEnabled = false;// CSV journal active this session
bool             g_journalOK      = true; // last journal write succeeded

//+------------------------------------------------------------------+
//| Map the RR enum onto its numeric value                           |
//+------------------------------------------------------------------+
double RRValue(const ENUM_RR_MODE m)
  {
   switch(m)
     {
      case RR_1_0: return 1.0;
      case RR_1_5: return 1.5;
      case RR_2_0: return 2.0;
      default:     return 3.0;
     }
  }

//+------------------------------------------------------------------+
//| Reset a signal structure to the empty state                      |
//+------------------------------------------------------------------+
void SignalReset(SSignal &s)
  {
   s.active     = false;
   s.executed   = false;
   s.direction  = 0;
   s.entry      = 0.0;
   s.sl         = 0.0;
   s.tp         = 0.0;
   s.rr         = 0.0;
   s.confidence = 0;
   s.reason     = "";
   s.mode       = MARKET_UNCLEAR;
   s.barTime    = 0;
   s.expiry     = 0;
  }

//+------------------------------------------------------------------+
//| Current spread in points                                         |
//+------------------------------------------------------------------+
double SpreadPoints()
  {
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(ask <= 0.0 || bid <= 0.0 || _Point <= 0.0)
      return 0.0;
   return (ask - bid) / _Point;
  }

//+------------------------------------------------------------------+
//| Normalize a price to symbol digits                               |
//+------------------------------------------------------------------+
double Norm(const double price)
  {
   return NormalizeDouble(price, _Digits);
  }

//+------------------------------------------------------------------+
//| Clamp a raw score into [0 .. maxScore]                           |
//+------------------------------------------------------------------+
int ScoreClamp(const double value, const int maxScore)
  {
   return (int)MathRound(MathMax(0.0, MathMin(value, (double)maxScore)));
  }

//+------------------------------------------------------------------+
//| Confidence tier per the hybrid execution policy                  |
//| 70-79 Medium / 80-84 Strong / 85-100 Elite                       |
//+------------------------------------------------------------------+
string ConfTierName(const int conf)
  {
   if(conf >= 85) return "ELITE";
   if(conf >= 80) return "STRONG";
   return "MEDIUM";
  }

color ConfTierColor(const int conf)
  {
   if(conf >= 85) return clrLime;
   if(conf >= 80) return clrOrange;
   return clrKhaki;
  }

//+------------------------------------------------------------------+
//| New bar detector for an arbitrary timeframe                      |
//+------------------------------------------------------------------+
bool IsNewBar(const ENUM_TIMEFRAMES tf, datetime &lastBarTime)
  {
   datetime t = iTime(_Symbol, tf, 0);
   if(t == 0 || t == lastBarTime)
      return false;
   lastBarTime = t;
   return true;
  }

#endif // XHE_DEFS_MQH
