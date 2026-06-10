//+------------------------------------------------------------------+
//|                                                       Regime.mqh |
//|  XAUUSD Hybrid EA - market regime detection and zone discovery   |
//+------------------------------------------------------------------+
#ifndef XHE_REGIME_MQH
#define XHE_REGIME_MQH

//+------------------------------------------------------------------+
//| Classify the market on H1: TREND / RANGE / UNCLEAR               |
//|                                                                  |
//| TREND requires both a strong ADX and a clearly sloping EMA50.    |
//| A strong ADX with a flat EMA50 is treated as UNCLEAR (the spec   |
//| asks the EA to stand aside when structure is ambiguous).         |
//+------------------------------------------------------------------+
ENUM_MARKET_MODE DetectRegime()
  {
   double adx = Ind(hH1_ADX, MAIN_LINE, 1);
   if(adx == EMPTY_VALUE)
      return MARKET_UNCLEAR;

   if(adx >= InpADXTrendMin)
     {
      double emaNow  = Ind(hH1_EMA50, 0, 1);
      double emaPast = Ind(hH1_EMA50, 0, 6);   // ~5 hours back
      double atrH1   = Ind(hH1_ATR, 0, 1);
      if(emaNow == EMPTY_VALUE || emaPast == EMPTY_VALUE ||
         atrH1 == EMPTY_VALUE || atrH1 <= 0.0)
         return MARKET_UNCLEAR;
      // EMA50 direction is "clear" when it moved at least 10% of ATR(H1)
      if(MathAbs(emaNow - emaPast) >= 0.10 * atrH1)
         return MARKET_TREND;
      return MARKET_UNCLEAR;
     }
   return MARKET_RANGE;
  }

//+------------------------------------------------------------------+
//| Detect today's Asian session range from M15 bars.                |
//| Called on every new M15 bar; becomes valid once the session has  |
//| finished and the range width is sane.                            |
//+------------------------------------------------------------------+
void UpdateAsianRange()
  {
   g_asiaValid = false;

   datetime day = iTime(_Symbol, PERIOD_D1, 0);
   if(day == 0)
      return;
   datetime tStart = day + (datetime)(InpAsiaStartHour * 3600);
   datetime tEnd   = day + (datetime)(InpAsiaEndHour   * 3600);
   if(TimeCurrent() < tEnd)
      return;                                   // session not finished yet

   int sStart = iBarShift(_Symbol, PERIOD_M15, tStart);
   int sEnd   = iBarShift(_Symbol, PERIOD_M15, tEnd);
   if(sStart < 0 || sEnd < 0 || sStart <= sEnd)
      return;

   // bars strictly inside [tStart, tEnd): from sStart down to sEnd+1
   int count = sStart - sEnd;
   int iH = iHighest(_Symbol, PERIOD_M15, MODE_HIGH, count, sEnd + 1);
   int iL = iLowest (_Symbol, PERIOD_M15, MODE_LOW,  count, sEnd + 1);
   if(iH < 0 || iL < 0)
      return;

   double hi = iHigh(_Symbol, PERIOD_M15, iH);
   double lo = iLow (_Symbol, PERIOD_M15, iL);

   double atr = Ind(hM15_ATR, 0, 1);
   if(atr == EMPTY_VALUE || atr <= 0.0)
      return;

   // reject degenerate (too narrow) or chaotic (too wide) sessions
   double width = hi - lo;
   if(width < 1.0 * atr || width > 12.0 * atr)
      return;

   g_asiaHigh  = hi;
   g_asiaLow   = lo;
   g_asiaValid = true;

   DrawAsiaZone(tStart, tEnd, hi, lo);
  }

//+------------------------------------------------------------------+
//| Compute ATR-based support / resistance zones for range mode.     |
//| Resistance zone hangs below the lookback high, support zone      |
//| sits above the lookback low; width = InpZoneATRMult x ATR(M15).  |
//+------------------------------------------------------------------+
void UpdateSRZones()
  {
   g_srValid = false;

   double atr = Ind(hM15_ATR, 0, 1);
   if(atr == EMPTY_VALUE || atr <= 0.0)
      return;

   int iH = iHighest(_Symbol, PERIOD_M15, MODE_HIGH, InpRangeLookback, 1);
   int iL = iLowest (_Symbol, PERIOD_M15, MODE_LOW,  InpRangeLookback, 1);
   if(iH < 0 || iL < 0)
      return;

   double w = InpZoneATRMult * atr;
   g_srResTop = iHigh(_Symbol, PERIOD_M15, iH);
   g_srResBot = g_srResTop - w;
   g_srSupBot = iLow(_Symbol, PERIOD_M15, iL);
   g_srSupTop = g_srSupBot + w;

   // if zones overlap the range is too tight to mean-revert inside
   if(g_srResBot <= g_srSupTop)
      return;

   g_srValid = true;
   if(g_regime == MARKET_RANGE)
      DrawSRZones();
  }

//+------------------------------------------------------------------+
//| True while breakout signals are allowed today (after the Asian   |
//| session, before the cutoff hour)                                 |
//+------------------------------------------------------------------+
bool InBreakoutWindow()
  {
   if(g_curDay == 0)
      return false;
   datetime tEnd = g_curDay + (datetime)(InpAsiaEndHour       * 3600);
   datetime tCut = g_curDay + (datetime)(InpBreakoutCutoffHour * 3600);
   datetime now  = TimeCurrent();
   return (now >= tEnd && now <= tCut);
  }

#endif // XHE_REGIME_MQH
