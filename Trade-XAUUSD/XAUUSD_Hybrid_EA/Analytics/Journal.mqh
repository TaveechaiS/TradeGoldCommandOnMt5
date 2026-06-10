//+------------------------------------------------------------------+
//|                                                      Journal.mqh |
//|   XAUUSD Hybrid EA - Phase 1.5 automatic trade journal (CSV)     |
//|                                                                  |
//| Writes two append-only, Excel-compatible CSV files under         |
//| MQL5\Files\XAUUSD_Hybrid_EA\:                                    |
//|   signals.csv - every qualified signal (decision rows appended   |
//|                 when the user executes/skips: the LAST row for   |
//|                 a timestamp is the final decision)               |
//|   trades.csv  - every completed trade with MFE/MAE, R multiple   |
//|                 and exit reason                                  |
//| Journaling is automatically disabled during optimization to      |
//| keep the genetic passes fast.                                    |
//+------------------------------------------------------------------+
#ifndef XHE_JOURNAL_MQH
#define XHE_JOURNAL_MQH

#define XHE_SIGNALS_FILE "XAUUSD_Hybrid_EA\\signals.csv"
#define XHE_TRADES_FILE  "XAUUSD_Hybrid_EA\\trades.csv"

//--- per-position runtime tracking (for MFE/MAE and signal linkage)
struct STrackedPos
  {
   ulong             ticket;      // POSITION_IDENTIFIER
   datetime          openTime;
   int               direction;   // +1 buy / -1 sell
   double            lot;
   double            entry;
   double            initialSL;   // SL as first seen (before BE/trailing)
   double            tp;
   double            mfePts;      // max favorable excursion (points)
   double            maePts;      // max adverse excursion (points, <= 0)
   int               confidence;  // confidence of the originating signal
   ENUM_MARKET_MODE  mode;        // regime of the originating signal
  };
STrackedPos g_tracked[];

//+------------------------------------------------------------------+
//| Quote a CSV field when needed (reasons contain commas)           |
//+------------------------------------------------------------------+
string CsvField(string s)
  {
   StringReplace(s, "\"", "'");
   if(StringFind(s, ",") >= 0)
      return "\"" + s + "\"";
   return s;
  }

//+------------------------------------------------------------------+
//| Date / time formatting helpers                                   |
//+------------------------------------------------------------------+
string TsDate(const datetime t)
  {
   MqlDateTime dt;
   TimeToStruct(t, dt);
   return StringFormat("%04d.%02d.%02d", dt.year, dt.mon, dt.day);
  }

string TsTime(const datetime t)
  {
   MqlDateTime dt;
   TimeToStruct(t, dt);
   return StringFormat("%02d:%02d:%02d", dt.hour, dt.min, dt.sec);
  }

//+------------------------------------------------------------------+
//| USD value of one point for 1.0 lot                               |
//+------------------------------------------------------------------+
double PointValueUSD()
  {
   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(ts <= 0.0 || _Point <= 0.0)
      return 0.0;
   return tv * (_Point / ts);
  }

//+------------------------------------------------------------------+
//| Append one line to a CSV file (creates file and folder if new)   |
//+------------------------------------------------------------------+
bool JournalAppend(const string fname, const string line)
  {
   int fh = FileOpen(fname, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ);
   if(fh == INVALID_HANDLE)
     {
      if(g_journalOK)            // log the first failure only, no spam
         Print("Journal: cannot open ", fname, ", error ", GetLastError());
      g_journalOK = false;
      return false;
     }
   FileSeek(fh, 0, SEEK_END);
   FileWriteString(fh, line + "\r\n");
   FileClose(fh);
   g_journalOK = true;
   return true;
  }

//+------------------------------------------------------------------+
//| Enable journaling and write headers on first use                 |
//+------------------------------------------------------------------+
void JournalInit()
  {
   g_journalEnabled = InpEnableJournal && !(bool)MQLInfoInteger(MQL_OPTIMIZATION);
   if(!g_journalEnabled)
      return;
   if(!FileIsExist(XHE_SIGNALS_FILE))
      JournalAppend(XHE_SIGNALS_FILE,
                    "Date,Time,Symbol,EA Mode,Market Mode,Signal Type,Entry Price,Stop Loss,"
                    "Take Profit,Risk Reward,Confidence Score,Trend Direction,ATR Value,"
                    "ADX Value,RSI Value,Spread,Reason,User Decision,Screenshot File Name");
   if(!FileIsExist(XHE_TRADES_FILE))
      JournalAppend(XHE_TRADES_FILE,
                    "Ticket,Open Time,Close Time,Direction,Lot Size,Entry,Exit,Stop Loss,"
                    "Take Profit,Profit USD,Profit %,R Multiple,Duration Minutes,Exit Reason,"
                    "Market Mode,Confidence Score,MFE Points,MAE Points");
  }

//+------------------------------------------------------------------+
//| H1 trend direction tag for the signal record                     |
//+------------------------------------------------------------------+
string TrendDirectionText()
  {
   double e50  = Ind(hH1_EMA50,  0, 1);
   double e200 = Ind(hH1_EMA200, 0, 1);
   if(e50 == EMPTY_VALUE || e200 == EMPTY_VALUE)
      return "NA";
   if(e50 > e200) return "UP";
   if(e50 < e200) return "DOWN";
   return "FLAT";
  }

//+------------------------------------------------------------------+
//| Record a signal (or a later decision update) in signals.csv      |
//| decision: WAITING / EXECUTED / SKIPPED / AUTO_EXECUTED           |
//+------------------------------------------------------------------+
void LogSignal(const SSignal &s, const string decision, const string shotFile)
  {
   if(!g_journalEnabled)
      return;
   double atr = Ind(hM15_ATR, 0, 1);
   double adx = Ind(hH1_ADX, MAIN_LINE, 1);
   double rsi = Ind(hH1_RSI, 0, 1);

   string line = StringFormat("%s,%s,%s,%s,%s,%s,%s,%s,%s,1:%.1f,%d,%s,%s,%s,%s,%.0f,%s,%s,%s",
      TsDate(TimeCurrent()), TsTime(TimeCurrent()), _Symbol,
      ModeName(g_eaMode), MarketModeName(s.mode),
      (s.direction > 0) ? "BUY" : "SELL",
      DoubleToString(s.entry, _Digits),
      DoubleToString(s.sl,    _Digits),
      DoubleToString(s.tp,    _Digits),
      s.rr, s.confidence, TrendDirectionText(),
      (atr == EMPTY_VALUE) ? "NA" : DoubleToString(atr, _Digits),
      (adx == EMPTY_VALUE) ? "NA" : DoubleToString(adx, 1),
      (rsi == EMPTY_VALUE) ? "NA" : DoubleToString(rsi, 1),
      SpreadPoints(), CsvField(s.reason), decision, shotFile);
   JournalAppend(XHE_SIGNALS_FILE, line);
  }

//+------------------------------------------------------------------+
//| Locate a tracked position by its position id                     |
//+------------------------------------------------------------------+
int FindTracked(const ulong posId)
  {
   for(int i = ArraySize(g_tracked) - 1; i >= 0; i--)
      if(g_tracked[i].ticket == posId)
         return i;
   return -1;
  }

//+------------------------------------------------------------------+
//| Discover new positions and update MFE/MAE. Runs every tick;      |
//| the loop covers at most InpMaxOpenTrades positions.              |
//+------------------------------------------------------------------+
void TrackPositions()
  {
   if(!g_journalEnabled)
      return;
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(bid <= 0.0 || ask <= 0.0)
      return;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong tk = PositionGetTicket(i);
      if(tk == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      ulong pid = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      int idx = FindTracked(pid);
      if(idx < 0)
        {
         int n = ArraySize(g_tracked);
         ArrayResize(g_tracked, n + 1);
         g_tracked[n].ticket    = pid;
         g_tracked[n].openTime  = (datetime)PositionGetInteger(POSITION_TIME);
         g_tracked[n].direction = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
         g_tracked[n].lot       = PositionGetDouble(POSITION_VOLUME);
         g_tracked[n].entry     = PositionGetDouble(POSITION_PRICE_OPEN);
         g_tracked[n].initialSL = PositionGetDouble(POSITION_SL);
         g_tracked[n].tp        = PositionGetDouble(POSITION_TP);
         g_tracked[n].mfePts    = 0.0;
         g_tracked[n].maePts    = 0.0;
         // link to the most recent signal when direction and recency fit
         // (covers EA executions and the user's manual fills in Signal mode)
         if(g_signal.barTime > 0 &&
            TimeCurrent() - g_signal.barTime < 7200 &&
            g_signal.direction == g_tracked[n].direction)
           {
            g_tracked[n].confidence = g_signal.confidence;
            g_tracked[n].mode       = g_signal.mode;
           }
         else
           {
            g_tracked[n].confidence = 0;
            g_tracked[n].mode       = MARKET_UNCLEAR;
           }
         idx = n;
        }

      double profitPts = (g_tracked[idx].direction > 0)
                         ? (bid - g_tracked[idx].entry) / _Point
                         : (g_tracked[idx].entry - ask) / _Point;
      if(profitPts > g_tracked[idx].mfePts)
         g_tracked[idx].mfePts = profitPts;
      if(profitPts < g_tracked[idx].maePts)
         g_tracked[idx].maePts = profitPts;
     }
  }

//+------------------------------------------------------------------+
//| Drop a tracked entry                                             |
//+------------------------------------------------------------------+
void RemoveTracked(const int idx)
  {
   int n = ArraySize(g_tracked);
   for(int i = idx; i < n - 1; i++)
      g_tracked[i] = g_tracked[i + 1];
   ArrayResize(g_tracked, n - 1);
  }

//+------------------------------------------------------------------+
//| Classify how the trade ended.                                    |
//| SL hits are sub-classified by realized profit relative to the    |
//| initial risk: clearly positive -> TRAILING, near zero ->         |
//| BREAKEVEN, otherwise a genuine SL.                               |
//+------------------------------------------------------------------+
string ExitReasonText(const long reason, const double profit, const double riskUSD)
  {
   if(reason == DEAL_REASON_TP)
      return "TP";
   if(reason == DEAL_REASON_SL)
     {
      if(riskUSD > 0.0)
        {
         if(profit > 0.2 * riskUSD)   return "TRAILING";
         if(profit > -0.15 * riskUSD) return "BREAKEVEN";
        }
      return "SL";
     }
   if(reason == DEAL_REASON_SO)
      return "STOP_OUT";
   if(reason == DEAL_REASON_CLIENT || reason == DEAL_REASON_MOBILE ||
      reason == DEAL_REASON_WEB)
      return "MANUAL";
   if(reason == DEAL_REASON_EXPERT)
      return "EXPERT";
   return "OTHER";
  }

//+------------------------------------------------------------------+
//| Trade-transaction hook: write trades.csv when a position closes  |
//+------------------------------------------------------------------+
void JournalOnTradeTransaction(const MqlTradeTransaction &trans)
  {
   if(!g_journalEnabled)
      return;
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD)
      return;
   if(trans.symbol != _Symbol)
      return;
   if(!HistoryDealSelect(trans.deal))
      return;
   long entry = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
   if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_INOUT && entry != DEAL_ENTRY_OUT_BY)
      return;

   ulong    pid       = (ulong)HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);
   double   exitPrice = HistoryDealGetDouble(trans.deal, DEAL_PRICE);
   double   lot       = HistoryDealGetDouble(trans.deal, DEAL_VOLUME);
   double   profit    = HistoryDealGetDouble(trans.deal, DEAL_PROFIT)
                      + HistoryDealGetDouble(trans.deal, DEAL_SWAP)
                      + HistoryDealGetDouble(trans.deal, DEAL_COMMISSION);
   datetime closeTime = (datetime)HistoryDealGetInteger(trans.deal, DEAL_TIME);
   long     reason    = HistoryDealGetInteger(trans.deal, DEAL_REASON);

   //--- defaults for positions opened while the EA was offline
   datetime openTime  = closeTime;
   // a closing SELL deal means the position was a BUY, and vice versa
   int      dir       = (HistoryDealGetInteger(trans.deal, DEAL_TYPE) == DEAL_TYPE_SELL) ? 1 : -1;
   double   entryP    = exitPrice, initSL = 0.0, tpPrice = 0.0;
   double   mfe = 0.0, mae = 0.0;
   int      conf = 0;
   ENUM_MARKET_MODE mmode = MARKET_UNCLEAR;

   int idx = FindTracked(pid);
   if(idx >= 0)
     {
      openTime = g_tracked[idx].openTime;
      dir      = g_tracked[idx].direction;
      entryP   = g_tracked[idx].entry;
      initSL   = g_tracked[idx].initialSL;
      tpPrice  = g_tracked[idx].tp;
      mfe      = g_tracked[idx].mfePts;
      mae      = g_tracked[idx].maePts;
      conf     = g_tracked[idx].confidence;
      mmode    = g_tracked[idx].mode;
     }

   double pv       = PointValueUSD();
   double riskPts  = (initSL > 0.0) ? MathAbs(entryP - initSL) / _Point
                                    : (double)InpFixedSLPoints;
   double riskUSD  = riskPts * pv * lot;
   double rMult    = (riskUSD > 0.0) ? profit / riskUSD : 0.0;
   double balance  = AccountInfoDouble(ACCOUNT_BALANCE);
   double pctP     = (balance > 0.0) ? profit / balance * 100.0 : 0.0;
   double durMin   = (double)(closeTime - openTime) / 60.0;

   string line = StringFormat("%I64u,%s %s,%s %s,%s,%.2f,%s,%s,%s,%s,%.2f,%.2f,%.2f,%.1f,%s,%s,%d,%.0f,%.0f",
      pid,
      TsDate(openTime),  TsTime(openTime),
      TsDate(closeTime), TsTime(closeTime),
      (dir > 0) ? "BUY" : "SELL", lot,
      DoubleToString(entryP,    _Digits),
      DoubleToString(exitPrice, _Digits),
      DoubleToString(initSL,    _Digits),
      DoubleToString(tpPrice,   _Digits),
      profit, pctP, rMult, durMin,
      ExitReasonText(reason, profit, riskUSD),
      MarketModeName(mmode), conf, mfe, mae);
   JournalAppend(XHE_TRADES_FILE, line);

   if(idx >= 0)
      RemoveTracked(idx);
  }

#endif // XHE_JOURNAL_MQH
