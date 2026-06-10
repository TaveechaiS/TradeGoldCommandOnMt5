//+------------------------------------------------------------------+
//|                                                      Signals.mqh |
//|  XAUUSD Hybrid EA - setup detection and confidence scoring       |
//|                                                                  |
//| Confidence model (max 100):                                      |
//|   Alignment / setup context ........ 0-30                        |
//|   ADX strength (regime fit) ........ 0-20                        |
//|   RSI confirmation ................. 0-20                        |
//|   ATR / volatility confirmation .... 0-15                        |
//|   Candle / breakout quality ........ 0-15                        |
//| Weights are deliberately simple and easy to re-balance.          |
//+------------------------------------------------------------------+
#ifndef XHE_SIGNALS_MQH
#define XHE_SIGNALS_MQH

//+------------------------------------------------------------------+
//| Fill a SSignal with entry / SL / TP for the requested direction. |
//| SL is ATR(M15)-based with a fixed-point fallback, clamped to     |
//| user limits and the broker stops level.                          |
//+------------------------------------------------------------------+
bool BuildSignal(const int direction, const ENUM_MARKET_MODE mode,
                 const int confidence, const string reason, SSignal &s)
  {
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(ask <= 0.0 || bid <= 0.0)
      return false;
   double price = (direction > 0) ? ask : bid;

   //--- ATR-based SL distance with fixed fallback
   double atr  = Ind(hM15_ATR, 0, 1);
   double dist = (atr == EMPTY_VALUE || atr <= 0.0)
                 ? InpFixedSLPoints * _Point
                 : InpATRSLMult * atr;

   //--- clamp: user min/max and broker stops level (+ spread headroom)
   long   stops   = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   double minDist = MathMax((double)InpMinSLPoints, (double)stops + SpreadPoints()) * _Point;
   double maxDist = MathMax((double)InpMaxSLPoints * _Point, minDist);
   dist = MathMax(minDist, MathMin(dist, maxDist));

   double rr = RRValue(InpRRMode);

   s.active     = true;
   s.executed   = false;
   s.direction  = direction;
   s.entry      = Norm(price);
   s.sl         = Norm(price - direction * dist);
   s.tp         = Norm(price + direction * dist * rr);
   s.rr         = rr;
   s.confidence = (int)MathMin((double)confidence, 100.0);
   s.reason     = reason;
   s.mode       = mode;
   s.barTime    = iTime(_Symbol, PERIOD_M5, 0);
   s.expiry     = TimeCurrent() + (datetime)(InpSignalExpiryBars * PeriodSeconds(PERIOD_M5));
   return true;
  }

//+------------------------------------------------------------------+
//| TREND module: H1 bias + M5 pullback to EMA20 + trigger candle    |
//+------------------------------------------------------------------+
bool TryTrendSignal(SSignal &s)
  {
   if(!InpEnableTrend)
      return false;

   double ema50  = Ind(hH1_EMA50,  0, 1);
   double ema200 = Ind(hH1_EMA200, 0, 1);
   double rsiH1  = Ind(hH1_RSI,    0, 1);
   double adx    = Ind(hH1_ADX, MAIN_LINE, 1);
   double ema20  = Ind(hM5_EMA20,  0, 1);
   double atr5   = Ind(hM5_ATR,    0, 1);
   double rsi15  = Ind(hM15_RSI,   0, 1);
   if(ema50 == EMPTY_VALUE || ema200 == EMPTY_VALUE || rsiH1 == EMPTY_VALUE ||
      adx == EMPTY_VALUE || ema20 == EMPTY_VALUE || rsi15 == EMPTY_VALUE ||
      atr5 == EMPTY_VALUE || atr5 <= 0.0)
      return false;

   double o1 = iOpen(_Symbol, PERIOD_M5, 1), c1 = iClose(_Symbol, PERIOD_M5, 1);
   double l1 = iLow (_Symbol, PERIOD_M5, 1), l2 = iLow  (_Symbol, PERIOD_M5, 2);
   double h1 = iHigh(_Symbol, PERIOD_M5, 1), h2 = iHigh (_Symbol, PERIOD_M5, 2);
   if(o1 == 0.0)
      return false;

   int    dir    = 0;
   bool   engulf = false, strong = false;
   string setup  = "";

   if(ema50 > ema200 && rsiH1 > InpRSIBuyMin)
     {
      // pullback: a recent low came close to (or under) the M5 EMA20,
      // and the last bar closed back above it
      bool pullback = (MathMin(l1, l2) <= ema20 + InpPullbackATR * atr5) && (c1 > ema20);
      engulf = BullishEngulfing(PERIOD_M5);
      strong = StrongBullCandle(PERIOD_M5, atr5);
      if(pullback && (engulf || strong))
        {
         dir   = 1;
         setup = engulf ? "bullish engulfing" : "strong breakout candle";
        }
     }
   else if(ema50 < ema200 && rsiH1 < InpRSISellMax)
     {
      bool pullback = (MathMax(h1, h2) >= ema20 - InpPullbackATR * atr5) && (c1 < ema20);
      engulf = BearishEngulfing(PERIOD_M5);
      strong = StrongBearCandle(PERIOD_M5, atr5);
      if(pullback && (engulf || strong))
        {
         dir   = -1;
         setup = engulf ? "bearish engulfing" : "strong breakdown candle";
        }
     }
   if(dir == 0)
      return false;

   //--- confidence -------------------------------------------------
   int cAlign = 15;                                          // H1 EMA stack confirmed
   if((dir > 0 && rsi15 > 50.0) || (dir < 0 && rsi15 < 50.0))
      cAlign += 10;                                          // M15 momentum agrees
   double pbDist = (dir > 0) ? MathAbs(MathMin(l1, l2) - ema20)
                             : MathAbs(MathMax(h1, h2) - ema20);
   if(pbDist <= 0.25 * atr5)
      cAlign += 5;                                           // clean tag of the EMA

   int cAdx = ScoreClamp(10.0 + (adx - InpADXTrendMin) * 2.0, 20);
   int cRsi = ScoreClamp((dir > 0) ? (rsiH1 - InpRSIBuyMin) * 2.0
                                   : (InpRSISellMax - rsiH1) * 2.0, 20);

   int cAtr = (atr5 / _Point >= InpMinATRPoints) ? 10 : 0;
   double atrPrev = Ind(hM5_ATR, 0, 3);
   if(atrPrev != EMPTY_VALUE && atr5 > atrPrev)
      cAtr += 5;                                             // volatility picking up

   int cSetup = (engulf && strong) ? 15 : (strong ? 12 : 10);

   int conf = cAlign + cAdx + cRsi + cAtr + cSetup;
   string reason = StringFormat(
      "Trend %s: H1 EMA50 %s EMA200, ADX %.1f, H1 RSI %.1f, M5 pullback to EMA20 + %s",
      (dir > 0) ? "BUY" : "SELL", (dir > 0) ? ">" : "<", adx, rsiH1, setup);

   return BuildSignal(dir, MARKET_TREND, conf, reason, s);
  }

//+------------------------------------------------------------------+
//| RANGE module: RSI extreme inside an ATR S/R zone + engulfing     |
//+------------------------------------------------------------------+
bool TryRangeSignal(SSignal &s)
  {
   if(!InpEnableRange || !g_srValid)
      return false;

   double rsi5  = Ind(hM5_RSI,  0, 1);
   double atr5  = Ind(hM5_ATR,  0, 1);
   double atr15 = Ind(hM15_ATR, 0, 1);
   double adx   = Ind(hH1_ADX, MAIN_LINE, 1);
   if(rsi5 == EMPTY_VALUE || adx == EMPTY_VALUE || atr15 == EMPTY_VALUE ||
      atr5 == EMPTY_VALUE || atr5 <= 0.0 || atr15 <= 0.0)
      return false;

   double l1 = iLow (_Symbol, PERIOD_M5, 1);
   double h1 = iHigh(_Symbol, PERIOD_M5, 1);
   double o1 = iOpen(_Symbol, PERIOD_M5, 1);
   double c1 = iClose(_Symbol, PERIOD_M5, 1);
   if(o1 == 0.0)
      return false;

   int dir = 0;
   if(rsi5 <= InpRSIOversold && l1 <= g_srSupTop && BullishEngulfing(PERIOD_M5))
      dir = 1;
   else if(rsi5 >= InpRSIOverbought && h1 >= g_srResBot && BearishEngulfing(PERIOD_M5))
      dir = -1;
   if(dir == 0)
      return false;

   //--- confidence -------------------------------------------------
   double zoneW = InpZoneATRMult * atr15;
   double depth = (dir > 0) ? (g_srSupTop - l1) / zoneW
                            : (h1 - g_srResBot) / zoneW;     // how deep into the zone
   int cAlign = ScoreClamp(15.0 + depth * 15.0, 30);
   int cAdx   = ScoreClamp((InpADXTrendMin - adx) * 3.0, 20); // quieter = better reversion
   int cRsi   = ScoreClamp((dir > 0) ? (InpRSIOversold - rsi5) * 2.0 + 10.0
                                     : (rsi5 - InpRSIOverbought) * 2.0 + 10.0, 20);
   int cAtr   = (atr5 / _Point >= InpMinATRPoints) ? 15 : 5;
   double body = MathAbs(c1 - o1);
   int cSetup = (body >= 0.5 * atr5) ? 15 : 10;              // decisive engulfing body

   int conf = cAlign + cAdx + cRsi + cAtr + cSetup;
   string reason = StringFormat(
      "Range %s reversal: M5 RSI %.1f at ATR %s zone + %s engulfing (ADX %.1f)",
      (dir > 0) ? "BUY" : "SELL", rsi5,
      (dir > 0) ? "support" : "resistance",
      (dir > 0) ? "bullish" : "bearish", adx);

   return BuildSignal(dir, MARKET_RANGE, conf, reason, s);
  }

//+------------------------------------------------------------------+
//| BREAKOUT module: M15 close beyond the Asian range with ATR       |
//| expansion and an RSI momentum filter. One attempt per side/day.  |
//+------------------------------------------------------------------+
bool TryBreakoutSignal(SSignal &s)
  {
   if(!InpEnableBreakout || !g_asiaValid || !InBreakoutWindow())
      return false;

   double c15 = iClose(_Symbol, PERIOD_M15, 1);
   if(c15 == 0.0)
      return false;

   double atr15  = Ind(hM15_ATR, 0, 1);
   double atrAvg = IndAvg(hM15_ATR, 0, 2, 20);
   double rsi15  = Ind(hM15_RSI, 0, 1);
   if(atr15 == EMPTY_VALUE || atrAvg == EMPTY_VALUE || rsi15 == EMPTY_VALUE ||
      atrAvg <= 0.0 || atr15 <= 0.0)
      return false;

   double expansion = atr15 / atrAvg;
   if(expansion < InpATRExpansion)
      return false;                            // no momentum behind the move

   int dir = 0;
   // RSI must show momentum but not blow-off exhaustion; the close must not
   // already be more than 1 ATR beyond the range (no chasing)
   if(!g_boDoneBuy && c15 > g_asiaHigh &&
      (c15 - g_asiaHigh) <= 1.0 * atr15 &&
      rsi15 > InpRSIBuyMin && rsi15 < 85.0)
      dir = 1;
   else if(!g_boDoneSell && c15 < g_asiaLow &&
      (g_asiaLow - c15) <= 1.0 * atr15 &&
      rsi15 < InpRSISellMax && rsi15 > 15.0)
      dir = -1;
   if(dir == 0)
      return false;

   //--- confidence -------------------------------------------------
   double width = g_asiaHigh - g_asiaLow;
   double wAtr  = width / atr15;
   int cRange = (wAtr >= 2.0 && wAtr <= 8.0) ? 30 : 15;      // well-formed session range

   double adxNow  = Ind(hH1_ADX, MAIN_LINE, 1);
   double adxPrev = Ind(hH1_ADX, MAIN_LINE, 3);
   int cAdx = (adxNow != EMPTY_VALUE && adxPrev != EMPTY_VALUE && adxNow > adxPrev) ? 20 : 10;

   int cRsi = ScoreClamp((dir > 0) ? (rsi15 - InpRSIBuyMin) * 2.0
                                   : (InpRSISellMax - rsi15) * 2.0, 20);
   int cAtr = ScoreClamp((expansion - 1.0) * 50.0, 15);

   double beyond = (dir > 0) ? (c15 - g_asiaHigh) : (g_asiaLow - c15);
   int cQual = (beyond >= 0.25 * atr15) ? 15 : 8;            // decisive close outside

   int conf = cRange + cAdx + cRsi + cAtr + cQual;
   string reason = StringFormat(
      "Asian range breakout %s (range %.0f pts, ATR x%.2f, M15 RSI %.1f)",
      (dir > 0) ? "UP" : "DOWN", width / _Point, expansion, rsi15);

   if(!BuildSignal(dir, MARKET_BREAKOUT, conf, reason, s))
      return false;

   // only the first, cleanest break of each side counts today -
   // even a low-confidence attempt consumes the side
   if(dir > 0) g_boDoneBuy  = true;
   else        g_boDoneSell = true;
   g_regime = MARKET_BREAKOUT;
   return true;
  }

//+------------------------------------------------------------------+
//| Try all modules in priority order: breakout > trend > range      |
//+------------------------------------------------------------------+
bool EvaluateSignals(SSignal &s)
  {
   if(TryBreakoutSignal(s))
      return true;
   if(g_regime == MARKET_TREND && TryTrendSignal(s))
      return true;
   if(g_regime == MARKET_RANGE && TryRangeSignal(s))
      return true;
   return false;
  }

#endif // XHE_SIGNALS_MQH
