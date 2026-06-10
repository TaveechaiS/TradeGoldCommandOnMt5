//+------------------------------------------------------------------+
//|                                                   Screenshot.mqh |
//|   XAUUSD Hybrid EA - Phase 1.5 automatic screenshot capture      |
//|                                                                  |
//| One PNG per signal, saved to                                     |
//| MQL5\Files\XAUUSD_Hybrid_EA\Screenshots\ named                   |
//| YYYYMMDD_HHMMSS_SIGNALTYPE_CONFIDENCE.png                        |
//| The chart already carries Entry/SL/TP lines, the arrow, zones    |
//| and the dashboard when the capture happens, so they are all on   |
//| the image. The file name is recorded in signals.csv.             |
//+------------------------------------------------------------------+
#ifndef XHE_SCREENSHOT_MQH
#define XHE_SCREENSHOT_MQH

//+------------------------------------------------------------------+
//| Make sure the output folders exist                               |
//+------------------------------------------------------------------+
void ScreenshotInit()
  {
   if(!InpSaveScreenshots || g_isTester)
      return;
   // FolderCreate returns false when the folder already exists - fine
   FolderCreate("XAUUSD_Hybrid_EA");
   FolderCreate("XAUUSD_Hybrid_EA\\Screenshots");
   ResetLastError();
  }

//+------------------------------------------------------------------+
//| Capture the chart for the given signal.                          |
//| Returns the file name (without path) for the CSV record, or ""   |
//| when disabled / failed / running in the tester.                  |
//+------------------------------------------------------------------+
string CaptureSignalScreenshot(const SSignal &s)
  {
   if(!InpSaveScreenshots || g_isTester)
      return "";

   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   string name = StringFormat("%04d%02d%02d_%02d%02d%02d_%s_%d.png",
                              dt.year, dt.mon, dt.day, dt.hour, dt.min, dt.sec,
                              (s.direction > 0) ? "BUY" : "SELL", s.confidence);
   string path = "XAUUSD_Hybrid_EA\\Screenshots\\" + name;

   ChartRedraw();   // make sure lines/arrow/dashboard are painted first
   if(!ChartScreenShot(0, path, InpShotWidth, InpShotHeight, ALIGN_RIGHT))
     {
      Print("Screenshot failed, error ", GetLastError());
      return "";
     }
   return name;
  }

#endif // XHE_SCREENSHOT_MQH
