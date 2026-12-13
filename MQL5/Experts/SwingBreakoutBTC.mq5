//+------------------------------------------------------------------+
//|                                            SwingBreakoutBTC.mq5  |
//|                                                                  |
//|  Chien luoc dung lai tu 3 video TikTok (BTCUSD#, M15 va M30):    |
//|   1. Tim dinh swing / day swing: nen i cao nhat (thap nhat)      |
//|      trong N nen moi ben (mac dinh N = 5) va CHUA BI PHA, tuc la |
//|      cao hon (thap hon) moi nen sau no, ke ca nen dang chay.     |
//|   2. BUY STOP dat DUNG tai gia dinh swing, SELL STOP dat DUNG    |
//|      tai gia day swing (khong cong them khoang cach).            |
//|   3. Moi dinh/day moi -> 1 lenh moi. Lenh cu giu nguyen den khi  |
//|      het han: 200 nen cua khung slot (M15 ~50 gio, M30 ~100 gio) |
//|      => thanh "bac thang" lenh cho nhu trong video.              |
//|   4. SL = 500, TP = 1000 (don vi gia; BTCUSD: 500 USD).          |
//|   5. Lot = 5% so du / so tien mat khi cham SL                    |
//|      (BTC hop dong 1 coin: 0.01 lot moi 100 USD so du).          |
//|   6. Trailing: lai > 68 -> SL = gia - 100, doi SL theo tung tick.|
//|   7. 2 slot khung thoi gian (M15 + M30) chay doc lap, moi slot   |
//|      co magic rieng. Dinh/day trung nhau -> 2 lenh cung gia, dung|
//|      nhu cac cap lenh trong video.                               |
//|                                                                  |
//|  Chay moi san (hau to symbol, so le, tick size, kieu khop lenh,  |
//|  kieu het han, stops/freeze level), moi loai tai khoan           |
//|  USD / CENT / ECN. YEU CAU: tai khoan HEDGING.                   |
//+------------------------------------------------------------------+
#property copyright   "hoi1986"
#property version     "1.00"
#property description "Swing Breakout BTC: Buy Stop tai dinh swing chua bi pha, Sell Stop tai day swing chua bi pha."
#property description "Mac dinh = thong so doc tu video: SL 500, TP 1000 (don vi gia), rui ro 5%/lenh, trailing 68/100, 2 slot M15 + M30, lenh cho het han sau 200 nen."
#property description "Chay moi san, moi hau to symbol, tai khoan USD / Cent / ECN. Yeu cau tai khoan HEDGING."

#define EA_NAME    "SwingBreakoutBTC"
#define EA_VERSION "1.00"
#define SLOTS      2

//+------------------------------------------------------------------+
//| Enums                                                            |
//+------------------------------------------------------------------+
enum ENUM_DIST_UNIT
  {
   DIST_PRICE   = 0, // Don vi gia (BTCUSD: 500 = 500 USD)
   DIST_POINTS  = 1, // Point cua symbol
   DIST_PERCENT = 2  // Phan tram gia vao lenh
  };

enum ENUM_LOT_MODE
  {
   LOT_RISK_PERCENT = 0, // Rui ro % moi lenh (video)
   LOT_FIXED        = 1, // Lot co dinh
   LOT_PER_BALANCE  = 2  // X lot cho moi Y so du
  };

enum ENUM_RISK_BASE
  {
   BASE_BALANCE     = 0, // So du - Balance (video)
   BASE_EQUITY      = 1, // Von - Equity
   BASE_FREE_MARGIN = 2  // Ky quy tu do - Free margin
  };

enum ENUM_LOT_ROUNDING
  {
   LOTROUND_NEAREST = 0, // Lam tron gan nhat (video)
   LOTROUND_DOWN    = 1  // Lam tron xuong (khong vuot rui ro)
  };

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+
input group "=== SLOT 1: tim dinh/day swing ==="
input bool              InpSlot1Enabled    = true;        // Bat slot 1
input ENUM_TIMEFRAMES   InpSlot1TF         = PERIOD_M15;  // Khung thoi gian slot 1
input int               InpSlot1BarsN      = 5;           // So nen moi ben xac nhan swing (slot 1)

input group "=== SLOT 2: tim dinh/day swing ==="
input bool              InpSlot2Enabled    = true;        // Bat slot 2
input ENUM_TIMEFRAMES   InpSlot2TF         = PERIOD_M30;  // Khung thoi gian slot 2
input int               InpSlot2BarsN      = 5;           // So nen moi ben xac nhan swing (slot 2)

input group "=== QUET SWING ==="
input int               InpLookbackBars    = 200;         // So nen quet moi slot
input bool              InpAllUnbroken     = true;        // true: moi dinh/day chua pha (bac thang); false: chi cai gan nhat
input bool              InpTradeBuy        = true;        // Cho phep Buy Stop
input bool              InpTradeSell       = true;        // Cho phep Sell Stop

input group "=== LENH: SL / TP / TRAILING ==="
input ENUM_DIST_UNIT    InpDistUnit        = DIST_PRICE;  // Don vi khoang cach (SL, TP, trailing, offset)
input double            InpStopLoss        = 500.0;       // Stop Loss (0 = khong dat)
input double            InpTakeProfit      = 1000.0;      // Take Profit (0 = khong dat)
input double            InpEntryOffset     = 0.0;         // Cong them vao gia swing (0 = dung gia swing nhu video)
input double            InpMinDistance     = 0.0;         // Bo qua neu gia cach muc vao < gia tri nay (0 = chi theo stops level)
input bool              InpUseTrailing     = true;        // Bat trailing stop
input double            InpTrailTrigger    = 68.0;        // Trailing: bat dau khi lai > (video: khoang cach - 32)
input double            InpTrailDistance   = 100.0;       // Trailing: SL cach gia
input double            InpTrailStep       = 0.0;         // Trailing: buoc doi SL toi thieu (0 = moi tick)
input int               InpExpirationBars  = 200;         // Lenh cho het han sau X nen khung slot (0 = GTC; video: 200 = M15 ~50h, M30 ~100h)

input group "=== KHOI LUONG ==="
input ENUM_LOT_MODE     InpLotMode         = LOT_RISK_PERCENT; // Cach tinh lot
input double            InpRiskPercent     = 5.0;         // Rui ro moi lenh (% so du)
input ENUM_RISK_BASE    InpRiskBase        = BASE_BALANCE;     // Co so tinh rui ro
input ENUM_LOT_ROUNDING InpLotRounding     = LOTROUND_NEAREST; // Cach lam tron lot
input double            InpFixedLot        = 0.01;        // Lot co dinh (che do Lot co dinh)
input double            InpLotPerStep      = 0.01;        // So lot cho moi buoc so du (che do X lot / Y so du)
input double            InpBalanceStep     = 100.0;       // Buoc so du (che do X lot / Y so du)
input bool              InpMinLotIfSmall   = true;        // Lot tinh ra < lot toi thieu thi dung lot toi thieu
input double            InpMaxLot          = 0.0;         // Lot toi da moi lenh (0 = theo san)
input bool              InpFitToMargin     = true;        // Giam lot neu khong du ky quy

input group "=== CHUNG ==="
input long              InpMagic           = 2611200;     // Magic goc (slot 1 = +1, slot 2 = +2)
input string            InpComment         = "SwingBO";   // Ghi chu lenh
input int               InpMaxPendingPerSide = 0;         // Toi da lenh cho moi chieu moi slot (0 = khong gioi han)
input bool              InpAllowNetting    = false;       // Cho chay tren tai khoan NETTING (khong khuyen nghi)
input bool              InpShowPanel       = true;        // Hien bang thong tin tren chart

//+------------------------------------------------------------------+
//| Globals                                                          |
//+------------------------------------------------------------------+
bool                    g_slotOn[SLOTS];
ENUM_TIMEFRAMES         g_slotTF[SLOTS];
int                     g_slotN[SLOTS];
long                    g_slotMagic[SLOTS];
datetime                g_lastBar[SLOTS];
double                  g_lastHigh[SLOTS];
double                  g_lastLow[SLOTS];
int                     g_nHighs[SLOTS];
int                     g_nLows[SLOTS];

double                  g_point     = 0.0;
double                  g_tickSize  = 0.0;
int                     g_digits    = 0;
int                     g_volDigits = 2;
bool                    g_hedging   = true;

ENUM_ORDER_TYPE_FILLING g_fill[3];
int                     g_nFill = 0;
ENUM_ORDER_TYPE_TIME    g_time[4];
int                     g_nTime = 0;

string                  g_lastLog     = "";
datetime                g_lastLogTime = 0;
string                  g_status      = "Khoi dong";

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
string TFName(const ENUM_TIMEFRAMES tf)
  {
   string s = EnumToString(tf);
   if(StringFind(s, "PERIOD_") == 0)
      s = StringSubstr(s, 7);
   return s;
  }

// In log, chong spam: cung mot thong bao chi in lai sau 60 giay
void Log(const string msg)
  {
   if(msg == g_lastLog && TimeCurrent() - g_lastLogTime < 60)
      return;
   g_lastLog     = msg;
   g_lastLogTime = TimeCurrent();
   Print(EA_NAME, ": ", msg);
  }

double NormPrice(const double price)
  {
   double p = price;
   if(g_tickSize > 0.0)
      p = MathRound(p / g_tickSize) * g_tickSize;
   return NormalizeDouble(p, g_digits);
  }

// Lam tron xuong theo tick (SL cua lenh Buy luon nam duoi gia)
double NormPriceDown(const double price)
  {
   double p = price;
   if(g_tickSize > 0.0)
      p = MathFloor(p / g_tickSize + 1e-7) * g_tickSize;
   return NormalizeDouble(p, g_digits);
  }

// Lam tron len theo tick (SL cua lenh Sell luon nam tren gia)
double NormPriceUp(const double price)
  {
   double p = price;
   if(g_tickSize > 0.0)
      p = MathCeil(p / g_tickSize - 1e-7) * g_tickSize;
   return NormalizeDouble(p, g_digits);
  }

// Doi gia tri input sang khoang cach gia
double Dist(const double value, const double refPrice)
  {
   if(value <= 0.0)
      return 0.0;
   if(InpDistUnit == DIST_POINTS)
      return value * g_point;
   if(InpDistUnit == DIST_PERCENT)
      return refPrice * value / 100.0;
   return value;
  }

double StopsLevelPrice()
  {
   return (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * g_point;
  }

double FreezeLevelPrice()
  {
   return (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL) * g_point;
  }

bool IsOurMagic(const long magic)
  {
   for(int s = 0; s < SLOTS; s++)
      if(magic == g_slotMagic[s])
         return true;
   return false;
  }

int VolumeDigits(const double step)
  {
   int    d = 0;
   double s = step;
   while(d < 8 && MathAbs(s - MathRound(s)) > 1e-8)
     {
      s *= 10.0;
      d++;
     }
   return d;
  }

//+------------------------------------------------------------------+
//| Kieu khop lenh / kieu het han: thu lan luot, nho kieu dung duoc  |
//+------------------------------------------------------------------+
void AddFill(const ENUM_ORDER_TYPE_FILLING f)
  {
   for(int i = 0; i < g_nFill; i++)
      if(g_fill[i] == f)
         return;
   if(g_nFill < 3)
      g_fill[g_nFill++] = f;
  }

void BuildFillCandidates()
  {
   int fm = (int)SymbolInfoInteger(_Symbol, SYMBOL_FILLING_MODE);
   g_nFill = 0;
   if((fm & SYMBOL_FILLING_FOK) != 0)
      AddFill(ORDER_FILLING_FOK);
   if((fm & SYMBOL_FILLING_IOC) != 0)
      AddFill(ORDER_FILLING_IOC);
   AddFill(ORDER_FILLING_RETURN);
   AddFill(ORDER_FILLING_FOK);
   AddFill(ORDER_FILLING_IOC);
  }

void AddTime(const ENUM_ORDER_TYPE_TIME t)
  {
   for(int i = 0; i < g_nTime; i++)
      if(g_time[i] == t)
         return;
   if(g_nTime < 4)
      g_time[g_nTime++] = t;
  }

void BuildTimeCandidates()
  {
   int em = (int)SymbolInfoInteger(_Symbol, SYMBOL_EXPIRATION_MODE);
   g_nTime = 0;
   if(InpExpirationBars > 0)
     {
      if((em & SYMBOL_EXPIRATION_SPECIFIED) != 0)
         AddTime(ORDER_TIME_SPECIFIED);
      if((em & SYMBOL_EXPIRATION_SPECIFIED_DAY) != 0)
         AddTime(ORDER_TIME_SPECIFIED_DAY);
      if((em & SYMBOL_EXPIRATION_GTC) != 0)
         AddTime(ORDER_TIME_GTC);           // EA tu xoa lenh khi het han
      if((em & SYMBOL_EXPIRATION_DAY) != 0)
         AddTime(ORDER_TIME_DAY);
     }
   else
     {
      if((em & SYMBOL_EXPIRATION_GTC) != 0)
         AddTime(ORDER_TIME_GTC);
      if((em & SYMBOL_EXPIRATION_SPECIFIED) != 0)
         AddTime(ORDER_TIME_SPECIFIED);     // san khong co GTC -> het han sau 30 ngay
      if((em & SYMBOL_EXPIRATION_SPECIFIED_DAY) != 0)
         AddTime(ORDER_TIME_SPECIFIED_DAY);
      if((em & SYMBOL_EXPIRATION_DAY) != 0)
         AddTime(ORDER_TIME_DAY);           // het han cuoi ngay -> EA dat lai
     }
   AddTime(ORDER_TIME_GTC);                 // san khong khai bao -> van thu GTC
  }

// Han cua lenh cho 1 swing: X nen (khung cua slot) sau khi swing duoc xac nhan.
// Swing o nen i duoc xac nhan khi da co N nen dong sau no, tuc luc mo nen
// (i + N + 1) => han = gio mo nen swing + (N + 1 + X) * do dai nen. 0 = khong het han.
datetime SwingDeadline(const int slot, const datetime swingTime)
  {
   if(InpExpirationBars <= 0)
      return 0;
   long bars = (long)InpExpirationBars + g_slotN[slot] + 1;
   return (datetime)((long)swingTime + bars * (long)PeriodSeconds(g_slotTF[slot]));
  }

// Thoi diem het han gui len san (chi dung voi kieu SPECIFIED / SPECIFIED_DAY)
datetime ExpirationFor(const ENUM_ORDER_TYPE_TIME tt, const datetime deadline)
  {
   if(tt != ORDER_TIME_SPECIFIED && tt != ORDER_TIME_SPECIFIED_DAY)
      return 0;
   if(deadline > 0)
      return deadline;
   return TimeCurrent() + 30 * 86400;       // khong muon het han nhung san khong co GTC
  }

void PromoteFill(const int idx)
  {
   if(idx <= 0 || idx >= g_nFill)
      return;
   ENUM_ORDER_TYPE_FILLING f = g_fill[idx];
   for(int i = idx; i > 0; i--)
      g_fill[i] = g_fill[i - 1];
   g_fill[0] = f;
  }

void PromoteTime(const int idx)
  {
   if(idx <= 0 || idx >= g_nTime)
      return;
   ENUM_ORDER_TYPE_TIME t = g_time[idx];
   for(int i = idx; i > 0; i--)
      g_time[i] = g_time[i - 1];
   g_time[0] = t;
  }

//+------------------------------------------------------------------+
//| Tim dinh / day swing chua bi pha                                 |
//| Giong ham findHigh/findLow kinh dien: nen i (i > N) la cuc tri   |
//| trong cua so [i-N, i+N] va cao hon (thap hon) moi nen moi hon,    |
//| tinh ca nen 0 dang chay. Ket qua: moi nhat truoc, cu nhat sau.    |
//| Tra ve -1 neu du lieu chua san sang.                             |
//+------------------------------------------------------------------+
bool IsSwing(const double &buf[], const int i, const int n, const bool isHigh)
  {
   double v = buf[i];
   for(int k = 1; k <= n; k++)
     {
      if(isHigh)
        {
         if(buf[i - k] >= v) // nen moi hon phai thap hon han
            return false;
         if(buf[i + k] > v)  // nen cu hon khong duoc cao hon
            return false;
        }
      else
        {
         if(buf[i - k] <= v)
            return false;
         if(buf[i + k] < v)
            return false;
        }
     }
   return true;
  }

int FindSwings(const int slot, const bool isHigh, double &prices[], datetime &times[])
  {
   ArrayResize(prices, 0);
   ArrayResize(times, 0);

   ENUM_TIMEFRAMES tf = g_slotTF[slot];
   int n    = g_slotN[slot];
   int need = InpLookbackBars + n + 2;

   double   buf[];
   datetime tb[];
   ArraySetAsSeries(buf, true);
   ArraySetAsSeries(tb, true);

   int got = isHigh ? CopyHigh(_Symbol, tf, 0, need, buf) : CopyLow(_Symbol, tf, 0, need, buf);
   if(got < 2 * n + 3)
      return -1;
   if(CopyTime(_Symbol, tf, 0, got, tb) != got)
      return -1;

   int last = (InpLookbackBars < got - n) ? InpLookbackBars : got - n;
   double extreme = buf[0];   // nen 0 (dang chay) cung duoc tinh khi xet "da bi pha"
   int count = 0;
   for(int i = 1; i < last; i++)
     {
      double v = buf[i];
      if(i > n)
        {
         bool unbroken = isHigh ? (v > extreme) : (v < extreme);
         if(unbroken && IsSwing(buf, i, n, isHigh))
           {
            ArrayResize(prices, count + 1);
            ArrayResize(times, count + 1);
            prices[count] = v;
            times[count]  = tb[i];
            count++;
            if(!InpAllUnbroken)
               break;
           }
        }
      extreme = isHigh ? MathMax(extreme, v) : MathMin(extreme, v);
     }
   return count;
  }

//+------------------------------------------------------------------+
//| Dem / kiem tra lenh                                              |
//+------------------------------------------------------------------+
int CountPending(const int slot, const ENUM_ORDER_TYPE type)
  {
   int c = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol)
         continue;
      if(OrderGetInteger(ORDER_MAGIC) != g_slotMagic[slot])
         continue;
      if((ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE) == type)
         c++;
     }
   return c;
  }

// Swing nay da co lenh cua slot chua? (lenh dang cho cung gia, hoac lenh
// trong lich su cung gia dat sau thoi diem swing: da khop, da bi xoa...)
// Nho vay EA khong dat lai cung mot muc sau khi khoi dong lai.
// Moi swing chi 1 lenh moi slot; chi dat lai khi san tu choi / san ep het han som.
bool AlreadyPlaced(const int slot, const ENUM_ORDER_TYPE type, const double price, const datetime swingTime)
  {
   long   magic = g_slotMagic[slot];
   double tol   = MathMax(g_tickSize, g_point) * 0.5;

   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol)
         continue;
      if(OrderGetInteger(ORDER_MAGIC) != magic)
         continue;
      if((ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE) != type)
         continue;
      if(MathAbs(OrderGetDouble(ORDER_PRICE_OPEN) - price) <= tol)
         return true;
     }

   if(!HistorySelect(swingTime, TimeCurrent() + 86400))
      return false;
   for(int i = HistoryOrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = HistoryOrderGetTicket(i);
      if(t == 0)
         continue;
      if(HistoryOrderGetString(t, ORDER_SYMBOL) != _Symbol)
         continue;
      if(HistoryOrderGetInteger(t, ORDER_MAGIC) != magic)
         continue;
      if((ENUM_ORDER_TYPE)HistoryOrderGetInteger(t, ORDER_TYPE) != type)
         continue;
      if((datetime)HistoryOrderGetInteger(t, ORDER_TIME_SETUP) < swingTime)
         continue;
      if(MathAbs(HistoryOrderGetDouble(t, ORDER_PRICE_OPEN) - price) > tol)
         continue;
      ENUM_ORDER_STATE st = (ENUM_ORDER_STATE)HistoryOrderGetInteger(t, ORDER_STATE);
      if(st == ORDER_STATE_REJECTED)
         continue;
      if(st == ORDER_STATE_EXPIRED)
        {
         // San ep het han som hon han cua EA (khong co GTC, het han cuoi ngay...) -> dat lai.
         // Het han dung han cua EA -> coi nhu da dat (va TryPlace cung khong dat swing qua han).
         datetime dl   = SwingDeadline(slot, swingTime);
         datetime done = (datetime)HistoryOrderGetInteger(t, ORDER_TIME_DONE);
         if(dl == 0 || done < dl - 60)
            continue;
        }
      return true;               // da khop, da xoa (EA het han / nguoi dung xoa tay) -> khong dat lai
     }
   return false;
  }

// Tong khoi luong 1 chieu (lenh mo + lenh cho) tren symbol, de so voi SYMBOL_VOLUME_LIMIT
double DirectionVolume(const bool isBuy)
  {
   double v = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;
      long pt = PositionGetInteger(POSITION_TYPE);
      if((isBuy && pt == POSITION_TYPE_BUY) || (!isBuy && pt == POSITION_TYPE_SELL))
         v += PositionGetDouble(POSITION_VOLUME);
     }
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol)
         continue;
      ENUM_ORDER_TYPE ot = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      bool ob = (ot == ORDER_TYPE_BUY || ot == ORDER_TYPE_BUY_LIMIT ||
                 ot == ORDER_TYPE_BUY_STOP || ot == ORDER_TYPE_BUY_STOP_LIMIT);
      if(ob == isBuy)
         v += OrderGetDouble(ORDER_VOLUME_CURRENT);
     }
   return v;
  }

//+------------------------------------------------------------------+
//| Khoi luong                                                       |
//+------------------------------------------------------------------+
// So tien mat (theo tien te tai khoan: USD, USC...) khi 1 lot cham SL
double LossPerLot(const bool isBuy, const double entry, const double sl)
  {
   if(sl <= 0.0 || entry <= 0.0)
      return 0.0;
   double profit = 0.0;
   if(OrderCalcProfit(isBuy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, 1.0, entry, sl, profit) && profit < 0.0)
      return -profit;
   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tv <= 0.0)
      tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   if(tv <= 0.0 || g_tickSize <= 0.0)
      return 0.0;
   return MathAbs(entry - sl) / g_tickSize * tv;
  }

double RiskBase()
  {
   if(InpRiskBase == BASE_EQUITY)
      return AccountInfoDouble(ACCOUNT_EQUITY);
   if(InpRiskBase == BASE_FREE_MARGIN)
      return AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   return AccountInfoDouble(ACCOUNT_BALANCE);
  }

// Lam tron theo buoc lot cua san, kep trong [min, max]
// forceDown = true: luon lam tron xuong va khong nang len lot toi thieu
double NormalizeLot(const double rawLot, const bool forceDown)
  {
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(step <= 0.0)
      step = 0.01;
   if(InpMaxLot > 0.0 && (vmax <= 0.0 || InpMaxLot < vmax))
      vmax = InpMaxLot;

   double steps = rawLot / step;
   if(forceDown || InpLotRounding == LOTROUND_DOWN)
      steps = MathFloor(steps + 1e-7);
   else
      steps = MathRound(steps);
   double lot = steps * step;

   if(lot < vmin - 1e-10)
     {
      if(forceDown || !InpMinLotIfSmall)
         return 0.0;
      lot = vmin;
     }
   if(vmax > 0.0 && lot > vmax + 1e-10)
      lot = MathFloor(vmax / step + 1e-7) * step;
   if(lot < vmin - 1e-10)
      return 0.0;
   return NormalizeDouble(lot, g_volDigits);
  }

double CalcLot(const ENUM_ORDER_TYPE type, const double entry, const double sl)
  {
   bool   isBuy = (type == ORDER_TYPE_BUY_STOP);
   double lot   = 0.0;

   if(InpLotMode == LOT_FIXED)
      lot = InpFixedLot;
   else
      if(InpLotMode == LOT_PER_BALANCE)
        {
         if(InpBalanceStep > 0.0)
            lot = RiskBase() / InpBalanceStep * InpLotPerStep;
        }
      else
        {
         double loss = LossPerLot(isBuy, entry, sl);
         if(loss <= 0.0)
           {
            Log("Khong tinh duoc rui ro theo SL (SL = 0?) -> dung lot co dinh");
            lot = InpFixedLot;
           }
         else
            lot = RiskBase() * InpRiskPercent / 100.0 / loss;
        }
   return NormalizeLot(lot, false);
  }

// Gioi han cua san / tai khoan: tong khoi luong 1 chieu, so lenh cho, ky quy
double ApplyVolumeLimits(const ENUM_ORDER_TYPE type, double lot, const double entry)
  {
   if(lot <= 0.0)
      return 0.0;
   bool isBuy = (type == ORDER_TYPE_BUY_STOP);

   double vlimit = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_LIMIT);
   if(vlimit > 0.0)
     {
      double used = DirectionVolume(isBuy);
      if(used + lot > vlimit + 1e-10)
        {
         lot = NormalizeLot(vlimit - used, true);
         if(lot <= 0.0)
           {
            Log("Da cham gioi han khoi luong 1 chieu cua san (SYMBOL_VOLUME_LIMIT)");
            return 0.0;
           }
        }
     }

   int limitOrders = (int)AccountInfoInteger(ACCOUNT_LIMIT_ORDERS);
   if(limitOrders > 0 && OrdersTotal() >= limitOrders)
     {
      Log("Da cham gioi han so lenh cho cua tai khoan (ACCOUNT_LIMIT_ORDERS)");
      return 0.0;
     }

   if(InpFitToMargin)
     {
      double margin = 0.0;
      double freeM  = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      if(OrderCalcMargin(isBuy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, lot, entry, margin) &&
         margin > 0.0 && margin > freeM)
        {
         double fitted = NormalizeLot(lot * freeM * 0.95 / margin, true);
         if(fitted <= 0.0)
           {
            Log(StringFormat("Khong du ky quy (can %.2f, con %.2f) -> bo qua lenh", margin, freeM));
            return 0.0;
           }
         Log(StringFormat("Khong du ky quy -> giam lot %s xuong %s",
                          DoubleToString(lot, g_volDigits), DoubleToString(fitted, g_volDigits)));
         lot = fitted;
        }
     }
   return lot;
  }

//+------------------------------------------------------------------+
//| Gui lenh                                                         |
//+------------------------------------------------------------------+
bool SendPending(const int slot, const ENUM_ORDER_TYPE type, const double entry,
                 const double sl, const double tp, const double lot, const datetime deadline)
  {
   for(int ti = 0; ti < g_nTime; ti++)
     {
      ENUM_ORDER_TYPE_TIME tt  = g_time[ti];
      datetime             exp = ExpirationFor(tt, deadline);
      bool                 nextTime = false;

      for(int fi = 0; fi < g_nFill && !nextTime; fi++)
        {
         MqlTradeRequest req;
         MqlTradeResult  res;
         ZeroMemory(req);
         ZeroMemory(res);
         req.action       = TRADE_ACTION_PENDING;
         req.symbol       = _Symbol;
         req.magic        = (ulong)g_slotMagic[slot];
         req.volume       = lot;
         req.type         = type;
         req.price        = entry;
         req.sl           = sl;
         req.tp           = tp;
         req.type_filling = g_fill[fi];
         req.type_time    = tt;
         req.expiration   = exp;
         req.comment      = InpComment + " " + TFName(g_slotTF[slot]);

         bool ok = OrderSend(req, res);
         if(ok && (res.retcode == TRADE_RETCODE_PLACED || res.retcode == TRADE_RETCODE_DONE))
           {
            PromoteFill(fi);
            PromoteTime(ti);
            PrintFormat("%s: %s %s lot %s gia %s SL %s TP %s | slot %d (%s) | ve #%I64u",
                        EA_NAME, (type == ORDER_TYPE_BUY_STOP ? "BUY STOP" : "SELL STOP"), _Symbol,
                        DoubleToString(lot, g_volDigits), DoubleToString(entry, g_digits),
                        DoubleToString(sl, g_digits), DoubleToString(tp, g_digits),
                        slot + 1, TFName(g_slotTF[slot]), res.order);
            return true;
           }

         uint rc = res.retcode;
         if(rc == TRADE_RETCODE_INVALID_FILL)
            continue;                         // thu kieu khop khac
         if(rc == TRADE_RETCODE_INVALID_EXPIRATION)
           {
            nextTime = true;                  // thu kieu het han khac
            continue;
           }
         Log(StringFormat("Dat %s tai %s that bai: retcode %u (%s), loi %d",
                          (type == ORDER_TYPE_BUY_STOP ? "Buy Stop" : "Sell Stop"),
                          DoubleToString(entry, g_digits), rc, res.comment, GetLastError()));
         return false;
        }
     }
   Log("Dat lenh that bai: san khong nhan kieu khop lenh / kieu het han nao");
   return false;
  }

bool ModifySL(const ulong ticket, const long magic, const double sl, const double tp)
  {
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action   = TRADE_ACTION_SLTP;
   req.position = ticket;
   req.symbol   = _Symbol;
   req.magic    = (ulong)magic;
   req.sl       = sl;
   req.tp       = tp;
   if(OrderSend(req, res) && res.retcode == TRADE_RETCODE_DONE)
      return true;
   if(res.retcode != TRADE_RETCODE_NO_CHANGES)
      Log(StringFormat("Trailing: doi SL ve #%I64u that bai, retcode %u (%s)", ticket, res.retcode, res.comment));
   return false;
  }

bool RemoveOrder(const ulong ticket)
  {
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action = TRADE_ACTION_REMOVE;
   req.order  = ticket;
   if(OrderSend(req, res) && res.retcode == TRADE_RETCODE_DONE)
      return true;
   Log(StringFormat("Xoa lenh cho #%I64u that bai, retcode %u (%s)", ticket, res.retcode, res.comment));
   return false;
  }

//+------------------------------------------------------------------+
//| Dat lenh cho tai 1 dinh/day swing                                |
//+------------------------------------------------------------------+
// Gia vao lenh cua 1 swing: dung gia swing (+/- offset neu co), lam tron theo tick
double EntryFor(const ENUM_ORDER_TYPE type, const double swingPrice)
  {
   double offset = Dist(InpEntryOffset, swingPrice);
   return NormPrice(type == ORDER_TYPE_BUY_STOP ? swingPrice + offset : swingPrice - offset);
  }

void TryPlace(const int slot, const ENUM_ORDER_TYPE type, const double swingPrice, const datetime swingTime)
  {
   bool   isBuy = (type == ORDER_TYPE_BUY_STOP);
   double entry = EntryFor(type, swingPrice);
   if(entry <= 0.0)
      return;

   datetime deadline = SwingDeadline(slot, swingTime);
   if(deadline > 0 && TimeCurrent() >= deadline - 60)
      return;                                   // swing da qua han lenh cho

   if(AlreadyPlaced(slot, type, entry, swingTime))
      return;
   if(InpMaxPendingPerSide > 0 && CountPending(slot, type) >= InpMaxPendingPerSide)
      return;

   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick) || tick.bid <= 0.0 || tick.ask <= 0.0)
      return;

   // Buy Stop phai nam tren Ask, Sell Stop duoi Bid, cach it nhat stops level.
   // Qua sat thi bo qua, nen sau xet lai (muc van con neu chua bi pha).
   double gap = MathMax(StopsLevelPrice(), Dist(InpMinDistance, entry));
   gap = MathMax(gap, g_tickSize);
   if(isBuy && entry - tick.ask < gap)
      return;
   if(!isBuy && tick.bid - entry < gap)
      return;

   double minStop = StopsLevelPrice();
   double slDist  = Dist(InpStopLoss, entry);
   double tpDist  = Dist(InpTakeProfit, entry);
   if(slDist > 0.0 && slDist < minStop)
      slDist = minStop;
   if(tpDist > 0.0 && tpDist < minStop)
      tpDist = minStop;
   double sl = 0.0;
   double tp = 0.0;
   if(slDist > 0.0)
      sl = NormPrice(isBuy ? entry - slDist : entry + slDist);
   if(tpDist > 0.0)
      tp = NormPrice(isBuy ? entry + tpDist : entry - tpDist);

   double lot = CalcLot(type, entry, sl);
   lot = ApplyVolumeLimits(type, lot, entry);
   if(lot <= 0.0)
      return;

   SendPending(slot, type, entry, sl, tp, lot, deadline);
  }

//+------------------------------------------------------------------+
//| Trailing stop (kieu kinh dien, moi tick)                         |
//| Buy : Bid - gia mo > Trigger  ->  SL = Bid - Distance            |
//| Sell: gia mo - Ask > Trigger  ->  SL = Ask + Distance            |
//| Chi doi khi SL moi tot hon SL cu. Moi lenh cung chieu nhan cung   |
//| mot muc SL nen dong cung gia (dung nhu lich su trong video).      |
//+------------------------------------------------------------------+
void ManageTrailing()
  {
   if(!InpUseTrailing)
      return;
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick) || tick.bid <= 0.0 || tick.ask <= 0.0)
      return;

   double freezeLvl = FreezeLevelPrice();
   double minGap    = MathMax(StopsLevelPrice(), freezeLvl);
   if(minGap > 0.0)
      minGap += g_tickSize;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;
      long magic = PositionGetInteger(POSITION_MAGIC);
      if(!IsOurMagic(magic))
         continue;

      long   ptype = PositionGetInteger(POSITION_TYPE);
      double open  = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl    = PositionGetDouble(POSITION_SL);
      double tp    = PositionGetDouble(POSITION_TP);
      double trig  = Dist(InpTrailTrigger, open);
      double dist  = Dist(InpTrailDistance, open);
      double step  = MathMax(Dist(InpTrailStep, open), g_tickSize * 0.5);
      if(dist <= 0.0)
         continue;

      if(ptype == POSITION_TYPE_BUY)
        {
         if(tick.bid - open <= trig)
            continue;
         double nsl = tick.bid - dist;
         if(minGap > 0.0 && tick.bid - nsl < minGap)
            nsl = tick.bid - minGap;
         nsl = NormPriceDown(nsl);
         if(sl > 0.0 && nsl <= sl + step)
            continue;
         if(freezeLvl > 0.0 && sl > 0.0 && tick.bid - sl <= freezeLvl)
            continue;
         if(freezeLvl > 0.0 && tp > 0.0 && tp - tick.bid <= freezeLvl)
            continue;
         if(minGap > 0.0 && tp > 0.0 && tp - tick.bid < minGap)
            continue;                    // TP da sat gia hon stops level: san se tu choi lenh doi SL
         ModifySL(ticket, magic, nsl, tp);
        }
      else
         if(ptype == POSITION_TYPE_SELL)
           {
            if(open - tick.ask <= trig)
               continue;
            double nsl = tick.ask + dist;
            if(minGap > 0.0 && nsl - tick.ask < minGap)
               nsl = tick.ask + minGap;
            nsl = NormPriceUp(nsl);
            if(sl > 0.0 && nsl >= sl - step)
               continue;
            if(freezeLvl > 0.0 && sl > 0.0 && sl - tick.ask <= freezeLvl)
               continue;
            if(freezeLvl > 0.0 && tp > 0.0 && tick.ask - tp <= freezeLvl)
               continue;
            if(minGap > 0.0 && tp > 0.0 && tick.ask - tp < minGap)
               continue;                 // TP da sat gia hon stops level: san se tu choi lenh doi SL
            ModifySL(ticket, magic, nsl, tp);
           }
     }
  }

// Het han phia EA: du phong khi san khong nhan het han theo thoi diem (chi GTC),
// hoac lam tron het han den cuoi ngay. Han cua lenh = han cua swing cung gia
// (neu swing con trong danh sach), neu khong = luc dat lenh + X nen.
void ManageExpiry(const int slot, const double &hp[], const datetime &ht[], const int nh,
                  const double &lp[], const datetime &lt[], const int nl)
  {
   if(InpExpirationBars <= 0)
      return;
   datetime now = TimeCurrent();
   long     ttl = (long)InpExpirationBars * (long)PeriodSeconds(g_slotTF[slot]);
   double   tol = MathMax(g_tickSize, g_point) * 0.5;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol)
         continue;
      if(OrderGetInteger(ORDER_MAGIC) != g_slotMagic[slot])
         continue;
      ENUM_ORDER_TYPE ot = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(ot != ORDER_TYPE_BUY_STOP && ot != ORDER_TYPE_SELL_STOP)
         continue;
      double   price = OrderGetDouble(ORDER_PRICE_OPEN);
      datetime dl    = (datetime)(OrderGetInteger(ORDER_TIME_SETUP) + ttl);
      if(ot == ORDER_TYPE_BUY_STOP)
        {
         for(int k = 0; k < nh; k++)
            if(MathAbs(EntryFor(ot, hp[k]) - price) <= tol)
              {
               dl = SwingDeadline(slot, ht[k]);
               break;
              }
        }
      else
        {
         for(int k = 0; k < nl; k++)
            if(MathAbs(EntryFor(ot, lp[k]) - price) <= tol)
              {
               dl = SwingDeadline(slot, lt[k]);
               break;
              }
        }
      if(now >= dl)
         RemoveOrder(t);
     }
  }

//+------------------------------------------------------------------+
//| Trang thai giao dich                                             |
//+------------------------------------------------------------------+
bool CanTrade()
  {
   bool tester = (MQLInfoInteger(MQL_TESTER) != 0);
   if(!tester)
     {
      if(TerminalInfoInteger(TERMINAL_CONNECTED) == 0)
        {
         g_status = "Mat ket noi may chu";
         return false;
        }
      if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) == 0)
        {
         g_status = "Nut Algo Trading tren terminal dang TAT";
         return false;
        }
     }
   if(MQLInfoInteger(MQL_TRADE_ALLOWED) == 0)
     {
      g_status = "EA chua duoc phep giao dich (tick 'Allow Algo Trading')";
      return false;
     }
   if(AccountInfoInteger(ACCOUNT_TRADE_ALLOWED) == 0)
     {
      g_status = "Tai khoan khong cho giao dich (dang nhap bang mat khau xem?)";
      return false;
     }
   if(AccountInfoInteger(ACCOUNT_TRADE_EXPERT) == 0)
     {
      g_status = "San khong cho EA giao dich tren tai khoan nay";
      return false;
     }
   long tmode = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_MODE);
   if(tmode == SYMBOL_TRADE_MODE_DISABLED || tmode == SYMBOL_TRADE_MODE_CLOSEONLY)
     {
      g_status = "Symbol dang khoa giao dich / chi cho dong lenh";
      return false;
     }
   g_status = "OK";
   return true;
  }

//+------------------------------------------------------------------+
//| Xu ly 1 slot khi co nen moi tren khung cua slot                  |
//+------------------------------------------------------------------+
bool ProcessSlot(const int s)
  {
   double   hp[];
   double   lp[];
   datetime ht[];
   datetime lt[];
   int nh = FindSwings(s, true, hp, ht);
   int nl = FindSwings(s, false, lp, lt);
   if(nh < 0 || nl < 0)
      return false;                       // du lieu chua tai xong -> thu lai tick sau

   g_nHighs[s]   = nh;
   g_nLows[s]    = nl;
   g_lastHigh[s] = (nh > 0) ? hp[0] : 0.0;
   g_lastLow[s]  = (nl > 0) ? lp[0] : 0.0;

   if(!CanTrade())
      return true;
   ManageExpiry(s, hp, ht, nh, lp, lt, nl);

   long tmode     = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_MODE);
   bool allowBuy  = InpTradeBuy  && (tmode == SYMBOL_TRADE_MODE_FULL || tmode == SYMBOL_TRADE_MODE_LONGONLY);
   bool allowSell = InpTradeSell && (tmode == SYMBOL_TRADE_MODE_FULL || tmode == SYMBOL_TRADE_MODE_SHORTONLY);

   // dat tu muc moi nhat (gan gia nhat) den muc cu nhat: neu cham gioi han
   // so lenh / ky quy thi cac muc sat gia duoc uu tien
   if(allowBuy)
      for(int k = 0; k < nh; k++)
         TryPlace(s, ORDER_TYPE_BUY_STOP, hp[k], ht[k]);
   if(allowSell)
      for(int k = 0; k < nl; k++)
         TryPlace(s, ORDER_TYPE_SELL_STOP, lp[k], lt[k]);
   return true;
  }

//+------------------------------------------------------------------+
//| Bang thong tin                                                   |
//+------------------------------------------------------------------+
void CountSlot(const int s, int &pendB, int &pendS, int &posB, int &posS, double &floating)
  {
   pendB    = 0;
   pendS    = 0;
   posB     = 0;
   posS     = 0;
   floating = 0.0;
   long magic = g_slotMagic[s];
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol || OrderGetInteger(ORDER_MAGIC) != magic)
         continue;
      ENUM_ORDER_TYPE ot = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(ot == ORDER_TYPE_BUY_STOP)
         pendB++;
      if(ot == ORDER_TYPE_SELL_STOP)
         pendS++;
     }
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol || PositionGetInteger(POSITION_MAGIC) != magic)
         continue;
      if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
         posB++;
      else
         posS++;
      floating += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
     }
  }

string DistText(const double value)
  {
   if(value <= 0.0)
      return "tat";
   if(InpDistUnit == DIST_POINTS)
      return DoubleToString(value, 0) + " pt";
   if(InpDistUnit == DIST_PERCENT)
      return DoubleToString(value, 2) + "%";
   return DoubleToString(value, 2);
  }

void DrawPanel()
  {
   if(!InpShowPanel)
      return;
   CanTrade();                            // chi cap nhat dong trang thai
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
      ZeroMemory(tick);

   string cur  = AccountInfoString(ACCOUNT_CURRENCY);
   long   lev  = AccountInfoInteger(ACCOUNT_LEVERAGE);
   long   tmod = AccountInfoInteger(ACCOUNT_TRADE_MODE);
   string mode = (tmod == ACCOUNT_TRADE_MODE_DEMO) ? "Demo" : ((tmod == ACCOUNT_TRADE_MODE_CONTEST) ? "Contest" : "Real");

   double ref     = (tick.bid > 0.0) ? tick.bid : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double slPrev  = Dist(InpStopLoss, ref);
   double lotPrev = (ref > 0.0) ? CalcLot(ORDER_TYPE_BUY_STOP, ref, (slPrev > 0.0 ? ref - slPrev : 0.0)) : 0.0;
   double riskAmt = (ref > 0.0 && slPrev > 0.0) ? LossPerLot(true, ref, ref - slPrev) * lotPrev : 0.0;

   string txt = StringFormat("%s v%s | %s | %s, %s, 1:%I64d, %s\n",
                             EA_NAME, EA_VERSION, _Symbol, mode, (g_hedging ? "Hedging" : "NETTING"), lev, cur);
   txt += StringFormat("Balance %s  Equity %s  Spread %s\n",
                       DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2),
                       DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2),
                       DoubleToString(tick.ask - tick.bid, g_digits));
   txt += StringFormat("SL %s  TP %s  Trailing %s / %s  Het han %s  |  Lot moi lenh %s (rui ro ~%s %s)\n",
                       DistText(InpStopLoss), DistText(InpTakeProfit),
                       (InpUseTrailing ? DistText(InpTrailTrigger) : "tat"),
                       (InpUseTrailing ? DistText(InpTrailDistance) : "tat"),
                       (InpExpirationBars > 0 ? IntegerToString(InpExpirationBars) + " nen" : "GTC"),
                       DoubleToString(lotPrev, g_volDigits), DoubleToString(riskAmt, 2), cur);
   for(int s = 0; s < SLOTS; s++)
     {
      if(!g_slotOn[s])
        {
         txt += StringFormat("Slot %d: TAT\n", s + 1);
         continue;
        }
      int    pb = 0, ps = 0, ob = 0, os = 0;
      double fl = 0.0;
      CountSlot(s, pb, ps, ob, os, fl);
      txt += StringFormat("Slot %d %s N=%d | dinh moi nhat %s (%d muc) | day moi nhat %s (%d muc) | cho B%d S%d | mo B%d S%d (%s)\n",
                          s + 1, TFName(g_slotTF[s]), g_slotN[s],
                          (g_lastHigh[s] > 0.0 ? DoubleToString(g_lastHigh[s], g_digits) : "-"), g_nHighs[s],
                          (g_lastLow[s] > 0.0 ? DoubleToString(g_lastLow[s], g_digits) : "-"), g_nLows[s],
                          pb, ps, ob, os, DoubleToString(fl, 2));
     }
   txt += "Trang thai: " + g_status;
   Comment(txt);
  }

//+------------------------------------------------------------------+
//| Expert initialization                                            |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_point    = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   g_tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   g_digits   = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   if(g_tickSize <= 0.0)
      g_tickSize = g_point;
   double vstep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   g_volDigits = VolumeDigits(vstep > 0.0 ? vstep : 0.01);

   g_slotOn[0] = InpSlot1Enabled;
   g_slotTF[0] = InpSlot1TF;
   g_slotN[0]  = InpSlot1BarsN;
   g_slotOn[1] = InpSlot2Enabled;
   g_slotTF[1] = InpSlot2TF;
   g_slotN[1]  = InpSlot2BarsN;
   for(int s = 0; s < SLOTS; s++)
     {
      if(g_slotTF[s] == PERIOD_CURRENT)
         g_slotTF[s] = (ENUM_TIMEFRAMES)_Period;
      g_slotMagic[s] = InpMagic + s + 1;
      g_lastBar[s]   = 0;
      g_lastHigh[s]  = 0.0;
      g_lastLow[s]   = 0.0;
      g_nHighs[s]    = 0;
      g_nLows[s]     = 0;
     }

   //--- kiem tra tham so
   if(!g_slotOn[0] && !g_slotOn[1])
     {
      Alert(EA_NAME, ": can bat it nhat 1 slot");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpSlot1BarsN < 1 || InpSlot2BarsN < 1 || InpLookbackBars < 20)
     {
      Alert(EA_NAME, ": so nen moi ben phai >= 1, so nen quet phai >= 20");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpLotMode == LOT_RISK_PERCENT && (InpRiskPercent <= 0.0 || InpRiskPercent > 100.0))
     {
      Alert(EA_NAME, ": rui ro % phai trong khoang (0, 100]");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpExpirationBars < 0)
     {
      Alert(EA_NAME, ": so nen het han phai >= 0 (0 = khong het han)");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpUseTrailing && InpTrailDistance <= 0.0)
     {
      Alert(EA_NAME, ": khoang cach trailing phai > 0");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpSlot1Enabled && InpSlot2Enabled && g_slotTF[0] == g_slotTF[1] && InpSlot1BarsN == InpSlot2BarsN)
      Print(EA_NAME, ": canh bao - 2 slot giong het nhau, moi muc se co 2 lenh dat cung luc");

   //--- tai khoan: can HEDGING de giu nhieu lenh Buy/Sell doc lap
   ENUM_ACCOUNT_MARGIN_MODE mm = (ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   g_hedging = (mm == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
   if(!g_hedging && !InpAllowNetting)
     {
      Alert(EA_NAME, ": tai khoan dang o che do NETTING. Chien luoc can tai khoan HEDGING ",
            "(nhieu lenh Buy/Sell doc lap). Hay mo tai khoan Hedging, hoac bat InpAllowNetting neu chap nhan chay sai lech.");
      return INIT_FAILED;
     }

   //--- symbol phai cho phep lenh Stop
   int om = (int)SymbolInfoInteger(_Symbol, SYMBOL_ORDER_MODE);
   if(om != 0 && (om & SYMBOL_ORDER_STOP) == 0)
     {
      Alert(EA_NAME, ": san khong cho phep lenh Stop tren ", _Symbol);
      return INIT_FAILED;
     }

   //--- don vi gia: SL 500 chi hop ly voi symbol gia lon (BTC: 500 / 60 000 ~ 0.8%).
   //    Gan nham vao XAUUSD (gia ~3 700) thi SL/TP nam cach gia 500/1000 USD, ngoai man hinh,
   //    trong nhu "khong co SL/TP" va rui ro sai hoan toan -> tu choi chay.
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(InpDistUnit == DIST_PRICE && bid > 0.0 && InpStopLoss > 0.0 && InpStopLoss >= bid * 0.05)
     {
      Alert(EA_NAME, ": SL ", DoubleToString(InpStopLoss, 2), " (don vi gia BTC) qua lon so voi gia ",
            DoubleToString(bid, g_digits), " cua ", _Symbol,
            ". EA nay danh cho BTC. Vang XAUUSD: dung GoldStraddleScalper. Symbol khac: doi InpDistUnit sang % hoac Point.");
      return INIT_PARAMETERS_INCORRECT;
     }

   BuildFillCandidates();
   BuildTimeCandidates();

   //--- nap truoc lich su gia cua cac khung slot
   for(int s = 0; s < SLOTS; s++)
      if(g_slotOn[s])
         iBars(_Symbol, g_slotTF[s]);

   EventSetTimer(1);

   double cs = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE);
   PrintFormat("%s v%s khoi dong: %s | tien te %s | %s | contract %s | tick %s | lot min %s step %s | stops %I64d freeze %I64d pt",
               EA_NAME, EA_VERSION, _Symbol, AccountInfoString(ACCOUNT_CURRENCY), (g_hedging ? "Hedging" : "NETTING"),
               DoubleToString(cs, 4), DoubleToString(g_tickSize, g_digits),
               DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), g_volDigits),
               DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), g_volDigits),
               SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL), SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL));
   PrintFormat("%s: slot 1 %s %s N=%d magic %I64d | slot 2 %s %s N=%d magic %I64d | het han lenh cho: %s",
               EA_NAME, (g_slotOn[0] ? "BAT" : "TAT"), TFName(g_slotTF[0]), g_slotN[0], g_slotMagic[0],
               (g_slotOn[1] ? "BAT" : "TAT"), TFName(g_slotTF[1]), g_slotN[1], g_slotMagic[1],
               (InpExpirationBars > 0 ? IntegerToString(InpExpirationBars) + " nen khung slot" : "GTC"));
   DrawPanel();
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//| Expert deinitialization                                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   Comment("");
  }

//+------------------------------------------------------------------+
//| Expert tick                                                      |
//+------------------------------------------------------------------+
void OnTick()
  {
   ManageTrailing();

   for(int s = 0; s < SLOTS; s++)
     {
      if(!g_slotOn[s])
         continue;
      datetime bt = iTime(_Symbol, g_slotTF[s], 0);
      if(bt == 0 || bt == g_lastBar[s])
         continue;
      if(ProcessSlot(s))
         g_lastBar[s] = bt;
     }
  }

//+------------------------------------------------------------------+
//| Timer: cap nhat bang thong tin moi giay                          |
//+------------------------------------------------------------------+
void OnTimer()
  {
   DrawPanel();
  }
//+------------------------------------------------------------------+
