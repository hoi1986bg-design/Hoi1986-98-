//+------------------------------------------------------------------+
//|                                          GoldStraddleScalper.mq5 |
//|                                                                  |
//|  Chien luoc dung lai tu video TikTok bot vang (XAUUSD+, M15).     |
//|  So lieu lay tu lich su 149 lenh trong video (~108 phut):         |
//|   1. Khi KHONG co lenh mo: dat cap lenh cho                       |
//|        BUY STOP  = Ask + 1.00                                    |
//|        SELL STOP = Bid - 1.00                                    |
//|      va dat lai NGAY khi lenh truoc vua dong.                    |
//|   2. Lenh cho bam theo gia MOT CHIEU: Buy Stop chi doi xuong      |
//|      (= min(cu, Ask + 1.00)), Sell Stop chi doi len              |
//|      (= max(cu, Bid - 1.00)).                                    |
//|   3. OCO: 1 lenh khop -> xoa lenh con lai. Moi luc toi da 1 lenh. |
//|   4. SL = gia khop THUC -/+ 1.00 (33/33 lenh lo deu dung -1.00,   |
//|      ke ca lenh bi truot gia). KHONG co TP.                      |
//|   5. Chot loi bang trailing: lai >= 0.20 -> SL = gia -/+ 0.20,    |
//|      doi SL theo tung tick (lenh lai thap nhat = 0.00 = hoa von).|
//|      0.20 la gia tri UOC LUONG khop thong ke video (0.20-0.25).  |
//|   6. Lot = 0.01 cho moi 10 000 so du, lam tron xuong             |
//|      (= rui ro 0.01% so du khi cham SL 1.00, hop dong 100 oz).   |
//|      149/149 lenh trong video khop quy tac nay.                  |
//|                                                                  |
//|  Chay moi san (hau to symbol, vang 2 hoac 3 so le, kieu khop     |
//|  lenh, kieu het han, stops/freeze level), moi loai tai khoan     |
//|  USD / CENT / ECN, Hedging va Netting.                           |
//+------------------------------------------------------------------+
#property copyright   "hoi1986"
#property version     "1.00"
#property description "Gold Straddle Scalper: Buy Stop = Ask + 1.00, Sell Stop = Bid - 1.00, bam gia 1 chieu, OCO, moi luc 1 lenh."
#property description "SL 1.00 tinh tu gia khop, khong TP, chot loi bang trailing 0.20 / 0.20. Lot 0.01 cho moi 10 000 so du."
#property description "Chay moi san, moi hau to symbol, tai khoan USD / Cent / ECN, Hedging va Netting."

#define EA_NAME    "GoldStraddleScalper"
#define EA_VERSION "1.00"

//+------------------------------------------------------------------+
//| Enums                                                            |
//+------------------------------------------------------------------+
enum ENUM_DIST_UNIT
  {
   DIST_PRICE  = 0, // Don vi gia (XAUUSD: 1.00 = 1 USD/oz)
   DIST_POINTS = 1  // Point cua symbol
  };

enum ENUM_LOT_MODE
  {
   LOT_RISK_PERCENT = 0, // Rui ro % so du (video: 0.01%)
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
   LOTROUND_DOWN    = 0, // Lam tron xuong (video)
   LOTROUND_NEAREST = 1  // Lam tron gan nhat
  };

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+
input group "=== VAO LENH: cap Buy Stop / Sell Stop ==="
input ENUM_DIST_UNIT    InpDistUnit        = DIST_PRICE;  // Don vi cua moi khoang cach ben duoi
input double            InpEntryDistance   = 1.00;        // Lenh cho cach gia: Buy Stop = Ask + X, Sell Stop = Bid - X
input bool              InpFollowPrice     = true;        // Lenh cho bam theo gia 1 chieu (Buy Stop chi xuong, Sell Stop chi len)
input double            InpFollowStep      = 0.05;        // Buoc toi thieu moi lan doi gia lenh cho (0 = moi tick)
input bool              InpTradeBuy        = true;        // Cho phep Buy Stop
input bool              InpTradeSell       = true;        // Cho phep Sell Stop

input group "=== SL / TP / TRAILING ==="
input double            InpStopLoss        = 1.00;        // Stop Loss tinh tu gia khop (0 = khong dat, KHONG khuyen nghi)
input bool              InpAlignSLToFill   = true;        // Can lai SL theo gia khop thuc (bu truot gia, nhu video)
input double            InpTakeProfit      = 0.0;         // Take Profit (0 = khong dat, nhu video)
input bool              InpUseTrailing     = true;        // Trailing stop (cach chot loi trong video)
input double            InpTrailTrigger    = 0.20;        // Trailing: bat dau khi lai >= X
input double            InpTrailDistance   = 0.20;        // Trailing: SL cach gia X
input double            InpTrailStep       = 0.01;        // Trailing: buoc doi SL toi thieu (0 = moi tick)

input group "=== KHOI LUONG ==="
input ENUM_LOT_MODE     InpLotMode         = LOT_RISK_PERCENT; // Cach tinh lot
input double            InpRiskPercent     = 0.01;        // Rui ro moi lenh, % so du (video: 0.01% = 0.01 lot / 10 000 USD)
input ENUM_RISK_BASE    InpRiskBase        = BASE_BALANCE;     // Co so tinh rui ro
input ENUM_LOT_ROUNDING InpLotRounding     = LOTROUND_DOWN;    // Cach lam tron lot
input double            InpFixedLot        = 0.01;        // Lot co dinh (che do Lot co dinh)
input double            InpLotPerStep      = 0.01;        // So lot cho moi buoc so du (che do X lot / Y so du)
input double            InpBalanceStep     = 10000.0;     // Buoc so du (che do X lot / Y so du)
input bool              InpMinLotIfSmall   = true;        // Lot tinh ra < lot toi thieu (tai khoan nho) -> dung lot toi thieu
input double            InpMaxLot          = 0.0;         // Lot toi da moi lenh (0 = theo san)
input bool              InpFitToMargin     = true;        // Giam lot neu khong du ky quy

input group "=== BO LOC AN TOAN ==="
input double            InpMaxSpread       = 0.60;        // Spread toi da de dat lenh cho (0 = tat)
input bool              InpUseTimeFilter   = false;       // Chi dat lenh trong khung gio (gio may chu)
input int               InpStartHour       = 1;           // Gio bat dau (gio may chu)
input int               InpStartMinute     = 0;           // Phut bat dau
input int               InpEndHour         = 23;          // Gio ket thuc (gio may chu)
input int               InpEndMinute       = 0;           // Phut ket thuc
input bool              InpDeletePendingOnFilter = true;  // Spread rong / ngoai gio -> xoa lenh cho

input group "=== CHUNG ==="
input long              InpMagic           = 2612130;     // Magic number (moi chart mot so khac nhau)
input string            InpComment         = "GoldStraddle"; // Ghi chu lenh
input double            InpMaxSlippage     = 0.50;        // Truot gia toi da khi EA dong lenh bang lenh thi truong
input bool              InpDeleteOnRemove  = true;        // Go EA khoi chart -> xoa lenh cho cua EA
input bool              InpShowPanel       = true;        // Hien bang thong tin tren chart

//+------------------------------------------------------------------+
//| Globals                                                          |
//+------------------------------------------------------------------+
double                  g_point     = 0.0;
double                  g_tickSize  = 0.0;
int                     g_digits    = 0;
int                     g_volDigits = 2;
bool                    g_hedging   = true;
ulong                   g_deviation = 10;

ENUM_ORDER_TYPE_FILLING g_fill[3];
int                     g_nFill = 0;
ENUM_ORDER_TYPE_TIME    g_time[4];
int                     g_nTime = 0;

ulong                   g_sentTicket[2];      // lenh cho vua gui (0 = Buy Stop, 1 = Sell Stop), cho terminal dong bo
datetime                g_sentTime[2];
datetime                g_placeRetryAfter  = 0; // dat lenh cho that bai -> tam dung DAT lenh moi vai giay
datetime                g_modifyRetryAfter = 0; // doi gia lenh cho that bai -> tam dung DOI GIA vai giay

bool                    g_warnedMinLot = false;
string                  g_lastLog      = "";
datetime                g_lastLogTime  = 0;
string                  g_status       = "Khoi dong";
string                  g_info         = "";

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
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

// Lam tron xuong theo tick (vd SL cua lenh Buy, Sell Stop)
double NormPriceDown(const double price)
  {
   double p = price;
   if(g_tickSize > 0.0)
      p = MathFloor(p / g_tickSize + 1e-7) * g_tickSize;
   return NormalizeDouble(p, g_digits);
  }

// Lam tron len theo tick (vd SL cua lenh Sell, Buy Stop)
double NormPriceUp(const double price)
  {
   double p = price;
   if(g_tickSize > 0.0)
      p = MathCeil(p / g_tickSize - 1e-7) * g_tickSize;
   return NormalizeDouble(p, g_digits);
  }

// Doi gia tri input sang khoang cach gia
double Dist(const double value)
  {
   if(value <= 0.0)
      return 0.0;
   if(InpDistUnit == DIST_POINTS)
      return value * g_point;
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

// Khoang cach toi thieu san yeu cau (stops level + 1 tick); 0 neu san khong yeu cau
double MinStopGap()
  {
   double s = StopsLevelPrice();
   return (s > 0.0) ? s + g_tickSize : 0.0;
  }

double EntryDistance()
  {
   return MathMax(Dist(InpEntryDistance), MathMax(MinStopGap(), g_tickSize));
  }

double SLDistance()
  {
   double d = Dist(InpStopLoss);
   return (d > 0.0) ? MathMax(d, MinStopGap()) : 0.0;
  }

double TPDistance()
  {
   double d = Dist(InpTakeProfit);
   return (d > 0.0) ? MathMax(d, MinStopGap()) : 0.0;
  }

double TrailDistance()
  {
   double d = Dist(InpTrailDistance);
   return (d > 0.0) ? MathMax(d, MinStopGap()) : 0.0;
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

string DistText(const double value)
  {
   if(value <= 0.0)
      return "tat";
   if(InpDistUnit == DIST_POINTS)
      return DoubleToString(value, 0) + " pt";
   return DoubleToString(value, 2);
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

// Lenh cho song den khi khop hoac bi xoa (OCO): uu tien GTC.
// San khong co GTC -> het han sau 1 ngay / cuoi ngay, EA tu dat lai.
void BuildTimeCandidates()
  {
   int em = (int)SymbolInfoInteger(_Symbol, SYMBOL_EXPIRATION_MODE);
   g_nTime = 0;
   if((em & SYMBOL_EXPIRATION_GTC) != 0)
      AddTime(ORDER_TIME_GTC);
   if((em & SYMBOL_EXPIRATION_SPECIFIED) != 0)
      AddTime(ORDER_TIME_SPECIFIED);
   if((em & SYMBOL_EXPIRATION_SPECIFIED_DAY) != 0)
      AddTime(ORDER_TIME_SPECIFIED_DAY);
   if((em & SYMBOL_EXPIRATION_DAY) != 0)
      AddTime(ORDER_TIME_DAY);
   AddTime(ORDER_TIME_GTC);                 // san khong khai bao -> van thu GTC
  }

datetime ExpirationFor(const ENUM_ORDER_TYPE_TIME tt)
  {
   if(tt == ORDER_TIME_SPECIFIED || tt == ORDER_TIME_SPECIFIED_DAY)
      return TimeCurrent() + 86400;
   return 0;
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

// Lot theo cai dat, chua lam tron
double RawLot(const bool isBuy, const double entry, const double sl)
  {
   if(InpLotMode == LOT_FIXED)
      return InpFixedLot;
   if(InpLotMode == LOT_PER_BALANCE)
      return (InpBalanceStep > 0.0) ? RiskBase() / InpBalanceStep * InpLotPerStep : 0.0;
   double loss = LossPerLot(isBuy, entry, sl);
   if(loss <= 0.0)
     {
      Log("Khong tinh duoc rui ro theo SL (SL = 0?) -> dung lot co dinh");
      return InpFixedLot;
     }
   return RiskBase() * InpRiskPercent / 100.0 / loss;
  }

double CalcLot(const bool isBuy, const double entry, const double sl)
  {
   double raw = RawLot(isBuy, entry, sl);
   double lot = NormalizeLot(raw, false);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   if(lot > 0.0 && raw < vmin - 1e-10 && !g_warnedMinLot)
     {
      g_warnedMinLot = true;
      double risk = LossPerLot(isBuy, entry, sl) * lot;
      double base = RiskBase();
      PrintFormat("%s: lot theo cai dat = %s < lot toi thieu %s cua san -> dung %s. Rui ro thuc te khi cham SL ~%s %s (%s%% so du). "
                  "Video dung 0.01 lot cho moi 10 000 USD; tai khoan nho hon se rui ro cao hon video.",
                  EA_NAME, DoubleToString(raw, 4), DoubleToString(vmin, g_volDigits), DoubleToString(lot, g_volDigits),
                  DoubleToString(risk, 2), AccountInfoString(ACCOUNT_CURRENCY),
                  DoubleToString(base > 0.0 ? risk / base * 100.0 : 0.0, 3));
     }
   return lot;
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

// Gioi han cua san / tai khoan: tong khoi luong 1 chieu, so lenh cho, ky quy
double ApplyVolumeLimits(const bool isBuy, double lot, const double entry)
  {
   if(lot <= 0.0)
      return 0.0;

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
// Dat 1 lenh cho; tra ve so ve (0 = that bai)
ulong SendPending(const ENUM_ORDER_TYPE type, const double entry, const double sl, const double tp, const double lot)
  {
   for(int ti = 0; ti < g_nTime; ti++)
     {
      ENUM_ORDER_TYPE_TIME tt       = g_time[ti];
      datetime             exp      = ExpirationFor(tt);
      bool                 nextTime = false;

      for(int fi = 0; fi < g_nFill && !nextTime; fi++)
        {
         MqlTradeRequest req;
         MqlTradeResult  res;
         ZeroMemory(req);
         ZeroMemory(res);
         req.action       = TRADE_ACTION_PENDING;
         req.symbol       = _Symbol;
         req.magic        = (ulong)InpMagic;
         req.volume       = lot;
         req.type         = type;
         req.price        = entry;
         req.sl           = sl;
         req.tp           = tp;
         req.type_filling = g_fill[fi];
         req.type_time    = tt;
         req.expiration   = exp;
         req.comment      = InpComment;

         bool ok = OrderSend(req, res);
         if(ok && (res.retcode == TRADE_RETCODE_PLACED || res.retcode == TRADE_RETCODE_DONE))
           {
            PromoteFill(fi);
            PromoteTime(ti);
            PrintFormat("%s: %s %s lot %s gia %s SL %s TP %s | ve #%I64u",
                        EA_NAME, (type == ORDER_TYPE_BUY_STOP ? "BUY STOP" : "SELL STOP"), _Symbol,
                        DoubleToString(lot, g_volDigits), DoubleToString(entry, g_digits),
                        DoubleToString(sl, g_digits), DoubleToString(tp, g_digits), res.order);
            return res.order;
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
         return 0;
        }
     }
   Log("Dat lenh that bai: san khong nhan kieu khop lenh / kieu het han nao");
   return 0;
  }

// Doi gia lenh cho (bam theo gia). SL/TP dich theo cung khoang cach.
bool ModifyPending(const ulong ticket, const bool isBuy, const double price)
  {
   if(!OrderSelect(ticket))
      return false;
   double slDist = SLDistance();
   double tpDist = TPDistance();
   double sl = 0.0;
   double tp = 0.0;
   if(slDist > 0.0)
      sl = NormPrice(isBuy ? price - slDist : price + slDist);
   if(tpDist > 0.0)
      tp = NormPrice(isBuy ? price + tpDist : price - tpDist);

   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action     = TRADE_ACTION_MODIFY;
   req.symbol     = _Symbol;
   req.magic      = (ulong)InpMagic;
   req.order      = ticket;
   req.price      = price;
   req.sl         = sl;
   req.tp         = tp;
   req.type_time  = (ENUM_ORDER_TYPE_TIME)OrderGetInteger(ORDER_TYPE_TIME);
   req.expiration = (datetime)OrderGetInteger(ORDER_TIME_EXPIRATION);
   if(OrderSend(req, res) && (res.retcode == TRADE_RETCODE_DONE || res.retcode == TRADE_RETCODE_PLACED))
      return true;
   if(res.retcode != TRADE_RETCODE_NO_CHANGES)
     {
      Log(StringFormat("Doi gia lenh cho #%I64u sang %s that bai: retcode %u (%s)",
                       ticket, DoubleToString(price, g_digits), res.retcode, res.comment));
      g_modifyRetryAfter = TimeCurrent() + 2;
     }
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

bool ModifySL(const ulong ticket, const double sl, const double tp)
  {
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action   = TRADE_ACTION_SLTP;
   req.position = ticket;
   req.symbol   = _Symbol;
   req.magic    = (ulong)InpMagic;
   req.sl       = sl;
   req.tp       = tp;
   if(OrderSend(req, res) && res.retcode == TRADE_RETCODE_DONE)
      return true;
   if(res.retcode != TRADE_RETCODE_NO_CHANGES)
      Log(StringFormat("Doi SL lenh #%I64u sang %s that bai, retcode %u (%s)",
                       ticket, DoubleToString(sl, g_digits), res.retcode, res.comment));
   return false;
  }

// Dong lenh bang lenh thi truong (chi dung khi gia da vuot muc SL tinh theo gia khop)
bool ClosePosition(const ulong ticket, const string why)
  {
   if(!PositionSelectByTicket(ticket))
      return false;
   double vol   = PositionGetDouble(POSITION_VOLUME);
   bool   isBuy = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
      return false;

   for(int fi = 0; fi < g_nFill; fi++)
     {
      MqlTradeRequest req;
      MqlTradeResult  res;
      ZeroMemory(req);
      ZeroMemory(res);
      req.action       = TRADE_ACTION_DEAL;
      req.symbol       = _Symbol;
      req.magic        = (ulong)InpMagic;
      req.volume       = vol;
      req.type         = isBuy ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
      req.price        = isBuy ? tick.bid : tick.ask;
      req.deviation    = g_deviation;
      req.type_filling = g_fill[fi];
      req.comment      = InpComment + " SL";
      if(g_hedging)
         req.position = ticket;
      if(OrderSend(req, res) &&
         (res.retcode == TRADE_RETCODE_DONE || res.retcode == TRADE_RETCODE_DONE_PARTIAL || res.retcode == TRADE_RETCODE_PLACED))
        {
         PromoteFill(fi);
         PrintFormat("%s: dong lenh #%I64u (%s)", EA_NAME, ticket, why);
         return true;
        }
      if(res.retcode == TRADE_RETCODE_INVALID_FILL)
         continue;
      Log(StringFormat("Dong lenh #%I64u that bai, retcode %u (%s)", ticket, res.retcode, res.comment));
      return false;
     }
   Log("Dong lenh that bai: san khong nhan kieu khop lenh nao");
   return false;
  }

//+------------------------------------------------------------------+
//| Lenh dang mo: SL theo gia khop thuc + trailing                   |
//+------------------------------------------------------------------+
void ManageOnePosition(const ulong ticket, const MqlTick &tick)
  {
   if(!PositionSelectByTicket(ticket))
      return;
   bool   isBuy = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
   double open  = PositionGetDouble(POSITION_PRICE_OPEN);
   double sl    = PositionGetDouble(POSITION_SL);
   double tp    = PositionGetDouble(POSITION_TP);
   double half  = g_tickSize * 0.5;
   double newSL = sl;
   double newTP = tp;

   //--- 1) SL / TP goc tinh tu gia khop THUC. Lenh cho bi truot gia -> SL dat theo gia lenh
   //       cach gia khop hon 1.00 -> keo SL ve dung gia khop -/+ 1.00 (chi siet lai, khong noi ra,
   //       nen khong dung den SL da duoc trailing doi len).
   double slDist = SLDistance();
   if(slDist > 0.0)
     {
      double base = NormPrice(isBuy ? open - slDist : open + slDist);
      if(sl <= 0.0 || (InpAlignSLToFill && ((isBuy && base > sl + half) || (!isBuy && base < sl - half))))
         newSL = base;
     }
   double tpDist = TPDistance();
   if(tpDist > 0.0)
     {
      double baseTP = NormPrice(isBuy ? open + tpDist : open - tpDist);
      if(tp <= 0.0 || (InpAlignSLToFill && MathAbs(baseTP - tp) > half))
         newTP = baseTP;
     }

   //--- 2) Trailing: lai >= Trigger -> SL = gia -/+ Distance, chi doi theo huong co loi
   if(InpUseTrailing)
     {
      double dist = TrailDistance();
      double trig = Dist(InpTrailTrigger);
      double step = MathMax(Dist(InpTrailStep), half);
      double gain = isBuy ? tick.bid - open : open - tick.ask;
      if(dist > 0.0 && gain >= trig - half)
        {
         double nsl = isBuy ? NormPriceDown(tick.bid - dist) : NormPriceUp(tick.ask + dist);
         if(newSL <= 0.0 || (isBuy && nsl > newSL + step - half) || (!isBuy && nsl < newSL - step + half))
            newSL = nsl;
        }
     }

   if(MathAbs(newSL - sl) < half && MathAbs(newTP - tp) < half)
      return;                                  // khong co gi thay doi

   double cur = isBuy ? tick.bid : tick.ask;   // gia dong lenh

   //--- 3) Gia da vuot muc SL tinh theo gia khop (truot gia lon luc khop) -> dong ngay nhu SL that
   if(newSL > 0.0 && ((isBuy && cur <= newSL) || (!isBuy && cur >= newSL)))
     {
      ClosePosition(ticket, "gia da cham SL tinh theo gia khop");
      return;
     }

   //--- 4) Rang buoc cua san: stops level / freeze level -> thu lai o tick sau
   double stopsLvl  = StopsLevelPrice();
   double freezeLvl = FreezeLevelPrice();
   if(stopsLvl > 0.0 && newSL > 0.0 && MathAbs(cur - newSL) < stopsLvl)
      return;
   if(stopsLvl > 0.0 && newTP > 0.0 && MathAbs(newTP - cur) < stopsLvl)
      return;
   if(freezeLvl > 0.0 && ((sl > 0.0 && MathAbs(cur - sl) <= freezeLvl) || (tp > 0.0 && MathAbs(tp - cur) <= freezeLvl)))
      return;
   ModifySL(ticket, newSL, newTP);
  }

// Quan ly moi lenh mo cua EA tren symbol. Tra ve so lenh cua EA;
// foreign = true neu symbol co lenh khong phai cua EA.
int ManagePositions(const MqlTick &tick, bool &foreign)
  {
   int count = 0;
   foreign   = false;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic)
        {
         foreign = true;
         continue;
        }
      count++;
      ManageOnePosition(ticket, tick);
     }
   return count;
  }

//+------------------------------------------------------------------+
//| Cap lenh cho Buy Stop / Sell Stop                                |
//+------------------------------------------------------------------+
void DeleteAllPending(const string why)
  {
   int n = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol || OrderGetInteger(ORDER_MAGIC) != InpMagic)
         continue;
      if(RemoveOrder(t))
         n++;
     }
   if(n > 0)
      PrintFormat("%s: xoa %d lenh cho (%s)", EA_NAME, n, why);
  }

// Lenh vua gui nhung terminal chua cap nhat danh sach lenh -> khong dat them lenh trung
bool InFlight(const int side)
  {
   ulong t = g_sentTicket[side];
   if(t == 0)
      return false;
   if(TimeCurrent() - g_sentTime[side] > 5)
     {
      g_sentTicket[side] = 0;
      return false;
     }
   if(OrderSelect(t))
      return false;
   if(HistoryOrderSelect(t))
     {
      g_sentTicket[side] = 0;
      return false;
     }
   return true;
  }

bool PlacePending(const int side, const double entry)
  {
   bool            isBuy = (side == 0);
   ENUM_ORDER_TYPE type  = isBuy ? ORDER_TYPE_BUY_STOP : ORDER_TYPE_SELL_STOP;
   double slDist = SLDistance();
   double tpDist = TPDistance();
   double sl = 0.0;
   double tp = 0.0;
   if(slDist > 0.0)
      sl = NormPrice(isBuy ? entry - slDist : entry + slDist);
   if(tpDist > 0.0)
      tp = NormPrice(isBuy ? entry + tpDist : entry - tpDist);

   double lot = CalcLot(isBuy, entry, sl);
   lot = ApplyVolumeLimits(isBuy, lot, entry);
   if(lot <= 0.0)
      return false;                            // ly do da ghi log (co chong lap); khong gui gi len san
   ulong ticket = SendPending(type, entry, sl, tp, lot);
   if(ticket == 0)
     {
      g_placeRetryAfter = TimeCurrent() + 2;
      return false;
     }
   g_sentTicket[side] = ticket;
   g_sentTime[side]   = TimeCurrent();
   return true;
  }

void ManagePendingPair(const MqlTick &tick)
  {
   ulong  ticket[2];
   double price[2];
   ticket[0] = 0;
   ticket[1] = 0;
   price[0]  = 0.0;
   price[1]  = 0.0;

   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol || OrderGetInteger(ORDER_MAGIC) != InpMagic)
         continue;
      ENUM_ORDER_TYPE ot = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      int side = -1;
      if(ot == ORDER_TYPE_BUY_STOP)
         side = 0;
      if(ot == ORDER_TYPE_SELL_STOP)
         side = 1;
      if(side >= 0 && ticket[side] == 0)
        {
         ticket[side] = t;
         price[side]  = OrderGetDouble(ORDER_PRICE_OPEN);
         continue;
        }
      RemoveOrder(t);                          // lenh trung lap / khong dung loai -> xoa
     }

   long tmode = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_MODE);
   bool allow[2];
   allow[0] = InpTradeBuy  && (tmode == SYMBOL_TRADE_MODE_FULL || tmode == SYMBOL_TRADE_MODE_LONGONLY);
   allow[1] = InpTradeSell && (tmode == SYMBOL_TRADE_MODE_FULL || tmode == SYMBOL_TRADE_MODE_SHORTONLY);

   double entryDist = EntryDistance();
   double target[2];
   target[0] = NormPriceUp(tick.ask + entryDist);     // Buy Stop  = Ask + 1.00
   target[1] = NormPriceDown(tick.bid - entryDist);   // Sell Stop = Bid - 1.00

   double half      = g_tickSize * 0.5;
   double step      = MathMax(Dist(InpFollowStep), half);
   double freezeLvl = FreezeLevelPrice();
   // Hai loai tam dung tach rieng: khong dat duoc lenh thu 2 (vd. san gioi han so lenh cho)
   // khong duoc lam lenh dang co ngung bam gia.
   bool   pausePlace  = (TimeCurrent() < g_placeRetryAfter);
   bool   pauseModify = (TimeCurrent() < g_modifyRetryAfter);

   for(int side = 0; side < 2; side++)
     {
      if(!allow[side])
        {
         if(ticket[side] != 0)
            RemoveOrder(ticket[side]);
         continue;
        }
      if(ticket[side] == 0)
        {
         if(!pausePlace && !InFlight(side))
            PlacePending(side, target[side]);
         continue;
        }
      if(!InpFollowPrice || pauseModify)
         continue;
      // Bam gia 1 chieu: Buy Stop chi doi XUONG, Sell Stop chi doi LEN
      bool better = (side == 0) ? (target[0] < price[0] - step + half) : (target[1] > price[1] + step - half);
      if(!better)
         continue;
      double gapNow = (side == 0) ? price[0] - tick.ask : tick.bid - price[1];
      if(freezeLvl > 0.0 && gapNow <= freezeLvl)
         continue;                             // lenh dang bi dong bang
      ModifyPending(ticket[side], (side == 0), target[side]);
     }
  }

//+------------------------------------------------------------------+
//| Trang thai giao dich / bo loc                                    |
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

bool InTimeWindow()
  {
   if(!InpUseTimeFilter)
      return true;
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   int cur   = dt.hour * 60 + dt.min;
   int start = InpStartHour * 60 + InpStartMinute;
   int stop  = InpEndHour * 60 + InpEndMinute;
   if(start == stop)
      return true;
   if(start < stop)
      return (cur >= start && cur < stop);
   return (cur >= start || cur < stop);      // khung gio qua nua dem
  }

bool FiltersOk(const MqlTick &tick, string &why)
  {
   double maxSpread = Dist(InpMaxSpread);
   double spread    = tick.ask - tick.bid;
   if(maxSpread > 0.0 && spread > maxSpread + g_tickSize * 0.5)
     {
      why = StringFormat("spread %s > toi da %s", DoubleToString(spread, g_digits), DoubleToString(maxSpread, g_digits));
      return false;
     }
   if(!InTimeWindow())
     {
      why = "ngoai khung gio giao dich";
      return false;
     }
   return true;
  }

//+------------------------------------------------------------------+
//| Xu ly chinh: goi moi tick va moi khi co giao dich moi            |
//+------------------------------------------------------------------+
void Process()
  {
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick) || tick.bid <= 0.0 || tick.ask <= 0.0)
      return;
   if(!CanTrade())
      return;

   bool foreign = false;
   int  nPos    = ManagePositions(tick, foreign);
   if(nPos > 0)
     {
      DeleteAllPending("OCO: da co lenh mo");   // moi luc chi 1 lenh
      g_info = "";
      return;
     }
   if(foreign && !g_hedging)
     {
      DeleteAllPending("netting: symbol dang co lenh khong phai cua EA");
      g_info = "Netting: symbol dang co lenh khong phai cua EA -> tam dung";
      return;
     }
   string why = "";
   if(!FiltersOk(tick, why))
     {
      if(InpDeletePendingOnFilter)
         DeleteAllPending(why);
      g_info = "Tam dung: " + why;
      return;
     }
   g_info = "";
   ManagePendingPair(tick);
  }

//+------------------------------------------------------------------+
//| Bang thong tin                                                   |
//+------------------------------------------------------------------+
// Thong ke hom nay (gio may chu): so lenh dong, thang, thua, loi nhuan rong (gom phi, swap)
void DayStats(int &closed, int &wins, int &losses, double &net)
  {
   closed = 0;
   wins   = 0;
   losses = 0;
   net    = 0.0;
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   dt.hour = 0;
   dt.min  = 0;
   dt.sec  = 0;
   datetime dayStart = StructToTime(dt);
   if(!HistorySelect(dayStart, TimeCurrent() + 86400))
      return;
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
     {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0)
         continue;
      if(HistoryDealGetString(d, DEAL_SYMBOL) != _Symbol)
         continue;
      if(HistoryDealGetInteger(d, DEAL_MAGIC) != InpMagic)
         continue;
      double gross = HistoryDealGetDouble(d, DEAL_PROFIT);
      net += gross + HistoryDealGetDouble(d, DEAL_COMMISSION) + HistoryDealGetDouble(d, DEAL_SWAP);
      long entry = HistoryDealGetInteger(d, DEAL_ENTRY);
      if(entry == DEAL_ENTRY_OUT || entry == DEAL_ENTRY_OUT_BY || entry == DEAL_ENTRY_INOUT)
        {
         closed++;
         if(gross > 0.0)
            wins++;
         if(gross < 0.0)
            losses++;
        }
     }
  }

void DrawPanel()
  {
   if(!InpShowPanel)
      return;
   if(MQLInfoInteger(MQL_TESTER) != 0 && MQLInfoInteger(MQL_VISUAL_MODE) == 0)
      return;
   CanTrade();                                 // chi cap nhat dong trang thai
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
      ZeroMemory(tick);

   string cur  = AccountInfoString(ACCOUNT_CURRENCY);
   long   lev  = AccountInfoInteger(ACCOUNT_LEVERAGE);
   long   tmod = AccountInfoInteger(ACCOUNT_TRADE_MODE);
   string mode = (tmod == ACCOUNT_TRADE_MODE_DEMO) ? "Demo" : ((tmod == ACCOUNT_TRADE_MODE_CONTEST) ? "Contest" : "Real");

   double entryDist = EntryDistance();
   double slDist    = SLDistance();
   double ref       = (tick.ask > 0.0) ? tick.ask + entryDist : 0.0;
   double lotPrev   = (ref > 0.0) ? CalcLot(true, ref, (slDist > 0.0 ? ref - slDist : 0.0)) : 0.0;
   double riskAmt   = (ref > 0.0 && slDist > 0.0) ? LossPerLot(true, ref, ref - slDist) * lotPrev : 0.0;
   double base      = RiskBase();

   string txt = StringFormat("%s v%s | %s | %s, %s, 1:%I64d, %s\n",
                             EA_NAME, EA_VERSION, _Symbol, mode, (g_hedging ? "Hedging" : "Netting"), lev, cur);
   txt += StringFormat("Balance %s  Equity %s  Spread %s (toi da %s)\n",
                       DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2),
                       DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2),
                       DoubleToString(tick.ask - tick.bid, g_digits), DistText(InpMaxSpread));
   txt += StringFormat("Vao lenh: Buy Stop = Ask + %s, Sell Stop = Bid - %s | bam gia 1 chieu: %s\n",
                       DoubleToString(entryDist, g_digits), DoubleToString(entryDist, g_digits),
                       (InpFollowPrice ? "BAT, buoc " + DistText(InpFollowStep) : "TAT"));
   txt += StringFormat("SL %s tu gia khop | TP %s | Trailing: lai >= %s -> SL cach gia %s\n",
                       DistText(InpStopLoss), DistText(InpTakeProfit),
                       (InpUseTrailing ? DistText(InpTrailTrigger) : "tat"),
                       (InpUseTrailing ? DistText(InpTrailDistance) : "tat"));
   txt += StringFormat("Lot lenh tiep theo %s | rui ro khi cham SL %s %s (%s%% so du)\n",
                       DoubleToString(lotPrev, g_volDigits), DoubleToString(riskAmt, 2), cur,
                       DoubleToString(base > 0.0 ? riskAmt / base * 100.0 : 0.0, 3));

   string posTxt = "khong";
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol || PositionGetInteger(POSITION_MAGIC) != InpMagic)
         continue;
      posTxt = StringFormat("%s %s gia %s SL %s lai %s",
                            (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? "Buy" : "Sell"),
                            DoubleToString(PositionGetDouble(POSITION_VOLUME), g_volDigits),
                            DoubleToString(PositionGetDouble(POSITION_PRICE_OPEN), g_digits),
                            DoubleToString(PositionGetDouble(POSITION_SL), g_digits),
                            DoubleToString(PositionGetDouble(POSITION_PROFIT), 2));
      break;
     }
   string buyTxt  = "-";
   string sellTxt = "-";
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol || OrderGetInteger(ORDER_MAGIC) != InpMagic)
         continue;
      ENUM_ORDER_TYPE ot = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(ot == ORDER_TYPE_BUY_STOP)
         buyTxt = DoubleToString(OrderGetDouble(ORDER_PRICE_OPEN), g_digits);
      if(ot == ORDER_TYPE_SELL_STOP)
         sellTxt = DoubleToString(OrderGetDouble(ORDER_PRICE_OPEN), g_digits);
     }
   txt += StringFormat("Lenh mo: %s | Lenh cho: Buy Stop %s, Sell Stop %s\n", posTxt, buyTxt, sellTxt);

   int    closed = 0, wins = 0, losses = 0;
   double net = 0.0;
   DayStats(closed, wins, losses, net);
   txt += StringFormat("Hom nay: %d lenh dong (lai %d, lo %d, hoa von %d), loi nhuan rong (gom phi) %s %s\n",
                       closed, wins, losses, closed - wins - losses, DoubleToString(net, 2), cur);
   txt += "Trang thai: " + g_status;
   if(g_info != "")
      txt += " | " + g_info;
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
   if(g_point <= 0.0)
      g_point = MathPow(10.0, -g_digits);
   if(g_tickSize <= 0.0)
      g_tickSize = g_point;
   double vstep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   g_volDigits = VolumeDigits(vstep > 0.0 ? vstep : 0.01);
   g_sentTicket[0] = 0;
   g_sentTicket[1] = 0;
   g_sentTime[0]   = 0;
   g_sentTime[1]   = 0;
   g_placeRetryAfter  = 0;
   g_modifyRetryAfter = 0;
   g_warnedMinLot  = false;
   g_info          = "";

   //--- kiem tra tham so
   if(InpEntryDistance <= 0.0)
     {
      Alert(EA_NAME, ": khoang cach lenh cho phai > 0");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpStopLoss < 0.0 || InpTakeProfit < 0.0 || InpFollowStep < 0.0 || InpTrailTrigger < 0.0 ||
      InpTrailStep < 0.0 || InpMaxSpread < 0.0 || InpMaxSlippage < 0.0)
     {
      Alert(EA_NAME, ": cac khoang cach khong duoc am");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpUseTrailing && InpTrailDistance <= 0.0)
     {
      Alert(EA_NAME, ": khoang cach trailing phai > 0");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpLotMode == LOT_RISK_PERCENT && (InpRiskPercent <= 0.0 || InpRiskPercent > 100.0))
     {
      Alert(EA_NAME, ": rui ro % phai trong khoang (0, 100]");
      return INIT_PARAMETERS_INCORRECT;
     }
   if((InpLotMode == LOT_FIXED && InpFixedLot <= 0.0) ||
      (InpLotMode == LOT_PER_BALANCE && (InpLotPerStep <= 0.0 || InpBalanceStep <= 0.0)))
     {
      Alert(EA_NAME, ": tham so lot phai > 0");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(!InpTradeBuy && !InpTradeSell)
     {
      Alert(EA_NAME, ": can bat it nhat 1 chieu (Buy hoac Sell)");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpStartHour < 0 || InpStartHour > 23 || InpEndHour < 0 || InpEndHour > 23 ||
      InpStartMinute < 0 || InpStartMinute > 59 || InpEndMinute < 0 || InpEndMinute > 59)
     {
      Alert(EA_NAME, ": gio phai trong 0-23, phut trong 0-59");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpStopLoss <= 0.0)
      Print(EA_NAME, ": CANH BAO - khong dat SL (InpStopLoss = 0). Video luon co SL 1.00.");

   //--- don vi gia: mac dinh danh cho vang (gia vai nghin USD). Symbol khac -> phai chinh lai
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(InpDistUnit == DIST_PRICE && bid > 0.0)
     {
      double biggest = MathMax(Dist(InpEntryDistance), MathMax(Dist(InpStopLoss), Dist(InpTakeProfit)));
      if(biggest >= bid * 0.05)
        {
         Alert(EA_NAME, ": khoang cach ", DoubleToString(biggest, 2), " (don vi gia) qua lon so voi gia ",
               DoubleToString(bid, g_digits), " cua ", _Symbol,
               ". Thong so mac dinh danh cho XAUUSD; voi symbol khac hay doi InpDistUnit sang Point va chinh lai khoang cach.");
         return INIT_PARAMETERS_INCORRECT;
        }
     }

   //--- tai khoan: Hedging hoac Netting deu chay (moi luc chi 1 lenh)
   ENUM_ACCOUNT_MARGIN_MODE mm = (ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   g_hedging = (mm == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
   if(!g_hedging)
      Print(EA_NAME, ": tai khoan NETTING - EA van chay (moi luc 1 lenh), nhung khong nen giao dich tay ",
            "hay chay EA khac tren cung symbol (lenh se gop vao nhau).");

   //--- symbol phai cho phep lenh Stop
   int om = (int)SymbolInfoInteger(_Symbol, SYMBOL_ORDER_MODE);
   if(om != 0 && (om & SYMBOL_ORDER_STOP) == 0)
     {
      Alert(EA_NAME, ": san khong cho phep lenh Stop tren ", _Symbol);
      return INIT_FAILED;
     }
   if(om != 0 && InpStopLoss > 0.0 && (om & SYMBOL_ORDER_SL) == 0)
      Print(EA_NAME, ": CANH BAO - san khong khai bao cho phep SL tren ", _Symbol, ", lenh co the bi tu choi.");

   BuildFillCandidates();
   BuildTimeCandidates();
   g_deviation = (ulong)MathMax(1.0, MathRound(Dist(InpMaxSlippage) / g_point));

   //--- canh bao: khoang cach toi thieu cua san lon hon thong so chien luoc -> ket qua se khac video
   double stopsLvl = StopsLevelPrice();
   if(stopsLvl > 0.0 && (stopsLvl >= Dist(InpEntryDistance) || stopsLvl >= Dist(InpStopLoss) ||
                         (InpUseTrailing && stopsLvl >= Dist(InpTrailDistance))))
      PrintFormat("%s: CANH BAO - stops level cua san = %s, lon hon/bang khoang cach cua chien luoc. "
                  "EA tu noi rong khoang cach cho hop le, ket qua se khac video.",
                  EA_NAME, DoubleToString(stopsLvl, g_digits));
   double spread = ask - bid;
   if(bid > 0.0 && ask > 0.0)
     {
      if(InpMaxSpread > 0.0 && spread > Dist(InpMaxSpread))
         PrintFormat("%s: spread hien tai %s > toi da %s -> EA cho spread giam moi dat lenh.",
                     EA_NAME, DoubleToString(spread, g_digits), DoubleToString(Dist(InpMaxSpread), g_digits));
      if(InpUseTrailing && spread >= Dist(InpTrailDistance))
         PrintFormat("%s: CANH BAO - spread %s >= khoang cach trailing %s. Video chay tai khoan ECN spread ~0.05-0.10; "
                     "spread cao lam loi nhuan moi lenh giam manh.",
                     EA_NAME, DoubleToString(spread, g_digits), DoubleToString(Dist(InpTrailDistance), g_digits));
     }

   EventSetTimer(1);

   double cs = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE);
   PrintFormat("%s v%s khoi dong: %s | tien te %s | %s | contract %s | tick %s | lot min %s step %s | stops %I64d freeze %I64d pt | magic %I64d",
               EA_NAME, EA_VERSION, _Symbol, AccountInfoString(ACCOUNT_CURRENCY), (g_hedging ? "Hedging" : "Netting"),
               DoubleToString(cs, 2), DoubleToString(g_tickSize, g_digits),
               DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), g_volDigits),
               DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), g_volDigits),
               SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL), SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL),
               InpMagic);
   PrintFormat("%s: Buy Stop = Ask + %s, Sell Stop = Bid - %s | SL %s | TP %s | trailing %s / %s | rui ro %s%% (%s)",
               EA_NAME, DoubleToString(EntryDistance(), g_digits), DoubleToString(EntryDistance(), g_digits),
               DistText(InpStopLoss), DistText(InpTakeProfit),
               (InpUseTrailing ? DistText(InpTrailTrigger) : "tat"), (InpUseTrailing ? DistText(InpTrailDistance) : "tat"),
               DoubleToString(InpRiskPercent, 3), EnumToString(InpLotMode));
   DrawPanel();
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//| Expert deinitialization                                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   if(reason == REASON_REMOVE && InpDeleteOnRemove)
      DeleteAllPending("go EA khoi chart");
   Comment("");
  }

//+------------------------------------------------------------------+
//| Expert tick                                                      |
//+------------------------------------------------------------------+
void OnTick()
  {
   Process();
  }

//+------------------------------------------------------------------+
//| Giao dich moi (khop lenh, cham SL...): xu ly ngay, khong cho tick |
//| -> OCO xoa lenh doi dien va dat cap lenh moi nhanh nhat co the.   |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD)
      return;
   if(trans.symbol != _Symbol)
      return;
   Process();
  }

//+------------------------------------------------------------------+
//| Timer: cap nhat bang thong tin moi giay                          |
//+------------------------------------------------------------------+
void OnTimer()
  {
   DrawPanel();
  }
//+------------------------------------------------------------------+
