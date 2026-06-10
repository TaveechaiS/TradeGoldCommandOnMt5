//+------------------------------------------------------------------+
//|                                                 TradeManager.mqh |
//|  XAUUSD Hybrid EA - order execution, breakeven and trailing      |
//+------------------------------------------------------------------+
#ifndef XHE_TRADEMANAGER_MQH
#define XHE_TRADEMANAGER_MQH

#include <Trade\Trade.mqh>

CTrade g_trade;

//+------------------------------------------------------------------+
//| One-time trade object setup                                      |
//+------------------------------------------------------------------+
void TradeInit()
  {
   g_trade.SetExpertMagicNumber((ulong)InpMagic);
   g_trade.SetDeviationInPoints(50);
   g_trade.SetTypeFillingBySymbol(_Symbol);
  }

//+------------------------------------------------------------------+
//| Open positions on this symbol (any magic - prevents overexposure |
//| even when the user also trades manually)                         |
//+------------------------------------------------------------------+
int CountSymbolPositions()
  {
   int cnt = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong tk = PositionGetTicket(i);
      if(tk == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol)
         cnt++;
     }
   return cnt;
  }

//+------------------------------------------------------------------+
//| Turn the proposed setup into a market position.                  |
//| Every rejection path stores its reason in g_statusNote so the    |
//| dashboard explains what happened.                                |
//+------------------------------------------------------------------+
bool ExecuteSignal(SSignal &s)
  {
   if(!s.active || s.executed)
     {
      g_statusNote = "No active signal to execute";
      return false;
     }
   if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) == 0 ||
      MQLInfoInteger(MQL_TRADE_ALLOWED) == 0)
     {
      g_statusNote = "AutoTrading disabled in terminal";
      Print(g_statusNote);
      return false;
     }
   if(CountSymbolPositions() >= InpMaxOpenTrades)
     {
      g_statusNote = "Max open trades reached";
      return false;
     }
   if(SpreadPoints() > InpMaxSpreadPoints)
     {
      g_statusNote = "Spread too high at execution";
      return false;
     }

   //--- reject if price drifted too far from the proposed entry
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double cur = (s.direction > 0) ? ask : bid;
   double risk = MathAbs(s.entry - s.sl);
   if(risk <= 0.0 || MathAbs(cur - s.entry) > 0.5 * risk)
     {
      g_statusNote = "Price drifted from signal entry - skipped";
      Print(g_statusNote);
      return false;
     }

   //--- lot and margin checks
   double lot = DetermineLot();
   ENUM_ORDER_TYPE type = (s.direction > 0) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   double margin = 0.0;
   if(!OrderCalcMargin(type, _Symbol, lot, cur, margin))
     {
      g_statusNote = StringFormat("OrderCalcMargin failed, error %d", GetLastError());
      Print(g_statusNote);
      return false;
     }
   if(margin > AccountInfoDouble(ACCOUNT_MARGIN_FREE) * 0.8)
     {
      g_statusNote = "Insufficient free margin";
      Print(g_statusNote);
      return false;
     }

   //--- send the order
   bool sent = (s.direction > 0)
               ? g_trade.Buy (lot, _Symbol, 0.0, s.sl, s.tp, InpComment)
               : g_trade.Sell(lot, _Symbol, 0.0, s.sl, s.tp, InpComment);
   uint rc = g_trade.ResultRetcode();
   if(!sent || (rc != TRADE_RETCODE_DONE && rc != TRADE_RETCODE_PLACED &&
                rc != TRADE_RETCODE_DONE_PARTIAL))
     {
      g_statusNote = StringFormat("Order failed: %u %s", rc, g_trade.ResultRetcodeDescription());
      Print(g_statusNote);
      return false;
     }

   g_statusNote = StringFormat("Filled @ %s lot %.2f",
                               DoubleToString(g_trade.ResultPrice(), _Digits), lot);
   Print(g_statusNote);
   return true;
  }

//+------------------------------------------------------------------+
//| Breakeven + fixed-point trailing for open positions.             |
//| Runs every tick - the loop is tiny (max InpMaxOpenTrades).       |
//+------------------------------------------------------------------+
void ManagePositions()
  {
   if(!InpUseBreakeven && !InpUseTrailing)
      return;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(bid <= 0.0 || ask <= 0.0)
      return;
   double point = _Point;
   long   stops = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   static datetime lastErrPrint = 0;        // throttle error logging

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong tk = PositionGetTicket(i);
      if(tk == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;
      long magic = PositionGetInteger(POSITION_MAGIC);
      if(magic != InpMagic && !InpManageManualTrades)
         continue;

      long   type = PositionGetInteger(POSITION_TYPE);
      double open = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl   = PositionGetDouble(POSITION_SL);
      double tp   = PositionGetDouble(POSITION_TP);
      double newSL = sl;

      if(type == POSITION_TYPE_BUY)
        {
         double profit = bid - open;
         // reference risk: current SL if it is still protective, else fallback
         double risk = (sl > 0.0 && sl < open) ? (open - sl) : InpFixedSLPoints * point;

         if(InpUseBreakeven && (sl == 0.0 || sl < open) && profit >= risk * InpBreakevenRR)
            newSL = open + InpBreakevenBufferPoints * point;

         if(InpUseTrailing)
           {
            double trail = bid - InpTrailingPoints * point;
            // only trail once it locks profit, and only in meaningful steps
            if(trail > open && trail > newSL + InpTrailingStepPoints * point)
               newSL = trail;
           }

         if(newSL > sl + 0.5 * point && (bid - newSL) > stops * point)
           {
            if(!g_trade.PositionModify(tk, Norm(newSL), tp) &&
               TimeCurrent() - lastErrPrint > 60)
              {
               Print("PositionModify (buy) failed: ", g_trade.ResultRetcode());
               lastErrPrint = TimeCurrent();
              }
           }
        }
      else // POSITION_TYPE_SELL
        {
         double profit = open - ask;
         double risk = (sl > open) ? (sl - open) : InpFixedSLPoints * point;

         if(InpUseBreakeven && (sl == 0.0 || sl > open) && profit >= risk * InpBreakevenRR)
            newSL = open - InpBreakevenBufferPoints * point;

         if(InpUseTrailing)
           {
            double trail = ask + InpTrailingPoints * point;
            if(trail < open && (newSL == 0.0 || trail < newSL - InpTrailingStepPoints * point))
               newSL = trail;
           }

         bool improved = (newSL > 0.0 && (sl == 0.0 || newSL < sl - 0.5 * point));
         if(improved && (newSL - ask) > stops * point)
           {
            if(!g_trade.PositionModify(tk, Norm(newSL), tp) &&
               TimeCurrent() - lastErrPrint > 60)
              {
               Print("PositionModify (sell) failed: ", g_trade.ResultRetcode());
               lastErrPrint = TimeCurrent();
              }
           }
        }
     }
  }

#endif // XHE_TRADEMANAGER_MQH
