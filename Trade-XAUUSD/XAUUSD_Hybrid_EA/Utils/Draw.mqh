//+------------------------------------------------------------------+
//|                                                         Draw.mqh |
//|   XAUUSD Hybrid EA - chart drawing and notification utilities    |
//|                                                                  |
//| Every object name starts with XHE_ so OnDeinit can remove        |
//| everything with a single ObjectsDeleteAll call.                  |
//+------------------------------------------------------------------+
#ifndef XHE_DRAW_MQH
#define XHE_DRAW_MQH

//+------------------------------------------------------------------+
//| Create / update a horizontal line                                |
//+------------------------------------------------------------------+
void HLine(const string name, const double price, const color clr,
           const ENUM_LINE_STYLE style, const int width, const string text)
  {
   if(!g_uiEnabled)
      return;
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
   ObjectSetDouble (0, name, OBJPROP_PRICE, price);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_STYLE, style);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetString (0, name, OBJPROP_TEXT, text);
  }

//+------------------------------------------------------------------+
//| Create / update a filled background rectangle (price zone)       |
//+------------------------------------------------------------------+
void RectZone(const string name, const datetime t1, const double p1,
              const datetime t2, const double p2, const color clr)
  {
   if(!g_uiEnabled)
      return;
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_RECTANGLE, 0, t1, p1, t2, p2);
   else
     {
      ObjectMove(0, name, 0, t1, p1);
      ObjectMove(0, name, 1, t2, p2);
     }
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_FILL, true);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
  }

//+------------------------------------------------------------------+
//| Draw Entry / SL / TP lines, arrow and label for a setup          |
//+------------------------------------------------------------------+
void DrawSignalObjects(const SSignal &s)
  {
   if(!g_uiEnabled)
      return;

   // elite-confidence setups are highlighted with a thicker entry line
   int entryWidth = (s.confidence >= InpAutoExecutionConfidence) ? 3 : 2;
   HLine("XHE_SIG_ENTRY", s.entry, clrDodgerBlue, STYLE_SOLID, entryWidth, "Entry");
   HLine("XHE_SIG_SL",    s.sl,    clrOrangeRed,  STYLE_DASH,  1, "Stop Loss");
   HLine("XHE_SIG_TP",    s.tp,    clrLimeGreen,  STYLE_DASH,  1, "Take Profit");

   //--- arrow under/over the signal bar
   datetime t   = iTime(_Symbol, PERIOD_M5, 1);
   double   atr = Ind(hM5_ATR, 0, 1);
   double   off = 0.3 * MathMax((atr == EMPTY_VALUE ? 0.0 : atr), 10.0 * _Point);
   double   ap  = (s.direction > 0) ? iLow(_Symbol, PERIOD_M5, 1) - off
                                    : iHigh(_Symbol, PERIOD_M5, 1) + off;
   const string an = "XHE_SIG_ARROW";
   if(ObjectFind(0, an) < 0)
      ObjectCreate(0, an, OBJ_ARROW, 0, t, ap);
   else
      ObjectMove(0, an, 0, t, ap);
   ObjectSetInteger(0, an, OBJPROP_ARROWCODE, (s.direction > 0) ? 233 : 234);
   ObjectSetInteger(0, an, OBJPROP_COLOR, (s.direction > 0) ? clrLimeGreen : clrOrangeRed);
   ObjectSetInteger(0, an, OBJPROP_WIDTH, 2);
   ObjectSetInteger(0, an, OBJPROP_ANCHOR, (s.direction > 0) ? ANCHOR_TOP : ANCHOR_BOTTOM);
   ObjectSetInteger(0, an, OBJPROP_SELECTABLE, false);

   //--- short text tag next to the arrow
   const string tn = "XHE_SIG_TEXT";
   double tp2 = (s.direction > 0) ? ap - off : ap + off;
   if(ObjectFind(0, tn) < 0)
      ObjectCreate(0, tn, OBJ_TEXT, 0, t, tp2);
   else
      ObjectMove(0, tn, 0, t, tp2);
   ObjectSetString (0, tn, OBJPROP_TEXT,
                    StringFormat("%s %d/100 %s RR 1:%.1f",
                                 (s.direction > 0) ? "BUY" : "SELL", s.confidence,
                                 ConfTierName(s.confidence), s.rr));
   ObjectSetString (0, tn, OBJPROP_FONT, "Arial Bold");
   ObjectSetInteger(0, tn, OBJPROP_FONTSIZE, 9);
   ObjectSetInteger(0, tn, OBJPROP_COLOR, ConfTierColor(s.confidence));
   ObjectSetInteger(0, tn, OBJPROP_SELECTABLE, false);

   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Remove the Entry/SL/TP/arrow drawings of the current setup       |
//+------------------------------------------------------------------+
void ClearSignalDrawings()
  {
   if(!g_uiEnabled)
      return;
   ObjectDelete(0, "XHE_SIG_ENTRY");
   ObjectDelete(0, "XHE_SIG_SL");
   ObjectDelete(0, "XHE_SIG_TP");
   ObjectDelete(0, "XHE_SIG_ARROW");
   ObjectDelete(0, "XHE_SIG_TEXT");
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Draw the detected Asian session range                            |
//+------------------------------------------------------------------+
void DrawAsiaZone(const datetime t1, const datetime t2,
                  const double hi, const double lo)
  {
   RectZone("XHE_ZONE_ASIA", t1, hi, t2, lo, C'40,60,90');
  }

//+------------------------------------------------------------------+
//| Draw ATR support / resistance zones used by range mode           |
//+------------------------------------------------------------------+
void DrawSRZones()
  {
   if(!g_uiEnabled || !g_srValid)
      return;
   datetime t1 = iTime(_Symbol, PERIOD_M15, InpRangeLookback);
   datetime t2 = iTime(_Symbol, PERIOD_M15, 0) + (datetime)(10 * PeriodSeconds(PERIOD_M15));
   if(t1 == 0)
      return;
   RectZone("XHE_ZONE_RES", t1, g_srResTop, t2, g_srResBot, C'80,40,45');
   RectZone("XHE_ZONE_SUP", t1, g_srSupTop, t2, g_srSupBot, C'35,75,50');
  }

//+------------------------------------------------------------------+
//| Print / popup / push the formatted signal message                |
//+------------------------------------------------------------------+
void NotifySignal(const SSignal &s)
  {
   string head = (s.direction > 0) ? "BUY SIGNAL" : "SELL SIGNAL";
   string body = StringFormat(
      "%s: %s\nEntry: %s\nSL: %s\nTP: %s\nRR: 1:%.1f\nReason: %s\nConfidence Score: %d/100",
      head, _Symbol,
      DoubleToString(s.entry, _Digits),
      DoubleToString(s.sl,    _Digits),
      DoubleToString(s.tp,    _Digits),
      s.rr, s.reason, s.confidence);

   Print(body);                       // always goes to the Experts log

   if(g_isTester)
      return;                         // popups/push are not available in the tester

   if(InpPopupAlert)
      Alert(body);

   if(InpPushNotification)
     {
      // push messages are limited to 255 characters - keep it compact
      string push = StringFormat("%s %s %d/100 E:%s SL:%s TP:%s",
                                 _Symbol, (s.direction > 0) ? "BUY" : "SELL", s.confidence,
                                 DoubleToString(s.entry, _Digits),
                                 DoubleToString(s.sl,    _Digits),
                                 DoubleToString(s.tp,    _Digits));
      if(!SendNotification(push))
         Print("SendNotification failed, error ", GetLastError(),
               " (check Tools -> Options -> Notifications, MetaQuotes ID)");
     }
  }

#endif // XHE_DRAW_MQH
