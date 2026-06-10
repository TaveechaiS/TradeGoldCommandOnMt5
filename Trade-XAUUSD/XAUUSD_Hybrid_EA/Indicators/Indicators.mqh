//+------------------------------------------------------------------+
//|                                                   Indicators.mqh |
//|     XAUUSD Hybrid EA - indicator handles and candle utilities    |
//|                                                                  |
//| All handles are created once in OnInit and released in OnDeinit. |
//| Values are always read from CLOSED bars (shift >= 1) for trading |
//| decisions; shift 0 is only used for dashboard display.           |
//+------------------------------------------------------------------+
#ifndef XHE_INDICATORS_MQH
#define XHE_INDICATORS_MQH

//--- H1 bias timeframe
int hH1_ADX    = INVALID_HANDLE;
int hH1_EMA50  = INVALID_HANDLE;
int hH1_EMA200 = INVALID_HANDLE;
int hH1_RSI    = INVALID_HANDLE;
int hH1_ATR    = INVALID_HANDLE;
//--- M15 confirmation timeframe
int hM15_RSI   = INVALID_HANDLE;
int hM15_ATR   = INVALID_HANDLE;
//--- M5 entry timeframe
int hM5_EMA20  = INVALID_HANDLE;
int hM5_RSI    = INVALID_HANDLE;
int hM5_ATR    = INVALID_HANDLE;

//+------------------------------------------------------------------+
//| Create all indicator handles. Returns false on any failure.      |
//+------------------------------------------------------------------+
bool IndicatorsInit()
  {
   hH1_ADX    = iADX(_Symbol, PERIOD_H1, 14);
   hH1_EMA50  = iMA (_Symbol, PERIOD_H1, 50,  0, MODE_EMA, PRICE_CLOSE);
   hH1_EMA200 = iMA (_Symbol, PERIOD_H1, 200, 0, MODE_EMA, PRICE_CLOSE);
   hH1_RSI    = iRSI(_Symbol, PERIOD_H1, 14, PRICE_CLOSE);
   hH1_ATR    = iATR(_Symbol, PERIOD_H1, 14);
   hM15_RSI   = iRSI(_Symbol, PERIOD_M15, 14, PRICE_CLOSE);
   hM15_ATR   = iATR(_Symbol, PERIOD_M15, 14);
   hM5_EMA20  = iMA (_Symbol, PERIOD_M5, 20, 0, MODE_EMA, PRICE_CLOSE);
   hM5_RSI    = iRSI(_Symbol, PERIOD_M5, 14, PRICE_CLOSE);
   hM5_ATR    = iATR(_Symbol, PERIOD_M5, 14);

   return (hH1_ADX    != INVALID_HANDLE &&
           hH1_EMA50  != INVALID_HANDLE &&
           hH1_EMA200 != INVALID_HANDLE &&
           hH1_RSI    != INVALID_HANDLE &&
           hH1_ATR    != INVALID_HANDLE &&
           hM15_RSI   != INVALID_HANDLE &&
           hM15_ATR   != INVALID_HANDLE &&
           hM5_EMA20  != INVALID_HANDLE &&
           hM5_RSI    != INVALID_HANDLE &&
           hM5_ATR    != INVALID_HANDLE);
  }

//+------------------------------------------------------------------+
//| Release all indicator handles                                    |
//+------------------------------------------------------------------+
void IndicatorsDeinit()
  {
   int handles[10];
   handles[0]=hH1_ADX;   handles[1]=hH1_EMA50; handles[2]=hH1_EMA200;
   handles[3]=hH1_RSI;   handles[4]=hH1_ATR;   handles[5]=hM15_RSI;
   handles[6]=hM15_ATR;  handles[7]=hM5_EMA20; handles[8]=hM5_RSI;
   handles[9]=hM5_ATR;
   for(int i = 0; i < 10; i++)
      if(handles[i] != INVALID_HANDLE)
         IndicatorRelease(handles[i]);
  }

//+------------------------------------------------------------------+
//| Read one indicator value. Returns EMPTY_VALUE on failure so      |
//| callers can bail out safely while history is still loading.      |
//+------------------------------------------------------------------+
double Ind(const int handle, const int buffer, const int shift)
  {
   if(handle == INVALID_HANDLE)
      return EMPTY_VALUE;
   double v[1];
   if(CopyBuffer(handle, buffer, shift, 1, v) != 1)
      return EMPTY_VALUE;
   return v[0];
  }

//+------------------------------------------------------------------+
//| Average of `count` indicator values starting at `shift`          |
//+------------------------------------------------------------------+
double IndAvg(const int handle, const int buffer, const int shift, const int count)
  {
   if(handle == INVALID_HANDLE || count <= 0)
      return EMPTY_VALUE;
   double v[];
   if(CopyBuffer(handle, buffer, shift, count, v) != count)
      return EMPTY_VALUE;
   double sum = 0.0;
   for(int i = 0; i < count; i++)
      sum += v[i];
   return sum / count;
  }

//+------------------------------------------------------------------+
//| Bullish engulfing on the last two CLOSED bars of `tf`            |
//+------------------------------------------------------------------+
bool BullishEngulfing(const ENUM_TIMEFRAMES tf)
  {
   double o1 = iOpen (_Symbol, tf, 1), c1 = iClose(_Symbol, tf, 1);
   double o2 = iOpen (_Symbol, tf, 2), c2 = iClose(_Symbol, tf, 2);
   if(o1 == 0.0 || o2 == 0.0)
      return false;
   // previous bar bearish, current bar bullish and its body swallows the previous body
   return (c2 < o2 && c1 > o1 && o1 <= c2 && c1 >= o2 && (c1 - o1) > (o2 - c2));
  }

//+------------------------------------------------------------------+
//| Bearish engulfing on the last two CLOSED bars of `tf`            |
//+------------------------------------------------------------------+
bool BearishEngulfing(const ENUM_TIMEFRAMES tf)
  {
   double o1 = iOpen (_Symbol, tf, 1), c1 = iClose(_Symbol, tf, 1);
   double o2 = iOpen (_Symbol, tf, 2), c2 = iClose(_Symbol, tf, 2);
   if(o1 == 0.0 || o2 == 0.0)
      return false;
   return (c2 > o2 && c1 < o1 && o1 >= c2 && c1 <= o2 && (o1 - c1) > (c2 - o2));
  }

//+------------------------------------------------------------------+
//| Strong bullish momentum candle: big body, close near the high    |
//+------------------------------------------------------------------+
bool StrongBullCandle(const ENUM_TIMEFRAMES tf, const double atr)
  {
   if(atr == EMPTY_VALUE || atr <= 0.0)
      return false;
   double o1 = iOpen(_Symbol, tf, 1), c1 = iClose(_Symbol, tf, 1);
   double h1 = iHigh(_Symbol, tf, 1), l1 = iLow  (_Symbol, tf, 1);
   double body  = c1 - o1;
   double range = h1 - l1;
   if(range <= 0.0)
      return false;
   return (body > 0.0 && body >= 0.8 * atr && (h1 - c1) <= 0.25 * range);
  }

//+------------------------------------------------------------------+
//| Strong bearish momentum candle: big body, close near the low     |
//+------------------------------------------------------------------+
bool StrongBearCandle(const ENUM_TIMEFRAMES tf, const double atr)
  {
   if(atr == EMPTY_VALUE || atr <= 0.0)
      return false;
   double o1 = iOpen(_Symbol, tf, 1), c1 = iClose(_Symbol, tf, 1);
   double h1 = iHigh(_Symbol, tf, 1), l1 = iLow  (_Symbol, tf, 1);
   double body  = o1 - c1;
   double range = h1 - l1;
   if(range <= 0.0)
      return false;
   return (body > 0.0 && body >= 0.8 * atr && (c1 - l1) <= 0.25 * range);
  }

#endif // XHE_INDICATORS_MQH
