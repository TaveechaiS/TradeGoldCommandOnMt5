//+------------------------------------------------------------------+
//|                                                    Dashboard.mqh |
//|        XAUUSD Hybrid EA - on-chart panel and control buttons     |
//|                                                                  |
//| Phase 1.5: analytics section (signals/executions today, CSV &    |
//| screenshot status, Monte Carlo verdict, confidence thresholds)   |
//| and user-adjustable scaling via InpDashScale.                    |
//+------------------------------------------------------------------+
#ifndef XHE_DASHBOARD_MQH
#define XHE_DASHBOARD_MQH

//--- object names of the interactive buttons (used by OnChartEvent)
#define BTN_MODE "XHE_BTN_MODE"
#define BTN_EXEC "XHE_BTN_EXEC"
#define BTN_SKIP "XHE_BTN_SKIP"

//--- panel geometry (recomputed from InpDashScale in DashboardCreate)
const int DASH_X    = 10;
const int DASH_Y    = 30;
const int DASH_ROWS = 20;
int g_rowH     = 16;
int g_dashW    = 252;
int g_dashFont = 9;

//+------------------------------------------------------------------+
//| Create / update a screen label                                   |
//+------------------------------------------------------------------+
void Label(const string name, const int x, const int y,
           const string text, const color clr, const int size)
  {
   if(ObjectFind(0, name) < 0)
     {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetString (0, name, OBJPROP_FONT, "Consolas");
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
     }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetString (0, name, OBJPROP_TEXT, text);
  }

//+------------------------------------------------------------------+
//| Create / update a button                                         |
//+------------------------------------------------------------------+
void Button(const string name, const int x, const int y, const int w,
            const int h, const string text, const color bg)
  {
   if(ObjectFind(0, name) < 0)
     {
      ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_COLOR, clrWhite);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
     }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, g_dashFont - 1);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetString (0, name, OBJPROP_TEXT, text);
  }

//+------------------------------------------------------------------+
//| One dashboard text row                                           |
//+------------------------------------------------------------------+
void Row(const int idx, const string text, const color clr)
  {
   Label("XHE_DASH_R" + IntegerToString(idx),
         DASH_X + 8, DASH_Y + 6 + idx * g_rowH, text, clr, g_dashFont);
  }

//+------------------------------------------------------------------+
//| Readable names for enums                                         |
//+------------------------------------------------------------------+
string ModeName(const ENUM_EA_MODE m)
  {
   switch(m)
     {
      case MODE_SIGNAL_ONLY: return "SIGNAL ONLY";
      case MODE_SEMI_AUTO:   return "SEMI-AUTO";
      default:               return "FULL AUTO";
     }
  }

string MarketModeName(const ENUM_MARKET_MODE m)
  {
   switch(m)
     {
      case MARKET_TREND:    return "TREND";
      case MARKET_RANGE:    return "RANGE";
      case MARKET_BREAKOUT: return "BREAKOUT";
      default:              return "UNCLEAR";
     }
  }

color MarketModeColor(const ENUM_MARKET_MODE m)
  {
   switch(m)
     {
      case MARKET_TREND:    return clrDeepSkyBlue;
      case MARKET_RANGE:    return clrGoldenrod;
      case MARKET_BREAKOUT: return clrViolet;
      default:              return clrGray;
     }
  }

//+------------------------------------------------------------------+
//| Build the panel background and the control buttons               |
//+------------------------------------------------------------------+
void DashboardCreate()
  {
   if(!g_uiEnabled)
      return;

   //--- apply scaling
   double sc  = MathMax(0.8, MathMin(InpDashScale, 2.0));
   g_rowH     = (int)MathRound(16.0 * sc);
   g_dashW    = (int)MathRound(252.0 * sc);
   g_dashFont = (int)MathRound(9.0 * sc);

   const string bg = "XHE_DASH_BG";
   if(ObjectFind(0, bg) < 0)
      ObjectCreate(0, bg, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, bg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, bg, OBJPROP_XDISTANCE, DASH_X);
   ObjectSetInteger(0, bg, OBJPROP_YDISTANCE, DASH_Y);
   ObjectSetInteger(0, bg, OBJPROP_XSIZE, g_dashW);
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, DASH_ROWS * g_rowH + (int)(44 * sc));
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, C'15,18,24');
   ObjectSetInteger(0, bg, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, bg, OBJPROP_COLOR, clrDimGray);
   ObjectSetInteger(0, bg, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, bg, OBJPROP_HIDDEN, true);

   int by = DASH_Y + 6 + DASH_ROWS * g_rowH + (int)(4 * sc);
   int bh = (int)(22 * sc);
   Button(BTN_MODE, DASH_X + 8,                  by, (int)(104 * sc), bh,
          "Mode: " + ModeName(g_eaMode), C'50,60,80');
   Button(BTN_EXEC, DASH_X + 8 + (int)(108 * sc), by, (int)(60 * sc), bh,
          "EXECUTE", C'30,120,60');
   Button(BTN_SKIP, DASH_X + 8 + (int)(172 * sc), by, (int)(60 * sc), bh,
          "SKIP", C'110,50,50');
   ShowConfirmButtons(false);
  }

//+------------------------------------------------------------------+
//| Show / hide the semi-auto confirmation buttons                   |
//+------------------------------------------------------------------+
void ShowConfirmButtons(const bool show)
  {
   if(!g_uiEnabled)
      return;
   long vis = show ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS;
   ObjectSetInteger(0, BTN_EXEC, OBJPROP_TIMEFRAMES, vis);
   ObjectSetInteger(0, BTN_SKIP, OBJPROP_TIMEFRAMES, vis);
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Refresh every dashboard value                                    |
//+------------------------------------------------------------------+
void DashboardUpdate()
  {
   if(!g_uiEnabled)
      return;

   double bal    = AccountInfoDouble(ACCOUNT_BALANCE);
   double eq     = AccountInfoDouble(ACCOUNT_EQUITY);
   double spread = SpreadPoints();
   double atr5   = Ind(hM5_ATR, 0, 0);
   double adx    = Ind(hH1_ADX, MAIN_LINE, 0);
   double rsiH1  = Ind(hH1_RSI, 0, 0);
   double rsi5   = Ind(hM5_RSI, 0, 0);

   Row(0, "XAUUSD HYBRID EA v1.5", clrGoldenrod);
   Row(1, StringFormat("Balance     %12.2f", bal), clrGainsboro);
   Row(2, StringFormat("Equity      %12.2f", eq),  clrGainsboro);
   Row(3, StringFormat("Daily P/L   %+12.2f", g_dailyPL),
       (g_dailyPL >= 0.0) ? clrLimeGreen : clrOrangeRed);
   Row(4, StringFormat("Lot         %12.2f", DetermineLot()), clrGainsboro);
   Row(5, StringFormat("RR              1 : %.1f", RRValue(InpRRMode)), clrGainsboro);
   Row(6, StringFormat("Open trades %9d", CountSymbolPositions()), clrGainsboro);
   Row(7, StringFormat("Consec loss %9d / %d", g_consecLosses, InpMaxConsecLosses),
       (g_consecLosses >= InpMaxConsecLosses) ? clrOrangeRed : clrGainsboro);
   Row(8, StringFormat("Spread      %8.0f pts", spread),
       (spread <= InpMaxSpreadPoints) ? clrLimeGreen : clrOrangeRed);

   bool atrOK = (atr5 != EMPTY_VALUE && atr5 / _Point >= InpMinATRPoints);
   string atrTxt = (atr5 == EMPTY_VALUE) ? "n/a"
                   : StringFormat("%5.0f pts %s", atr5 / _Point, atrOK ? "OK" : "LOW");
   Row(9, "ATR M5      " + atrTxt, atrOK ? clrLimeGreen : clrOrange);

   string adxTxt = (adx == EMPTY_VALUE) ? "n/a"
                   : StringFormat("%5.1f %s", adx, (adx >= InpADXTrendMin) ? "TREND" : "RANGE");
   Row(10, "ADX H1      " + adxTxt, clrGainsboro);
   Row(11, StringFormat("RSI H1/M5   %5.1f / %5.1f",
       (rsiH1 == EMPTY_VALUE) ? 0.0 : rsiH1,
       (rsi5  == EMPTY_VALUE) ? 0.0 : rsi5), clrGainsboro);
   Row(12, "Market      " + MarketModeName(g_regime), MarketModeColor(g_regime));

   // signal line is tinted by confidence tier while a proposal is live
   color sigClr = g_signal.active ? ConfTierColor(g_signal.confidence) : clrDeepSkyBlue;
   Row(13, "Signal      " + g_signalStatus, sigClr);
   Row(14, "EA Mode     " + ModeName(g_eaMode), clrGoldenrod);

   string st = g_paused ? ("PAUSED: " + g_pauseReason)
                        : ((g_statusNote == "") ? "ACTIVE" : g_statusNote);
   Row(15, "Status      " + st, g_paused ? clrOrangeRed : clrLimeGreen);

   //--- Phase 1.5 analytics section --------------------------------
   Row(16, StringFormat("Today  Sig:%d Exe:%d Skip:%d",
       g_cntSignals, g_cntExecuted, g_cntSkipped), clrSilver);
   string csvTxt  = !g_journalEnabled ? "OFF" : (g_journalOK ? "ON" : "ERR");
   string shotTxt = (InpSaveScreenshots && !g_isTester) ? "ON" : "OFF";
   Row(17, StringFormat("Auto:%d  CSV:%s  Shot:%s", g_cntAuto, csvTxt, shotTxt),
       (g_journalEnabled && !g_journalOK) ? clrOrangeRed : clrSilver);
   Row(18, "MonteCarlo  " + g_mcStatus,
       (StringFind(g_mcStatus, "PASS") == 0) ? clrLimeGreen :
       ((StringFind(g_mcStatus, "FAIL") == 0) ? clrOrangeRed : clrGray));
   Row(19, StringFormat("Confidence  min %d / auto %d",
       InpMinSignalConfidence, InpAutoExecutionConfidence), clrSilver);

   ObjectSetString(0, BTN_MODE, OBJPROP_TEXT, "Mode: " + ModeName(g_eaMode));
   ChartRedraw();
  }

#endif // XHE_DASHBOARD_MQH
