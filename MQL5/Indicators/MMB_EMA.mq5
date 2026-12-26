//+------------------------------------------------------------------+
//|                                                     MMB_EMA.mq5  |
//|                                                        hoi1986   |
//| 5 đường EMA 5/13/50/200/800 (màu như MarketMaker Full Suite).    |
//| Được nhúng sẵn trong MMIndicatorBot.ex5, không cần cài riêng.    |
//+------------------------------------------------------------------+
#property copyright "hoi1986"
#property version   "2.00"
#property indicator_chart_window
#property indicator_buffers 5
#property indicator_plots   5
#property indicator_type1   DRAW_LINE
#property indicator_color1  C'251,191,36'
#property indicator_width1  1
#property indicator_label1  "EMA 5"
#property indicator_type2   DRAW_LINE
#property indicator_color2  C'248,113,113'
#property indicator_width2  1
#property indicator_label2  "EMA 13"
#property indicator_type3   DRAW_LINE
#property indicator_color3  C'34,211,238'
#property indicator_width3  2
#property indicator_label3  "EMA 50"
#property indicator_type4   DRAW_LINE
#property indicator_color4  C'230,230,240'
#property indicator_width4  2
#property indicator_label4  "EMA 200"
#property indicator_type5   DRAW_LINE
#property indicator_color5  C'96,130,255'
#property indicator_width5  2
#property indicator_label5  "EMA 800"

double b0[], b1[], b2[], b3[], b4[];

int OnInit()
  {
   SetIndexBuffer(0, b0, INDICATOR_DATA);
   SetIndexBuffer(1, b1, INDICATOR_DATA);
   SetIndexBuffer(2, b2, INDICATOR_DATA);
   SetIndexBuffer(3, b3, INDICATOR_DATA);
   SetIndexBuffer(4, b4, INDICATOR_DATA);
   IndicatorSetString(INDICATOR_SHORTNAME, "MMB EMA 5/13/50/200/800");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   return INIT_SUCCEEDED;
  }

void Ema(const int total, const int prev, const int begin, const int period, const double &price[], double &b[])
  {
   double k = 2.0 / (period + 1.0);
   int i = prev - 1;
   if(i < 1)
     {
      b[0] = price[0];
      i = 1;
     }
   for(; i < total; i++)
      b[i] = b[i - 1] + k * (price[i] - b[i - 1]);
  }

int OnCalculate(const int rates_total, const int prev_calculated, const int begin, const double &price[])
  {
   if(rates_total < 2)
      return 0;
   Ema(rates_total, prev_calculated, begin, 5, price, b0);
   Ema(rates_total, prev_calculated, begin, 13, price, b1);
   Ema(rates_total, prev_calculated, begin, 50, price, b2);
   Ema(rates_total, prev_calculated, begin, 200, price, b3);
   Ema(rates_total, prev_calculated, begin, 800, price, b4);
   return rates_total;
  }
//+------------------------------------------------------------------+
