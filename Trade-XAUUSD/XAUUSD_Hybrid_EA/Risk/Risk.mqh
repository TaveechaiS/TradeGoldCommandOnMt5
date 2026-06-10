//+------------------------------------------------------------------+
//|                                                         Risk.mqh |
//|   XAUUSD Hybrid EA - lot sizing, daily protection, filters       |
//+------------------------------------------------------------------+
#ifndef XHE_RISK_MQH
#define XHE_RISK_MQH

//+------------------------------------------------------------------+
//| Balance-based growth model (capital preservation first)          |
//+------------------------------------------------------------------+
double GrowthModelLot(const double balance)
  {
   if(balance < 100.0)  return 0.01;
   if(balance < 200.0)  return 0.02;
   if(balance < 300.0)  return 0.03;
   if(balance <= 500.0) return 0.04;
   return 0.05;
  }

//+------------------------------------------------------------------+
//| Clamp and round a lot to broker constraints and the user cap     |
//+------------------------------------------------------------------+
double NormalizeLot(double lot)
  {
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double step   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(step <= 0.0)
      step = 0.01;
   lot = MathMin(lot, MathMin(maxLot, InpMaxLot));
   lot = MathMax(lot, minLot);
   lot = MathFloor(lot / step + 0.5) * step;
   return NormalizeDouble(lot, 2);
  }

//+------------------------------------------------------------------+
//| The lot that would be used for the next trade                    |
//+------------------------------------------------------------------+
double DetermineLot()
  {
   double lot = InpUseGrowthModel
                ? GrowthModelLot(AccountInfoDouble(ACCOUNT_BALANCE))
                : InpFixedLot;
   return NormalizeLot(lot);
  }

//+------------------------------------------------------------------+
//| Roll the daily state on a new trading day (or force at init)     |
//+------------------------------------------------------------------+
void ResetDailyState(const bool force)
  {
   datetime day = iTime(_Symbol, PERIOD_D1, 0);
   if(!force && (day == 0 || day == g_curDay))
      return;

   g_curDay          = day;
   g_dayStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
   g_dailyPL         = 0.0;
   g_consecLosses    = 0;
   g_paused          = false;
   g_pauseReason     = "";
   g_asiaValid       = false;
   g_boDoneBuy       = false;
   g_boDoneSell      = false;
   g_signalStatus    = "NONE";
   g_cntSignals      = 0;
   g_cntExecuted     = 0;
   g_cntSkipped      = 0;
   g_cntAuto         = 0;
  }

//+------------------------------------------------------------------+
//| Scan today's closed deals on this symbol:                        |
//| total closed P/L and the current streak of consecutive losses    |
//+------------------------------------------------------------------+
void ScanTodayDeals(double &closedPL, int &consecLosses)
  {
   closedPL     = 0.0;
   consecLosses = 0;
   if(g_curDay == 0)
      return;
   if(!HistorySelect(g_curDay, TimeCurrent() + 60))
      return;

   double profits[];
   int    n     = 0;
   int    total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
     {
      ulong tk = HistoryDealGetTicket(i);
      if(tk == 0)
         continue;
      if(HistoryDealGetString(tk, DEAL_SYMBOL) != _Symbol)
         continue;
      long entry = HistoryDealGetInteger(tk, DEAL_ENTRY);
      if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_INOUT && entry != DEAL_ENTRY_OUT_BY)
         continue;
      double p = HistoryDealGetDouble(tk, DEAL_PROFIT)
               + HistoryDealGetDouble(tk, DEAL_SWAP)
               + HistoryDealGetDouble(tk, DEAL_COMMISSION);
      closedPL += p;
      n++;
      ArrayResize(profits, n);
      profits[n - 1] = p;
     }

   // count losses backwards from the most recent closed deal
   for(int i = n - 1; i >= 0; i--)
     {
      if(profits[i] < -0.005)
         consecLosses++;
      else
         break;
     }
  }

//+------------------------------------------------------------------+
//| Floating P/L of all open positions on this symbol                |
//+------------------------------------------------------------------+
double SymbolFloatingPL()
  {
   double pl = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong tk = PositionGetTicket(i);
      if(tk == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;
      pl += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
     }
   return pl;
  }

//+------------------------------------------------------------------+
//| Refresh daily P/L, loss streak and the protection pause flag     |
//+------------------------------------------------------------------+
void UpdateProtection()
  {
   double closed = 0.0;
   int    consec = 0;
   ScanTodayDeals(closed, consec);
   g_consecLosses = consec;
   g_dailyPL      = closed + SymbolFloatingPL();

   if(g_dayStartBalance <= 0.0)
      return;

   double lossPct = -g_dailyPL / g_dayStartBalance * 100.0;
   if(lossPct >= InpMaxDailyLossPct)
     {
      g_paused      = true;
      g_pauseReason = StringFormat("Daily loss %.1f%% >= %.1f%%", lossPct, InpMaxDailyLossPct);
     }
   else if(g_consecLosses >= InpMaxConsecLosses)
     {
      g_paused      = true;
      g_pauseReason = StringFormat("%d consecutive losses", g_consecLosses);
     }
   else
     {
      g_paused      = false;
      g_pauseReason = "";
     }
  }

//+------------------------------------------------------------------+
//| Market quality filters: spread and volatility floor              |
//+------------------------------------------------------------------+
bool FiltersOK()
  {
   if(SpreadPoints() > InpMaxSpreadPoints)
     {
      g_statusNote = "Spread too high";
      return false;
     }
   double atr = Ind(hM5_ATR, 0, 1);
   if(atr == EMPTY_VALUE || atr / _Point < InpMinATRPoints)
     {
      g_statusNote = "ATR too low";
      return false;
     }
   g_statusNote = "";
   return true;
  }

#endif // XHE_RISK_MQH
