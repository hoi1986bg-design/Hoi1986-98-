//+------------------------------------------------------------------+
//|                                              StraddleTrail.mq5   |
//|                                                                  |
//|  Chien luoc dung lai tu video 4 va 5 (MT5 mobile, XAUUSD.e M5,   |
//|  tai khoan ECN co phi hoa hong, 1 lenh/luc, lot 2 roi lot 1):    |
//|                                                                  |
//|  1. KHONG CO LENH -> dat cap lenh cho (~1 giay sau khi dong lenh)|
//|        Buy Stop  = Ask + 1.04 , SL = gia lenh - 1.30, TP + 15.00 |
//|        Sell Stop = Bid - 1.04 , SL = gia lenh + 1.30, TP - 15.00 |
//|  2. Cap lenh cho KEO THEO GIA (chi theo huong lai gan gia):      |
//|        gia giam -> Buy Stop doi xuong, gia tang -> Sell Stop len |
//|        moi lan keo khi lech >= 0.10 (SL/TP di chuyen cung).      |
//|  3. Lenh cho nao khop -> xoa lenh cho con lai (OCO).             |
//|  4. Lenh dang mo: GIU NGUYEN SL ban dau (1.30) cho toi khi lai   |
//|     dat 0.65 -> tu do Trailing bam gia dong lenh cach 0.35:      |
//|        Buy : SL = Bid - 0.35  |  Sell: SL = Ask + 0.35           |
//|     (lan dau SL nhay len >= gia vao + 0.30 -> lenh khong con lo) |
//|  5. Lenh dong (SL hoac trailing) -> KHONG dao chieu, quay lai    |
//|     buoc 1. Lenh thua luon dung -1.30, TP 15.00 gan nhu khong    |
//|     bao gio cham.                                                |
//|                                                                  |
//|  Kiem chung bang lich su 34 lenh trong video 5 (17:21 - 17:42):  |
//|  moi lenh thua = -1.30, lenh thang nho nhat = +0.30.             |
//|                                                                  |
//|  Don vi "pip": pip = point x10 neu symbol co 3 hoac 5 so le,     |
//|  nguoc lai pip = point. Vang XAUUSD (2 hoac 3 so le):            |
//|  1 pip = 0.01$ -> 100 pip = 1.00$.                               |
//|                                                                  |
//|  Chay duoc tai khoan HEDGING va NETTING (chi giu 1 lenh).        |
//+------------------------------------------------------------------+
#property copyright   "hoi1986"
#property version     "1.00"
#property description "Straddle Trail: cap Buy Stop/Sell Stop keo theo gia, SL 1.30, TP 15.00, trailing 0.35 khi lai >= 0.65."
#property description "Mac dinh = thong so doc tu video 4-5 (XAUUSD): lenh cho +/-1.04$, khong dao chieu, cho 1 giay roi dat lai cap lenh cho."
#property description "Tu thich ung so le, hau to symbol, kieu khop lenh, het han lenh cho, stops/freeze level, lot step (USD / CENT / ECN)."

//+------------------------------------------------------------------+
//| Enums                                                            |
//+------------------------------------------------------------------+
enum ENUM_SRT_LOT_MODE
  {
   SRT_LOT_FIXED   = 0, // Lot co dinh
   SRT_LOT_BALANCE = 1, // Lot theo so du (giu ti le lot/so du nhu video)
   SRT_LOT_RISK    = 2  // Lot theo % rui ro tren SL
  };

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+
input group "=== VAO LENH KHI DUNG NGOAI (cap Buy Stop / Sell Stop) ==="
input double InpEntryPips             = 104;   // Khoang cach lenh cho: BuyStop=Ask+X, SellStop=Bid-X (pip)
input int    InpFlatWaitSec           = 1;     // Cho bao nhieu giay sau khi dong lenh moi dat cap lenh cho
input double InpPendingFollowPips     = 10;    // Keo cap lenh cho theo gia khi gia di xa them X pip (0 = giu nguyen)

input group "=== DAO CHIEU KHI DINH SL (Stop & Reverse) ==="
input bool   InpReverseOnSL           = false; // Lenh bi SL -> mo ngay lenh nguoc chieu (video 4-5: khong)
input double InpReverseMaxProfitPips  = 0;     // Khong dao chieu neu lenh vua dong lai >= X pip (0 = luon dao)
input int    InpReverseWindowSec      = 10;    // Chi dao chieu trong X giay sau khi SL khop

input group "=== KHOI LUONG ==="
input ENUM_SRT_LOT_MODE InpLotMode    = SRT_LOT_BALANCE; // Cach tinh lot
input double InpFixedLot              = 0.01;  // Lot co dinh (che do Lot co dinh)
input double InpLotPerStep            = 0.01;  // Lot cho moi buoc so du (che do theo so du)
input double InpBalanceStep           = 366;   // So du cho moi buoc (video 5: 1 lot / 36,635 USD)
input double InpRiskPercent           = 0.7;   // % so du chap nhan mat tren 1 lenh (che do rui ro)
input double InpMaxLot                = 0;     // Lot toi da cho phep (0 = theo san)

input group "=== CAT LO / TRAILING ==="
input double InpStopLossPips          = 130;   // Stop Loss ban dau (pip)
input bool   InpSLFromClosePrice      = false; // SL tinh tu gia dong (Bid/Ask) thay vi gia vao lenh
input double InpTrailingPips          = 35;    // Trailing: SL cach gia dong lenh X pip (0 = tat)
input double InpTrailingStepPips      = 1;     // Buoc doi SL toi thieu (pip)
input double InpTrailStartPips        = 65;    // Lai toi thieu (pip) de bat dau trailing (0 = trailing ngay)
input double InpBELockPips            = 0;     // Chi dung khi tat giu SL: chua du lai thi SL dung tai gia vao +/- X pip
input bool   InpHoldSLUntilStart      = true;  // Chua du lai toi thieu: GIU NGUYEN SL ban dau (nhu video)
input double InpTakeProfitPips        = 1500;  // Take Profit (pip, 0 = khong dat) - video: 15.00$

input group "=== BO LOC ==="
input double InpMaxSpreadPips         = 50;    // Spread toi da de vao lenh (pip, 0 = tat)
input bool   InpDeletePendingOnFilter = true;  // Xoa cap lenh cho khi bo loc khong cho vao lenh
input bool   InpUseTimeFilter         = false; // Bat bo loc gio (gio may chu)
input int    InpStartHour             = 1;     // Gio bat dau (0-23)
input int    InpStartMinute           = 5;     // Phut bat dau (0-59)
input int    InpEndHour               = 23;    // Gio ket thuc (0-23)
input int    InpEndMinute             = 50;    // Phut ket thuc (0-59)

input group "=== BAO VE TAI KHOAN (0 = tat) ==="
input double InpMaxDailyLossPct       = 0;     // Lo toi da trong ngay (% so du dau ngay)
input double InpDailyTargetPct        = 0;     // Muc tieu lai trong ngay (% so du dau ngay)

input group "=== KHAC ==="
input ulong  InpMagic                 = 20261207; // Magic number
input string InpOrderComment          = "STR";    // Ghi chu lenh
input double InpSlippagePips          = 10;    // Truot gia toi da cho lenh thi truong (pip)
input int    InpModifyIntervalMs      = 250;   // Khoang cach toi thieu giua 2 lan sua SL (ms, tranh spam san)
input bool   InpDeletePendingOnExit   = true;  // Xoa lenh cho khi go EA khoi bieu do
input bool   InpShowPanel             = true;  // Hien bang thong tin tren bieu do

//+------------------------------------------------------------------+
//| Globals                                                          |
//+------------------------------------------------------------------+
#define EA_NAME   "Straddle Trail v1.00"
#define LOG       "[STR] "
#define MAX_CACHE 16

//--- symbol
string   g_sym        = "";
int      g_digits     = 0;
double   g_point      = 0.0;
double   g_tick       = 0.0;
double   g_pip        = 0.0;
bool     g_isTester   = false;
bool     g_showPanel  = true;

//--- trade settings (tu do theo san)
ENUM_ORDER_TYPE_FILLING g_fillPending   = ORDER_FILLING_RETURN;
ENUM_ORDER_TYPE_FILLING g_fillMarket    = ORDER_FILLING_FOK;
bool                    g_fillPendingOk = false;
bool                    g_fillMarketOk  = false;
ENUM_ORDER_TYPE_TIME    g_typeTime      = ORDER_TIME_GTC;

//--- runtime
ulong    g_entryBlockMs   = 0;     // tam khoa vao lenh den moc nay
ulong    g_mgmtBlockMs    = 0;     // tam khoa sua SL den moc nay
ulong    g_lastModifyMs   = 0;
ulong    g_lastCloseMs    = 0;     // luc lenh gan nhat dong
ulong    g_straddleMs     = 0;     // luc dat cap lenh cho gan nhat
bool     g_revPending     = false; // dang cho dao chieu
ENUM_ORDER_TYPE g_revType = ORDER_TYPE_BUY;
ulong    g_revMs          = 0;
long     g_revFromId      = -1;    // position vua dinh SL
string   g_lastEvent      = "";
string   g_status         = "Khoi dong";
datetime g_dayStart       = 0;
double   g_dayStartBal    = 0.0;
bool     g_dayHalted      = false;
ulong    g_lastPanelMs    = 0;
ulong    g_lastStatsMs    = 0;
ulong    g_lastProcessMs  = 0;
ulong    g_lastErrPrintMs = 0;
uint     g_lastErrCode    = 0;
bool     g_busy           = false;

//--- bo nho dem position (de biet gia vao / SL cuoi khi lenh dong)
long     g_cId[MAX_CACHE];
double   g_cOpen[MAX_CACHE];
double   g_cSL[MAX_CACHE];
int      g_cType[MAX_CACHE];
bool     g_cEaClose[MAX_CACHE];   // EA tu dong lenh vi gia da vuot muc SL
int      g_cN = 0;

//--- thong ke trong ngay
int      g_dTrades = 0;
double   g_dProfit = 0.0;
double   g_dComm   = 0.0;
double   g_dSwap   = 0.0;
double   g_dFee    = 0.0;

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
double P(const double pips) { return pips * g_pip; }

double NormUp(const double price)
  {
   return NormalizeDouble(MathCeil(price / g_tick - 1e-7) * g_tick, g_digits);
  }

double NormDown(const double price)
  {
   return NormalizeDouble(MathFloor(price / g_tick + 1e-7) * g_tick, g_digits);
  }

double StopsLevelDist()  { return (double)SymbolInfoInteger(g_sym, SYMBOL_TRADE_STOPS_LEVEL)  * g_point; }
double FreezeLevelDist() { return (double)SymbolInfoInteger(g_sym, SYMBOL_TRADE_FREEZE_LEVEL) * g_point; }

ulong NowMs()
  {
   if(g_isTester)
     {
      MqlTick t;
      if(SymbolInfoTick(g_sym, t) && t.time_msc > 0)
         return (ulong)t.time_msc;
      return (ulong)TimeCurrent() * 1000;
     }
   return GetTickCount64();
  }

ulong Elapsed(const ulong since)
  {
   ulong now = NowMs();
   return (now >= since) ? now - since : 0;
  }

ulong SlippagePoints()
  {
   double pts = MathRound(P(InpSlippagePips) / g_point);
   return (ulong)MathMax(0.0, pts);
  }

bool IsOwn(const string sym, const long magic)
  {
   return (sym == g_sym && (ulong)magic == InpMagic);
  }

bool IsDone(const uint rc)
  {
   return (rc == TRADE_RETCODE_DONE || rc == TRADE_RETCODE_PLACED || rc == TRADE_RETCODE_DONE_PARTIAL);
  }

string TypeName(const int t)
  {
   switch(t)
     {
      case ORDER_TYPE_BUY:
         return "BUY";
      case ORDER_TYPE_SELL:
         return "SELL";
      case ORDER_TYPE_BUY_STOP:
         return "BUY STOP";
      case ORDER_TYPE_SELL_STOP:
         return "SELL STOP";
     }
   return "?";
  }

void Event(const string s)
  {
   g_lastEvent = TimeToString(TimeCurrent(), TIME_SECONDS) + " " + s;
   Print(LOG, s);
  }

//+------------------------------------------------------------------+
//| Khoang cach (ton trong stops level cua san)                      |
//+------------------------------------------------------------------+
double EntryDist()
  {
   double d = MathMax(P(InpEntryPips), StopsLevelDist() + g_tick);
   return MathMax(d, g_tick);
  }

double SLDist()
  {
   if(InpStopLossPips <= 0.0)
      return 0.0;
   return MathMax(P(InpStopLossPips), StopsLevelDist() + g_tick);
  }

double TPDist()
  {
   if(InpTakeProfitPips <= 0.0)
      return 0.0;
   return MathMax(P(InpTakeProfitPips), StopsLevelDist() + g_tick);
  }

//+------------------------------------------------------------------+
//| Khoi luong                                                       |
//+------------------------------------------------------------------+
double NormalizeLots(double lots)
  {
   double vmin  = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
   double vmax  = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MAX);
   double vstep = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_STEP);
   if(vstep <= 0.0)
      vstep = (vmin > 0.0 ? vmin : 0.01);
   lots = MathFloor(lots / vstep + 1e-7) * vstep;
   if(lots < vmin)
      lots = vmin;
   if(vmax > 0.0 && lots > vmax)
      lots = vmax;
   if(InpMaxLot > 0.0 && lots > InpMaxLot)
      lots = MathMax(vmin, MathFloor(InpMaxLot / vstep + 1e-7) * vstep);
   int vd = (int)MathMax(0.0, MathCeil(-MathLog10(vstep) - 1e-9));
   return NormalizeDouble(lots, vd);
  }

double CalcLots()
  {
   double lots = InpFixedLot;
   double bal  = AccountInfoDouble(ACCOUNT_BALANCE);
   if(InpLotMode == SRT_LOT_BALANCE && InpBalanceStep > 0.0)
      lots = bal / InpBalanceStep * InpLotPerStep;
   else
      if(InpLotMode == SRT_LOT_RISK)
        {
         double sl    = SLDist();
         double tv    = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_VALUE_LOSS);
         if(tv <= 0.0)
            tv = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_VALUE);
         double ts    = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_SIZE);
         if(sl > 0.0 && tv > 0.0 && ts > 0.0)
           {
            double lossPerLot = sl / ts * tv;
            lots = bal * InpRiskPercent / 100.0 / lossPerLot;
           }
        }
   return NormalizeLots(lots);
  }

bool MarginOk(const ENUM_ORDER_TYPE type, const double lots, const double price)
  {
   double margin = 0.0;
   ENUM_ORDER_TYPE mt = (type == ORDER_TYPE_BUY_STOP || type == ORDER_TYPE_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   if(!OrderCalcMargin(mt, g_sym, lots, price, margin))
      return true; // khong tinh duoc -> de may chu quyet dinh
   return (AccountInfoDouble(ACCOUNT_MARGIN_FREE) > margin * 1.05);
  }

//+------------------------------------------------------------------+
//| Kieu het han lenh cho theo san                                   |
//+------------------------------------------------------------------+
void SetupExpiration()
  {
   int mode = (int)SymbolInfoInteger(g_sym, SYMBOL_EXPIRATION_MODE);
   if(mode == 0 || (mode & SYMBOL_EXPIRATION_GTC) != 0)
      g_typeTime = ORDER_TIME_GTC;
   else
      if((mode & SYMBOL_EXPIRATION_DAY) != 0)
         g_typeTime = ORDER_TIME_DAY;
      else
         if((mode & SYMBOL_EXPIRATION_SPECIFIED) != 0)
            g_typeTime = ORDER_TIME_SPECIFIED;
         else
            g_typeTime = ORDER_TIME_SPECIFIED_DAY;
  }

datetime ExpirationTime()
  {
   if(g_typeTime == ORDER_TIME_SPECIFIED || g_typeTime == ORDER_TIME_SPECIFIED_DAY)
      return TimeCurrent() + 86400;
   return 0;
  }

//+------------------------------------------------------------------+
//| Gui lenh, tu thu FOK / IOC / RETURN neu san tu choi kieu khop    |
//+------------------------------------------------------------------+
void AddFill(ENUM_ORDER_TYPE_FILLING &arr[], int &n, const ENUM_ORDER_TYPE_FILLING v)
  {
   for(int i = 0; i < n; i++)
      if(arr[i] == v)
         return;
   if(n < ArraySize(arr))
     {
      arr[n] = v;
      n++;
     }
  }

bool SendRequest(MqlTradeRequest &req, MqlTradeResult &res, const bool needFill, const bool isPending)
  {
   if(!needFill)
     {
      ZeroMemory(res);
      bool sent = OrderSend(req, res);
      return (sent && IsDone(res.retcode));
     }

   ENUM_ORDER_TYPE_FILLING cand[4];
   int n = 0;
   if(isPending && g_fillPendingOk)
      AddFill(cand, n, g_fillPending);
   if(!isPending && g_fillMarketOk)
      AddFill(cand, n, g_fillMarket);
   long flags = SymbolInfoInteger(g_sym, SYMBOL_FILLING_MODE);
   if((flags & SYMBOL_FILLING_FOK) != 0)
      AddFill(cand, n, ORDER_FILLING_FOK);
   if((flags & SYMBOL_FILLING_IOC) != 0)
      AddFill(cand, n, ORDER_FILLING_IOC);
   AddFill(cand, n, ORDER_FILLING_RETURN);
   AddFill(cand, n, ORDER_FILLING_FOK);
   AddFill(cand, n, ORDER_FILLING_IOC);

   for(int i = 0; i < n; i++)
     {
      req.type_filling = cand[i];
      ZeroMemory(res);
      bool sent = OrderSend(req, res);
      if(sent && IsDone(res.retcode))
        {
         if(isPending)
           {
            g_fillPending   = cand[i];
            g_fillPendingOk = true;
           }
         else
           {
            g_fillMarket   = cand[i];
            g_fillMarketOk = true;
           }
         return true;
        }
      if(res.retcode != TRADE_RETCODE_INVALID_FILL)
         return false;
     }
   return false;
  }

//+------------------------------------------------------------------+
//| Xu ly loi: tam dung hop ly, khong spam may chu                   |
//+------------------------------------------------------------------+
void OnTradeFail(const string what, const MqlTradeResult &res, const bool entry)
  {
   uint  rc   = res.retcode;
   ulong wait = 1000;
   switch(rc)
     {
      case TRADE_RETCODE_REQUOTE:
      case TRADE_RETCODE_PRICE_CHANGED:
      case TRADE_RETCODE_PRICE_OFF:
      case TRADE_RETCODE_INVALID_PRICE:
      case TRADE_RETCODE_INVALID_STOPS:
      case TRADE_RETCODE_FROZEN:
      case TRADE_RETCODE_NO_CHANGES:
      case TRADE_RETCODE_ORDER_CHANGED:
      case 10035: // INVALID_ORDER
      case 10036: // POSITION_CLOSED
         wait = 0;      // thu lai o tick sau
         break;
      case TRADE_RETCODE_TOO_MANY_REQUESTS:
      case TRADE_RETCODE_CONNECTION:
      case TRADE_RETCODE_TIMEOUT:
      case TRADE_RETCODE_LOCKED:
         wait = 2000;
         break;
      case TRADE_RETCODE_NO_MONEY:
      case TRADE_RETCODE_LIMIT_ORDERS:
      case TRADE_RETCODE_LIMIT_VOLUME:
      case 10040: // LIMIT_POSITIONS
         wait = 15000;
         break;
      case TRADE_RETCODE_MARKET_CLOSED:
      case TRADE_RETCODE_TRADE_DISABLED:
      case TRADE_RETCODE_SERVER_DISABLES_AT:
      case TRADE_RETCODE_CLIENT_DISABLES_AT:
      case TRADE_RETCODE_ONLY_REAL:
      case 10042: // LONG_ONLY
      case 10043: // SHORT_ONLY
      case 10044: // CLOSE_ONLY
         wait = 60000;
         break;
      default:
         wait = 1000;
         break;
     }

   ulong until = NowMs() + wait;
   if(entry)
     {
      if(until > g_entryBlockMs)
         g_entryBlockMs = until;
     }
   else
     {
      if(until > g_mgmtBlockMs)
         g_mgmtBlockMs = until;
     }

   ulong now = NowMs();
   if(rc != g_lastErrCode || now < g_lastErrPrintMs || now - g_lastErrPrintMs >= 5000)
     {
      PrintFormat(LOG + "%s that bai: retcode=%u (%s), loi=%d", what, rc, res.comment, GetLastError());
      g_lastErrCode    = rc;
      g_lastErrPrintMs = now;
     }
  }

//+------------------------------------------------------------------+
//| Bo nho dem position                                              |
//+------------------------------------------------------------------+
int CacheFind(const long id)
  {
   for(int i = 0; i < g_cN; i++)
      if(g_cId[i] == id)
         return i;
   return -1;
  }

void CachePut(const long id, const int type, const double open, const double sl)
  {
   int k = CacheFind(id);
   if(k < 0)
     {
      if(g_cN < MAX_CACHE)
        {
         k = g_cN;
         g_cN++;
        }
      else
        {
         //--- day: bo phan tu cu nhat
         for(int i = 1; i < MAX_CACHE; i++)
           {
            g_cId[i - 1]      = g_cId[i];
            g_cOpen[i - 1]    = g_cOpen[i];
            g_cSL[i - 1]      = g_cSL[i];
            g_cType[i - 1]    = g_cType[i];
            g_cEaClose[i - 1] = g_cEaClose[i];
           }
         k = MAX_CACHE - 1;
        }
      g_cEaClose[k] = false;
     }
   g_cId[k]   = id;
   g_cType[k] = type;
   g_cOpen[k] = open;
   g_cSL[k]   = sl;
  }

void CacheRemove(const long id)
  {
   int k = CacheFind(id);
   if(k < 0)
      return;
   for(int i = k + 1; i < g_cN; i++)
     {
      g_cId[i - 1]      = g_cId[i];
      g_cOpen[i - 1]    = g_cOpen[i];
      g_cSL[i - 1]      = g_cSL[i];
      g_cType[i - 1]    = g_cType[i];
      g_cEaClose[i - 1] = g_cEaClose[i];
     }
   g_cN--;
  }

//+------------------------------------------------------------------+
//| Cac lenh giao dich co ban                                        |
//+------------------------------------------------------------------+
void PendingStops(const ENUM_ORDER_TYPE type, const double price, const double spread, double &sl, double &tp)
  {
   double slDist = SLDist();
   double tpDist = TPDist();
   double extra  = InpSLFromClosePrice ? spread : 0.0;
   sl = 0.0;
   tp = 0.0;
   if(type == ORDER_TYPE_BUY_STOP)
     {
      if(slDist > 0.0)
         sl = NormDown(price - extra - slDist);
      if(tpDist > 0.0)
         tp = NormUp(price + tpDist);
     }
   else
     {
      if(slDist > 0.0)
         sl = NormUp(price + extra + slDist);
      if(tpDist > 0.0)
         tp = NormDown(price - tpDist);
     }
  }

bool PlacePending(const ENUM_ORDER_TYPE type, const double price, const double spread, const double lots)
  {
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   double sl = 0.0, tp = 0.0;
   PendingStops(type, price, spread, sl, tp);
   req.action     = TRADE_ACTION_PENDING;
   req.symbol     = g_sym;
   req.magic      = InpMagic;
   req.volume     = lots;
   req.type       = type;
   req.price      = price;
   req.sl         = sl;
   req.tp         = tp;
   req.deviation  = SlippagePoints();
   req.type_time  = g_typeTime;
   req.expiration = ExpirationTime();
   req.comment    = InpOrderComment;
   if(SendRequest(req, res, true, true))
     {
      Event(StringFormat("Dat %s %.2f lot @ %s, SL %s", TypeName(type), lots,
                         DoubleToString(price, g_digits), DoubleToString(sl, g_digits)));
      return true;
     }
   OnTradeFail("Dat " + TypeName(type), res, true);
   return false;
  }

bool ModifyPending(const ulong ticket, const ENUM_ORDER_TYPE type, const double price, const double spread)
  {
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   double sl = 0.0, tp = 0.0;
   PendingStops(type, price, spread, sl, tp);
   req.action     = TRADE_ACTION_MODIFY;
   req.order      = ticket;
   req.symbol     = g_sym;
   req.magic      = InpMagic;
   req.price      = price;
   req.sl         = sl;
   req.tp         = tp;
   req.type_time  = g_typeTime;
   req.expiration = ExpirationTime();
   if(SendRequest(req, res, false, true))
      return true;
   OnTradeFail("Keo " + TypeName(type), res, true);
   return false;
  }

bool DeletePending(const ulong ticket)
  {
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action = TRADE_ACTION_REMOVE;
   req.order  = ticket;
   req.symbol = g_sym;
   req.magic  = InpMagic;
   if(SendRequest(req, res, false, true))
      return true;
   OnTradeFail("Xoa lenh cho", res, true);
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
   req.symbol   = g_sym;
   req.magic    = InpMagic;
   req.sl       = sl;
   req.tp       = tp;
   g_lastModifyMs = NowMs();
   if(SendRequest(req, res, false, false))
      return true;
   OnTradeFail("Sua SL", res, false);
   return false;
  }

bool ClosePosition(const ulong ticket, const ENUM_POSITION_TYPE type, const double volume)
  {
   MqlTick tk;
   if(!SymbolInfoTick(g_sym, tk))
      return false;
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action    = TRADE_ACTION_DEAL;
   req.position  = ticket;
   req.symbol    = g_sym;
   req.magic     = InpMagic;
   req.volume    = volume;
   req.deviation = SlippagePoints();
   req.comment   = InpOrderComment;
   if(type == POSITION_TYPE_BUY)
     {
      req.type  = ORDER_TYPE_SELL;
      req.price = tk.bid;
     }
   else
     {
      req.type  = ORDER_TYPE_BUY;
      req.price = tk.ask;
     }
   if(SendRequest(req, res, true, false))
      return true;
   OnTradeFail("Dong lenh", res, false);
   return false;
  }

//--- Mo lenh thi truong (dao chieu). SL tinh tu gia vao (hoac gia dong).
bool OpenMarket(const ENUM_ORDER_TYPE type, const MqlTick &tk, const double lots)
  {
   double slDist = SLDist();
   double tpDist = TPDist();
   double price  = (type == ORDER_TYPE_BUY) ? tk.ask : tk.bid;
   double sl = 0.0, tp = 0.0;
   if(type == ORDER_TYPE_BUY)
     {
      double ref = InpSLFromClosePrice ? tk.bid : tk.ask;
      if(slDist > 0.0)
         sl = NormDown(ref - slDist);
      if(tpDist > 0.0)
         tp = NormUp(tk.ask + tpDist);
     }
   else
     {
      double ref = InpSLFromClosePrice ? tk.ask : tk.bid;
      if(slDist > 0.0)
         sl = NormUp(ref + slDist);
      if(tpDist > 0.0)
         tp = NormDown(tk.bid - tpDist);
     }

   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action    = TRADE_ACTION_DEAL;
   req.symbol    = g_sym;
   req.magic     = InpMagic;
   req.volume    = lots;
   req.type      = type;
   req.price     = price;
   req.sl        = sl;
   req.tp        = tp;
   req.deviation = SlippagePoints();
   req.comment   = InpOrderComment;
   if(SendRequest(req, res, true, false))
     {
      Event(StringFormat("DAO CHIEU -> %s %.2f lot @ %s, SL %s", TypeName(type), lots,
                         DoubleToString(res.price > 0.0 ? res.price : price, g_digits), DoubleToString(sl, g_digits)));
      return true;
     }
//--- mot so san ECN khong nhan SL/TP kem lenh thi truong -> mo khong SL, tick sau EA tu dat SL
   if(res.retcode == TRADE_RETCODE_INVALID_STOPS && (sl > 0.0 || tp > 0.0))
     {
      req.sl = 0.0;
      req.tp = 0.0;
      if(SendRequest(req, res, true, false))
        {
         Event(StringFormat("DAO CHIEU -> %s %.2f lot (san khong nhan SL kem lenh, EA se dat SL ngay)",
                            TypeName(type), lots));
         return true;
        }
     }
   OnTradeFail("Mo lenh dao chieu " + TypeName(type), res, true);
   return false;
  }

//+------------------------------------------------------------------+
//| Quan ly lenh dang mo: SL ban dau + Trailing Stop                 |
//+------------------------------------------------------------------+
int ManagePositions(const MqlTick &tk)
  {
   int    count    = 0;
   bool   canMod   = (NowMs() >= g_mgmtBlockMs);
   if(canMod && !g_isTester && InpModifyIntervalMs > 0 && Elapsed(g_lastModifyMs) < (ulong)InpModifyIntervalMs)
      canMod = false;

   double slDist  = SLDist();
   double trDist  = (InpTrailingPips > 0.0) ? MathMax(P(InpTrailingPips), StopsLevelDist() + g_tick) : 0.0;
   double trStep  = MathMax(P(InpTrailingStepPips), g_tick);
   double trStart = P(InpTrailStartPips);
   double beLock  = P(InpBELockPips);
   double stops   = StopsLevelDist();
   double freeze  = FreezeLevelDist();
   double half    = g_tick * 0.5;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(!IsOwn(PositionGetString(POSITION_SYMBOL), PositionGetInteger(POSITION_MAGIC)))
         continue;
      count++;

      ENUM_POSITION_TYPE type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      long   id   = PositionGetInteger(POSITION_IDENTIFIER);
      double open = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl   = PositionGetDouble(POSITION_SL);
      double tp   = PositionGetDouble(POSITION_TP);
      double vol  = PositionGetDouble(POSITION_VOLUME);
      CachePut(id, (int)type, open, sl);

      if(!canMod)
         continue;

      double target = sl;
      if(type == POSITION_TYPE_BUY)
        {
         double price = tk.bid;
         //--- chua co SL (san ECN tu choi SL kem lenh...) -> dat SL ban dau
         if(sl <= 0.0 && slDist > 0.0)
            target = NormDown((InpSLFromClosePrice ? price : open) - slDist);
         //--- Trailing: SL = Bid - T
         if(trDist > 0.0)
           {
            double cand = NormDown(price - trDist);
            bool   hold = false;
            if(trStart > 0.0 && price - open < trStart - half)
              {
               if(InpHoldSLUntilStart)
                  hold = true;                                 // chua du lai: giu nguyen SL ban dau
               else
                  cand = MathMin(cand, NormDown(open + beLock)); // chua du lai: SL dung o diem hoa von
              }
            if(!hold && cand > target + half && (target <= 0.0 || cand >= target + trStep - half))
               target = cand;
           }
         if(target <= 0.0 || MathAbs(target - sl) < half)
            continue;
         if(price <= target)                  // gia da vuot qua muc SL -> dong ngay
           {
            int k = CacheFind(id);
            if(k >= 0)
              {
               g_cEaClose[k] = true;
               g_cSL[k]      = target;
              }
            ClosePosition(ticket, type, vol);
            continue;
           }
         if(price - target < stops)           // qua gan theo quy dinh san
            continue;
         if(sl > 0.0 && freeze > 0.0 && price - sl <= freeze) // SL dang bi dong bang
            continue;
         if(ModifySL(ticket, target, tp))
            CachePut(id, (int)type, open, target);
        }
      else
        {
         double price = tk.ask;
         if(sl <= 0.0 && slDist > 0.0)
            target = NormUp((InpSLFromClosePrice ? price : open) + slDist);
         //--- Trailing: SL = Ask + T
         if(trDist > 0.0)
           {
            double cand = NormUp(price + trDist);
            bool   hold = false;
            if(trStart > 0.0 && open - price < trStart - half)
              {
               if(InpHoldSLUntilStart)
                  hold = true;
               else
                  cand = MathMax(cand, NormUp(open - beLock));
              }
            if(!hold && (target <= 0.0 || cand < target - half) && (target <= 0.0 || cand <= target - trStep + half))
               target = cand;
           }
         if(target <= 0.0 || MathAbs(target - sl) < half)
            continue;
         if(price >= target)
           {
            int k = CacheFind(id);
            if(k >= 0)
              {
               g_cEaClose[k] = true;
               g_cSL[k]      = target;
              }
            ClosePosition(ticket, type, vol);
            continue;
           }
         if(target - price < stops)
            continue;
         if(sl > 0.0 && freeze > 0.0 && sl - price <= freeze)
            continue;
         if(ModifySL(ticket, target, tp))
            CachePut(id, (int)type, open, target);
        }
     }
   return count;
  }

//--- co position nao cua EA khac position 'id' khong
bool HasPositionOtherThan(const long id)
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t == 0)
         continue;
      if(!IsOwn(PositionGetString(POSITION_SYMBOL), PositionGetInteger(POSITION_MAGIC)))
         continue;
      if(PositionGetInteger(POSITION_IDENTIFIER) != id)
         return true;
     }
   return false;
  }

//+------------------------------------------------------------------+
//| Lenh cho cua EA                                                  |
//+------------------------------------------------------------------+
void ScanPendings(ulong &buyT, double &buyP, ulong &sellT, double &sellP, int &others)
  {
   buyT = 0;
   sellT = 0;
   buyP = 0.0;
   sellP = 0.0;
   others = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(!IsOwn(OrderGetString(ORDER_SYMBOL), OrderGetInteger(ORDER_MAGIC)))
         continue;
      ENUM_ORDER_TYPE ot = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(ot == ORDER_TYPE_BUY_STOP && buyT == 0)
        {
         buyT = t;
         buyP = OrderGetDouble(ORDER_PRICE_OPEN);
        }
      else
         if(ot == ORDER_TYPE_SELL_STOP && sellT == 0)
           {
            sellT = t;
            sellP = OrderGetDouble(ORDER_PRICE_OPEN);
           }
         else
            others++;
     }
  }

int DeleteAllPendings()
  {
   int n = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(!IsOwn(OrderGetString(ORDER_SYMBOL), OrderGetInteger(ORDER_MAGIC)))
         continue;
      ENUM_ORDER_TYPE ot = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(ot == ORDER_TYPE_BUY || ot == ORDER_TYPE_SELL)
         continue; // lenh thi truong dang xu ly
      if(DeletePending(t))
         n++;
     }
   return n;
  }

void CloseAllPositions()
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(!IsOwn(PositionGetString(POSITION_SYMBOL), PositionGetInteger(POSITION_MAGIC)))
         continue;
      ClosePosition(ticket, (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE), PositionGetDouble(POSITION_VOLUME));
     }
  }

//--- Dat cap lenh cho quanh gia (thieu ben nao dat ben do)
void PlaceStraddle(const MqlTick &tk, const bool needBuy, const bool needSell)
  {
   ENUM_SYMBOL_TRADE_MODE tm = (ENUM_SYMBOL_TRADE_MODE)SymbolInfoInteger(g_sym, SYMBOL_TRADE_MODE);
   double d      = EntryDist();
   double spread = tk.ask - tk.bid;
   double lots   = CalcLots();
   if(needBuy && tm != SYMBOL_TRADE_MODE_SHORTONLY)
     {
      double price = NormUp(tk.ask + d);
      if(MarginOk(ORDER_TYPE_BUY_STOP, lots, price))
         PlacePending(ORDER_TYPE_BUY_STOP, price, spread, lots);
      else
         g_status = "Khong du ky quy de dat Buy Stop";
     }
   if(needSell && tm != SYMBOL_TRADE_MODE_LONGONLY)
     {
      double price = NormDown(tk.bid - d);
      if(MarginOk(ORDER_TYPE_SELL_STOP, lots, price))
         PlacePending(ORDER_TYPE_SELL_STOP, price, spread, lots);
      else
         g_status = "Khong du ky quy de dat Sell Stop";
     }
  }

//--- Tuy chon: keo cap lenh cho theo gia neu gia bo di qua xa
void FollowPendings(const MqlTick &tk, const ulong buyT, const double buyP, const ulong sellT, const double sellP)
  {
   if(InpPendingFollowPips <= 0.0)
      return;
   double d      = EntryDist();
   double step   = MathMax(P(InpPendingFollowPips), g_tick) - g_tick * 0.5; // dung sai lam tron
   double spread = tk.ask - tk.bid;
   double freeze = FreezeLevelDist();
//--- gia di xuong xa -> keo Buy Stop xuong
   if(buyT > 0)
     {
      double want = NormUp(tk.ask + d);
      if(buyP - want >= step && buyP - tk.ask > freeze)
         ModifyPending(buyT, ORDER_TYPE_BUY_STOP, want, spread);
     }
//--- gia di len xa -> keo Sell Stop len
   if(sellT > 0)
     {
      double want = NormDown(tk.bid - d);
      if(want - sellP >= step && tk.bid - sellP > freeze)
         ModifyPending(sellT, ORDER_TYPE_SELL_STOP, want, spread);
     }
  }

//+------------------------------------------------------------------+
//| Kiem tra quyen giao dich                                         |
//+------------------------------------------------------------------+
bool TradingAllowed(string &why)
  {
   if(g_isTester)
      return true;
   if(TerminalInfoInteger(TERMINAL_CONNECTED) == 0)
     {
      why = "Mat ket noi may chu";
      return false;
     }
   if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) == 0)
     {
      why = "Nut Algo Trading tren terminal dang TAT";
      return false;
     }
   if(MQLInfoInteger(MQL_TRADE_ALLOWED) == 0)
     {
      why = "EA chua duoc phep giao dich (tick 'Allow Algo Trading')";
      return false;
     }
   if(AccountInfoInteger(ACCOUNT_TRADE_ALLOWED) == 0)
     {
      why = "Tai khoan khong duoc phep giao dich (dang dung mat khau investor?)";
      return false;
     }
   if(AccountInfoInteger(ACCOUNT_TRADE_EXPERT) == 0)
     {
      why = "San khong cho phep giao dich bang EA tren tai khoan nay";
      return false;
     }
   return true;
  }

//+------------------------------------------------------------------+
//| Bo loc vao lenh                                                  |
//+------------------------------------------------------------------+
bool InTradingTime()
  {
   if(!InpUseTimeFilter)
      return true;
   MqlDateTime s;
   TimeToStruct(TimeCurrent(), s);
   int now = s.hour * 60 + s.min;
   int st  = InpStartHour * 60 + InpStartMinute;
   int en  = InpEndHour * 60 + InpEndMinute;
   if(st == en)
      return true;
   if(st < en)
      return (now >= st && now < en);
   return (now >= st || now < en); // khung gio qua dem
  }

bool EntryFiltersOk(const MqlTick &tk, string &why)
  {
   if(g_dayHalted)
     {
      why = "Da cham gioi han trong ngay -> tam dung den ngay moi";
      return false;
     }
   double spread = tk.ask - tk.bid;
   if(InpMaxSpreadPips > 0.0 && spread > P(InpMaxSpreadPips) + g_tick * 0.5)
     {
      why = StringFormat("Spread cao %.1f pip > %.1f pip -> tam dung vao lenh", spread / g_pip, InpMaxSpreadPips);
      return false;
     }
   if(!InTradingTime())
     {
      why = "Ngoai khung gio giao dich";
      return false;
     }
   ENUM_SYMBOL_TRADE_MODE tm = (ENUM_SYMBOL_TRADE_MODE)SymbolInfoInteger(g_sym, SYMBOL_TRADE_MODE);
   if(tm == SYMBOL_TRADE_MODE_DISABLED || tm == SYMBOL_TRADE_MODE_CLOSEONLY)
     {
      why = "San khong cho mo lenh moi tren ma nay";
      return false;
     }
   return true;
  }

//+------------------------------------------------------------------+
//| Gioi han lai/lo trong ngay (luu qua Global Variables)            |
//+------------------------------------------------------------------+
string GvName(const string key)
  {
   return "STR_" + (string)AccountInfoInteger(ACCOUNT_LOGIN) + "_" + (string)InpMagic + "_" + key;
  }

void CheckNewDay()
  {
   MqlDateTime s;
   TimeToStruct(TimeCurrent(), s);
   s.hour = 0;
   s.min  = 0;
   s.sec  = 0;
   datetime ds = StructToTime(s);
   if(ds == g_dayStart)
      return;
   g_dayStart = ds;

   string gd = GvName("D"), gb = GvName("B"), gh = GvName("H");
   if(GlobalVariableCheck(gd) && (datetime)(long)GlobalVariableGet(gd) == ds && GlobalVariableCheck(gb))
     {
      g_dayStartBal = GlobalVariableGet(gb);
      g_dayHalted   = (GlobalVariableCheck(gh) && GlobalVariableGet(gh) > 0.5);
     }
   else
     {
      g_dayStartBal = AccountInfoDouble(ACCOUNT_BALANCE);
      g_dayHalted   = false;
      GlobalVariableSet(gd, (double)ds);
      GlobalVariableSet(gb, g_dayStartBal);
      GlobalVariableSet(gh, 0.0);
     }
   g_lastStatsMs = 0;
  }

bool CheckDailyGuard()
  {
   if(InpMaxDailyLossPct <= 0.0 && InpDailyTargetPct <= 0.0)
      return false;
   if(g_dayHalted)
      return true;
   if(g_dayStartBal <= 0.0)
      return false;
   double pnl = AccountInfoDouble(ACCOUNT_EQUITY) - g_dayStartBal;
   string reason = "";
   if(InpMaxDailyLossPct > 0.0 && pnl <= -g_dayStartBal * InpMaxDailyLossPct / 100.0)
      reason = StringFormat("lo trong ngay %.2f (>= %.2f%%)", pnl, InpMaxDailyLossPct);
   else
      if(InpDailyTargetPct > 0.0 && pnl >= g_dayStartBal * InpDailyTargetPct / 100.0)
         reason = StringFormat("dat muc tieu ngay %.2f (>= %.2f%%)", pnl, InpDailyTargetPct);
   if(reason == "")
      return false;
   g_dayHalted  = true;
   g_revPending = false;
   GlobalVariableSet(GvName("H"), 1.0);
   Event("Tam dung den ngay moi: " + reason + ". Dong toan bo lenh cua EA.");
   return true;
  }

//+------------------------------------------------------------------+
//| Thong ke trong ngay                                              |
//+------------------------------------------------------------------+
void UpdateDailyStats()
  {
   g_dTrades = 0;
   g_dProfit = 0.0;
   g_dComm   = 0.0;
   g_dSwap   = 0.0;
   g_dFee    = 0.0;
   if(g_dayStart <= 0)
      return;
   if(!HistorySelect(g_dayStart, TimeCurrent() + 86400))
      return;
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
     {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0)
         continue;
      if(!IsOwn(HistoryDealGetString(d, DEAL_SYMBOL), HistoryDealGetInteger(d, DEAL_MAGIC)))
         continue;
      if((ENUM_DEAL_ENTRY)HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN)
         g_dTrades++;
      g_dProfit += HistoryDealGetDouble(d, DEAL_PROFIT);
      g_dComm   += HistoryDealGetDouble(d, DEAL_COMMISSION);
      g_dSwap   += HistoryDealGetDouble(d, DEAL_SWAP);
      g_dFee    += HistoryDealGetDouble(d, DEAL_FEE);
     }
  }

//+------------------------------------------------------------------+
//| Bang thong tin                                                   |
//+------------------------------------------------------------------+
void UpdatePanel(const bool force)
  {
   if(!g_showPanel)
      return;
   ulong now = GetTickCount64();
   if(!force && now >= g_lastPanelMs && now - g_lastPanelMs < 500)
      return;
   g_lastPanelMs = now;

   MqlTick tk;
   if(!SymbolInfoTick(g_sym, tk))
      return;
   string cur = AccountInfoString(ACCOUNT_CURRENCY);
   double net = g_dProfit + g_dComm + g_dSwap + g_dFee;
   double fl  = 0.0;
   string pos = "Khong co";
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t == 0 || !IsOwn(PositionGetString(POSITION_SYMBOL), PositionGetInteger(POSITION_MAGIC)))
         continue;
      fl += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
      pos = StringFormat("%s %.2f @ %s | SL %s",
                         (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? "BUY" : "SELL"),
                         PositionGetDouble(POSITION_VOLUME),
                         DoubleToString(PositionGetDouble(POSITION_PRICE_OPEN), g_digits),
                         DoubleToString(PositionGetDouble(POSITION_SL), g_digits));
     }
   ulong bT = 0, sT = 0;
   double bP = 0.0, sP = 0.0;
   int oth = 0;
   ScanPendings(bT, bP, sT, sP, oth);

   string s = EA_NAME + "\n";
   s += StringFormat("%s | Magic %s | 1 pip = %s | Spread %.1f pip (toi da %.1f)\n",
                     g_sym, (string)InpMagic, DoubleToString(g_pip, g_digits), (tk.ask - tk.bid) / g_pip, InpMaxSpreadPips);
   s += StringFormat("Lenh cho +/-%s | SL %s | Trailing %s | Dao chieu: %s | Lot %.2f\n",
                     DoubleToString(EntryDist(), g_digits), DoubleToString(SLDist(), g_digits),
                     DoubleToString(P(InpTrailingPips), g_digits), (InpReverseOnSL ? "BAT" : "TAT"), CalcLots());
   s += "Lenh mo: " + pos + StringFormat(" | Tha noi %.2f %s\n", fl, cur);
   s += StringFormat("Lenh cho: Buy Stop %s | Sell Stop %s\n",
                     (bT > 0 ? DoubleToString(bP, g_digits) : "-"), (sT > 0 ? DoubleToString(sP, g_digits) : "-"));
   s += StringFormat("Hom nay: %d lenh | Lai gop %.2f | Phi %.2f | Swap %.2f | RONG %.2f %s\n",
                     g_dTrades, g_dProfit, g_dComm + g_dFee, g_dSwap, net, cur);
   s += "Trang thai: " + g_status + "\n";
   s += "Su kien: " + g_lastEvent;
   Comment(s);
  }

//+------------------------------------------------------------------+
//| Vong xu ly chinh                                                 |
//+------------------------------------------------------------------+
void ProcessCore()
  {
   MqlTick tk;
   if(!SymbolInfoTick(g_sym, tk) || tk.bid <= 0.0 || tk.ask <= 0.0 || tk.ask < tk.bid)
      return;
   g_lastProcessMs = GetTickCount64();
   CheckNewDay();

   string why = "";
   if(!TradingAllowed(why))
     {
      g_status = why;
      return;
     }

//--- 1. Quan ly lenh dang mo (SL + trailing)
   int nPos = ManagePositions(tk);

//--- bao ve ngay
   if(CheckDailyGuard())
     {
      CloseAllPositions();
      DeleteAllPendings();
      g_status = "Da cham gioi han trong ngay -> tam dung den ngay moi";
      return;
     }

   ulong  buyT = 0, sellT = 0;
   double buyP = 0.0, sellP = 0.0;
   int    others = 0;
   ScanPendings(buyT, buyP, sellT, sellP, others);
   bool canEntry = (NowMs() >= g_entryBlockMs);

//--- 2. Dang co lenh -> xoa lenh cho con lai (OCO), khong vao them
   if(nPos > 0)
     {
      if(g_revPending)
        {
         //--- terminal chua kip xoa position vua dinh SL khoi danh sach -> cho, khong huy dao chieu
         if(HasPositionOtherThan(g_revFromId) || Elapsed(g_revMs) > (ulong)MathMax(1, InpReverseWindowSec) * 1000)
            g_revPending = false;
         else
           {
            g_status = "Cho dao chieu (dang cap nhat danh sach lenh)";
            return;
           }
        }
      if((buyT > 0 || sellT > 0 || others > 0) && canEntry)
        {
         int n = DeleteAllPendings();
         if(n > 0)
            Event(StringFormat("Lenh cho da khop -> xoa %d lenh cho con lai (OCO)", n));
        }
      g_status = "Dang giu lenh, trailing SL";
      return;
     }

   bool filtersOk = EntryFiltersOk(tk, why);

//--- 3. Vua dinh SL -> dao chieu ngay
   if(g_revPending)
     {
      if(Elapsed(g_revMs) > (ulong)MathMax(1, InpReverseWindowSec) * 1000)
        {
         g_revPending = false;
         Event("Qua thoi gian cho dao chieu -> chuyen sang dat cap lenh cho");
        }
      else
        {
         if(!filtersOk)
           {
            g_status = "Cho dao chieu: " + why;
            return;
           }
         if(!canEntry)
           {
            g_status = "Cho dao chieu (dang tam khoa sau loi)";
            return;
           }
         if(buyT > 0 || sellT > 0 || others > 0)
            DeleteAllPendings();
         ENUM_SYMBOL_TRADE_MODE tm = (ENUM_SYMBOL_TRADE_MODE)SymbolInfoInteger(g_sym, SYMBOL_TRADE_MODE);
         bool dirOk = !((g_revType == ORDER_TYPE_BUY && tm == SYMBOL_TRADE_MODE_SHORTONLY) ||
                        (g_revType == ORDER_TYPE_SELL && tm == SYMBOL_TRADE_MODE_LONGONLY));
         double lots = CalcLots();
         if(!dirOk)
           {
            g_revPending = false;
            Event("San chi cho phep 1 chieu -> bo qua dao chieu");
           }
         else
            if(!MarginOk(g_revType, lots, (g_revType == ORDER_TYPE_BUY ? tk.ask : tk.bid)))
              {
               g_revPending = false;
               Event("Khong du ky quy de dao chieu");
              }
            else
              {
               if(OpenMarket(g_revType, tk, lots))
                  g_revPending = false;
               g_status = "Dao chieu";
               return;
              }
        }
     }

//--- 4. Khong co lenh -> cap Buy Stop / Sell Stop
   if(!filtersOk)
     {
      if(InpDeletePendingOnFilter && (buyT > 0 || sellT > 0) && canEntry)
        {
         int n = DeleteAllPendings();
         if(n > 0)
            Event("Bo loc chan vao lenh -> xoa cap lenh cho (" + why + ")");
        }
      g_status = why;
      return;
     }
   if(!canEntry)
     {
      g_status = "Tam khoa vao lenh sau loi tu san";
      return;
     }

   if(buyT == 0 && sellT == 0)
     {
      ulong waitMs = (ulong)MathMax(0, InpFlatWaitSec) * 1000;
      if(g_lastCloseMs > 0 && Elapsed(g_lastCloseMs) < waitMs)
        {
         g_status = StringFormat("Cho %.1fs roi dat cap lenh cho", (double)(waitMs - Elapsed(g_lastCloseMs)) / 1000.0);
         return;
        }
      g_straddleMs = NowMs();
      PlaceStraddle(tk, true, true);
      g_status = "Dat cap lenh cho";
      return;
     }

//--- dang co cap lenh cho: neu 1 ben dat loi thi thu lai trong 5 giay dau (sau do coi nhu ben kia da khop)
   if((buyT == 0 || sellT == 0) && Elapsed(g_straddleMs) < 5000)
      PlaceStraddle(tk, buyT == 0, sellT == 0);
   FollowPendings(tk, buyT, buyP, sellT, sellP);
   g_status = "Cho gia cham lenh cho";
  }

void Process()
  {
   if(g_busy)
      return;
   g_busy = true;
   ProcessCore();
   g_busy = false;
  }

//+------------------------------------------------------------------+
//| Lenh dong -> co dao chieu khong?                                 |
//+------------------------------------------------------------------+
void HandleClosingDeal(const ulong deal)
  {
   if(!HistoryDealSelect(deal))
      return;
   if(!IsOwn(HistoryDealGetString(deal, DEAL_SYMBOL), HistoryDealGetInteger(deal, DEAL_MAGIC)))
      return;
   ENUM_DEAL_ENTRY entry = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal, DEAL_ENTRY);
   if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_OUT_BY)
      return;

   ENUM_DEAL_TYPE   dtype  = (ENUM_DEAL_TYPE)HistoryDealGetInteger(deal, DEAL_TYPE);
   ENUM_DEAL_REASON reason = (ENUM_DEAL_REASON)HistoryDealGetInteger(deal, DEAL_REASON);
   double           price  = HistoryDealGetDouble(deal, DEAL_PRICE);
   long             posId  = HistoryDealGetInteger(deal, DEAL_POSITION_ID);

//--- deal SELL dong lenh BUY va nguoc lai
   if(dtype != DEAL_TYPE_BUY && dtype != DEAL_TYPE_SELL)
      return;
   bool closedBuy = (dtype == DEAL_TYPE_SELL);

//--- gia vao lenh: tu bo nho dem, neu khong co thi tim trong lich su
   int    k       = CacheFind(posId);
   double open    = (k >= 0) ? g_cOpen[k] : 0.0;
   double lastSL  = (k >= 0) ? g_cSL[k] : 0.0;
   bool   eaClose = (k >= 0) ? g_cEaClose[k] : false;
   if(open <= 0.0 && HistorySelectByPosition(posId))
     {
      for(int i = 0; i < HistoryDealsTotal(); i++)
        {
         ulong d = HistoryDealGetTicket(i);
         if(d > 0 && (ENUM_DEAL_ENTRY)HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN)
           {
            open = HistoryDealGetDouble(d, DEAL_PRICE);
            break;
           }
        }
     }
   CacheRemove(posId);
   g_lastCloseMs = NowMs();

//--- dong boi SL? (san ghi ly do SL, hoac EA tu dong vi gia vuot muc SL)
   bool bySL = (reason == DEAL_REASON_SL) || (reason == DEAL_REASON_EXPERT && eaClose);
   if(!bySL && lastSL > 0.0 && reason != DEAL_REASON_CLIENT && reason != DEAL_REASON_MOBILE &&
      reason != DEAL_REASON_WEB && reason != DEAL_REASON_EXPERT && reason != DEAL_REASON_TP &&
      MathAbs(price - lastSL) <= MathMax(P(InpSlippagePips), g_tick * 5.0))
      bySL = true; // san khong ghi ly do: so sanh voi SL cuoi cung

   double profitPips = 0.0;
   if(open > 0.0)
      profitPips = (closedBuy ? price - open : open - price) / g_pip;

   string what = StringFormat("%s dong @ %s (%s), lai %.1f pip", (closedBuy ? "BUY" : "SELL"),
                              DoubleToString(price, g_digits), EnumToString(reason), profitPips);

   if(!bySL || !InpReverseOnSL || g_dayHalted)
     {
      Event(what + " -> cho dat cap lenh cho");
      return;
     }
   if(InpReverseMaxProfitPips > 0.0 && profitPips >= InpReverseMaxProfitPips)
     {
      Event(what + StringFormat(" >= %.0f pip -> KHONG dao chieu, cho dat cap lenh cho", InpReverseMaxProfitPips));
      return;
     }
   g_revPending = true;
   g_revType    = closedBuy ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
   g_revMs      = NowMs();
   g_revFromId  = posId;
   Event(what + " -> dao chieu " + TypeName(g_revType));
  }

//+------------------------------------------------------------------+
//| Expert initialization                                            |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_sym       = _Symbol;
   g_isTester  = (MQLInfoInteger(MQL_TESTER) != 0);
   g_showPanel = InpShowPanel && (!g_isTester || MQLInfoInteger(MQL_VISUAL_MODE) != 0);

   if(!SymbolSelect(g_sym, true))
     {
      Print(LOG, "Khong chon duoc symbol ", g_sym);
      return INIT_FAILED;
     }
   g_digits = (int)SymbolInfoInteger(g_sym, SYMBOL_DIGITS);
   g_point  = SymbolInfoDouble(g_sym, SYMBOL_POINT);
   g_tick   = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_SIZE);
   if(g_point <= 0.0)
      g_point = MathPow(10.0, -g_digits);
   if(g_tick <= 0.0)
      g_tick = g_point;
   g_pip = (g_digits == 3 || g_digits == 5) ? g_point * 10.0 : g_point;

//--- kiem tra tham so
   if(InpEntryPips <= 0.0)
     {
      Print(LOG, "Khoang cach lenh cho phai > 0");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpStopLossPips < 0.0 || InpTrailingPips < 0.0 || InpTrailingStepPips < 0.0 ||
      InpTrailStartPips < 0.0 || InpTakeProfitPips < 0.0 || InpPendingFollowPips < 0.0 ||
      InpReverseMaxProfitPips < 0.0 || InpMaxSpreadPips < 0.0 || InpSlippagePips < 0.0 ||
      InpMaxDailyLossPct < 0.0 || InpDailyTargetPct < 0.0 || InpFlatWaitSec < 0 ||
      InpReverseWindowSec < 0 || InpModifyIntervalMs < 0 || InpMaxLot < 0.0)
     {
      Print(LOG, "Tham so khong duoc am");
      return INIT_PARAMETERS_INCORRECT;
     }
   if((InpLotMode == SRT_LOT_FIXED && InpFixedLot <= 0.0) ||
      (InpLotMode == SRT_LOT_BALANCE && (InpLotPerStep <= 0.0 || InpBalanceStep <= 0.0)) ||
      (InpLotMode == SRT_LOT_RISK && InpRiskPercent <= 0.0))
     {
      Print(LOG, "Thong so lot phai > 0");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpLotMode == SRT_LOT_RISK && InpStopLossPips <= 0.0)
     {
      Print(LOG, "Che do lot theo % rui ro can Stop Loss > 0");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpStopLossPips <= 0.0 && InpTrailingPips <= 0.0)
      Print(LOG, "CANH BAO: khong co SL va khong co trailing -> lenh khong bao gio tu dong, khong dao chieu duoc");
   if(InpStartHour < 0 || InpStartHour > 23 || InpEndHour < 0 || InpEndHour > 23 ||
      InpStartMinute < 0 || InpStartMinute > 59 || InpEndMinute < 0 || InpEndMinute > 59)
     {
      Print(LOG, "Gio/phut khong hop le");
      return INIT_PARAMETERS_INCORRECT;
     }

   SetupExpiration();
   CheckNewDay();
   g_cN = 0;

   ENUM_ACCOUNT_MARGIN_MODE mm = (ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   long spreadPts = SymbolInfoInteger(g_sym, SYMBOL_SPREAD);
   PrintFormat(LOG + "%s | %s | tai khoan %s (%s) | digits=%d point=%s pip=%s",
               g_sym, AccountInfoString(ACCOUNT_COMPANY), (string)AccountInfoInteger(ACCOUNT_LOGIN),
               (mm == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING ? "HEDGING" : "NETTING"),
               g_digits, DoubleToString(g_point, g_digits), DoubleToString(g_pip, g_digits));
   PrintFormat(LOG + "Lenh cho +/-%s (keo theo gia buoc %s) | SL %s (%s) | TP %s | Trailing %s buoc %s | Bat dau trailing khi lai %s (%s) | Dao chieu: %s",
               DoubleToString(EntryDist(), g_digits), DoubleToString(P(InpPendingFollowPips), g_digits),
               DoubleToString(SLDist(), g_digits), (InpSLFromClosePrice ? "tu gia dong" : "tu gia vao"),
               DoubleToString(TPDist(), g_digits),
               DoubleToString(P(InpTrailingPips), g_digits), DoubleToString(P(InpTrailingStepPips), g_digits),
               DoubleToString(P(InpTrailStartPips), g_digits), (InpHoldSLUntilStart ? "giu SL ban dau" : "SL ve hoa von"),
               (InpReverseOnSL ? "BAT" : "TAT"));
   PrintFormat(LOG + "Lot=%.2f | Tien te %s | StopsLevel=%d FreezeLevel=%d | Spread=%d point (%.1f pip), toi da %.1f pip",
               CalcLots(), AccountInfoString(ACCOUNT_CURRENCY),
               (int)SymbolInfoInteger(g_sym, SYMBOL_TRADE_STOPS_LEVEL),
               (int)SymbolInfoInteger(g_sym, SYMBOL_TRADE_FREEZE_LEVEL),
               (int)spreadPts, (double)spreadPts * g_point / g_pip, InpMaxSpreadPips);

   EventSetMillisecondTimer(100);
   UpdatePanel(true);
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//| Expert deinitialization                                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   if(InpDeletePendingOnExit &&
      (reason == REASON_REMOVE || reason == REASON_CHARTCLOSE || reason == REASON_PROGRAM))
      DeleteAllPendings();
   Comment("");
  }

//+------------------------------------------------------------------+
//| Tick                                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
   Process();
   UpdatePanel(false);
  }

//+------------------------------------------------------------------+
//| Timer: dao chieu / dat lenh cho ngay ca khi chua co tick moi     |
//+------------------------------------------------------------------+
void OnTimer()
  {
   ulong now = GetTickCount64();
   if(!g_isTester)
     {
      bool urgent = g_revPending || (g_lastCloseMs > 0 && Elapsed(g_lastCloseMs) < 60000);
      if(urgent || now < g_lastProcessMs || now - g_lastProcessMs >= 1000)
         Process();
     }
   if(g_showPanel)
     {
      if(g_lastStatsMs == 0 || now < g_lastStatsMs || now - g_lastStatsMs >= 2000)
        {
         UpdateDailyStats();
         g_lastStatsMs = now;
        }
      UpdatePanel(false);
     }
  }

//+------------------------------------------------------------------+
//| Phan ung ngay khi lenh khop / dong                               |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD || trans.symbol != g_sym)
      return;
   HandleClosingDeal(trans.deal);
   Process();
  }
//+------------------------------------------------------------------+
