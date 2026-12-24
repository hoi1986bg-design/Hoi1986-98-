//+------------------------------------------------------------------+
//|                                             MMIndicatorBot.mq5   |
//|                                                        hoi1986   |
//|                                                                  |
//| Bot vao lenh THEO CHI BAO "MarketMaker Full Suite" tren khung H1 |
//| (file EAFree_MarketMaker_FullSuite_v1.01.ex5).                   |
//|                                                                  |
//| LUAT VAO LENH                                                    |
//|  - Nen H1 vua dong co mui ten XANH (buffer 5, PFL) -> BUY,       |
//|    mui ten DO (buffer 6, PFH) -> SELL. Vao ngay dau nen moi.     |
//|  - Chi vao khi XU HUONG RO theo chinh cac EMA cua chi bao        |
//|    (mac dinh: gia dong nen cung phia EMA50 va EMA200).           |
//|  - Bat/tat rieng BUY va SELL (tham so + nut tren panel).         |
//|                                                                  |
//| TP / SL THEO CHI BAO (doi chieu 42/42 lenh chi bao tu ve)        |
//|  - SL  = day (BUY) / dinh (SELL) cua ngay UTC -/+ 0.2 ATR14 H1.  |
//|  - TP  = bien doi dien phien A va 2R: cai gan hon la TP1, cai xa |
//|    hon la TP2. Gia da vuot bien phien A: TP1 = 1R, TP2 = 2R.     |
//|                                                                  |
//| QUAN LY LENH                                                     |
//|  - SL AO: chi EA biet, san khong thay. San chi thay SL CUU HO    |
//|    dat xa hon (phong mat mang / tat may).                        |
//|  - Lai >= 2.5 gia: KHOA LAI, roi keo muc khoa bam theo gia.      |
//|  - Cham TP1: chot mot phan. Cham TP2: chot het.                  |
//|                                                                  |
//| Chay moi san: tu nhan hau to symbol, so le, kieu khop lenh,      |
//| stops/freeze level, lot min/step, tai khoan USD/CENT/ECN,        |
//| Hedging va Netting.                                              |
//+------------------------------------------------------------------+
#property copyright   "hoi1986"
#property version     "1.00"
#property description "Bot vao lenh H1 theo chi bao MarketMaker Full Suite: mui ten + xu huong EMA ro rang."
#property description "SL ao, khoa lai tu 2.5 gia va keo bam gia, chot loi theo TP1/TP2 cua chi bao."
#property description "CAN: file chi bao trong MQL5\\Indicators va bat 'Allow DLL imports' (chi bao yeu cau DLL)."
#property tester_indicator "EAFree_MarketMaker_FullSuite_v1.01.ex5"

#define EA_NAME    "MM H1 BOT"
#define EA_VERSION "1.00"
#define PFX        "MMB_"

//--- buffer cua chi bao
#define BUF_EMA5   0
#define BUF_EMA13  1
#define BUF_EMA50  2
#define BUF_EMA200 3
#define BUF_EMA800 4
#define BUF_BUY    5
#define BUF_SELL   6

//--- ly do dong lenh
#define WHY_NONE   0
#define WHY_SL     1
#define WHY_LOCK   2
#define WHY_TP2    3
#define WHY_FLIP   4
#define WHY_FRIDAY 5
#define WHY_DAY    6
#define WHY_HAND   7

#define C_BG     C'14,16,22'
#define C_BG2    C'26,29,38'
#define C_LINE   C'52,56,70'
#define C_TXT    C'228,230,236'
#define C_DIM    C'140,144,156'
#define C_GREEN  C'38,201,98'
#define C_RED    C'235,77,75'
#define C_ORANGE C'240,170,40'
#define C_GOLD   C'212,175,55'

#define PW 286
#define PH 348

enum ENUM_TREND_MODE
  {
   TREND_OFF         = 0, // Khong loc (vao moi mui ten)
   TREND_EMA200      = 1, // Gia cung phia EMA200
   TREND_EMA50_200   = 2, // Gia cung phia EMA50 va EMA200
   TREND_EMA_ALL     = 3, // Gia cung phia EMA50, EMA200 va EMA800
   TREND_STACK       = 4  // EMA STACK (5>13>50>200>800) dat so bac toi thieu
  };

input group "=== 1. TIN HIEU THEO CHI BAO ==="
input bool   InpAllowBuy          = true;   // Cho phep BUY
input bool   InpAllowSell         = true;   // Cho phep SELL
input ENUM_TIMEFRAMES InpTF       = PERIOD_H1; // Khung vao lenh
input ENUM_TREND_MODE InpTrendMode = TREND_EMA50_200; // Xu huong ro rang theo chi bao
input int    InpStackMin          = 3;      // Chi dung cho EMA STACK: so bac toi thieu (1-4)
input int    InpMaxEntryDelayMin  = 5;      // Chi vao trong N phut dau cua nen moi
input double InpMaxRunATR         = 0.3;    // Bo qua neu gia da chay xa gia dong nen > x ATR (0 = tat)
input bool   InpCloseOnOpposite   = true;   // Co tin hieu nguoc chieu hop le: dong lenh cu
input string InpIndName           = "EAFree_MarketMaker_FullSuite_v1.01"; // Ten file chi bao trong MQL5\Indicators (khong .ex5)
input bool   InpShowIndicator     = true;   // Hien chi bao (mui ten, EMA, bang) tren chart cua bot

input group "=== 2. THAM SO CHI BAO (giong het chi bao goc) ==="
input int    InpAsiaEndH          = 7;      // Phien A ket thuc (gio UTC)
input int    InpNyStartH          = 12;     // Phien New York bat dau (gio UTC)
input int    InpNyEndH            = 20;     // Phien New York ket thuc (gio UTC)
input double InpSweepAtr          = 0.1;    // Do sau quet dinh/day phien A (x ATR)
input int    InpMinScore          = 60;     // Diem tin hieu toi thieu (60-95)
input bool   InpNyToo             = true;   // Lay ca tin hieu phien New York
input int    InpAtrPeriod         = 14;     // Chu ky ATR
input int    InpMaxBarsCalc       = 3000;   // So nen chi bao tinh
input double InpTp1R              = 1.0;    // TP1 du phong (x R) khi gia da vuot bien phien A
input double InpTp2R              = 2.0;    // TP2 (x R)
input int    InpIndLang           = 0;      // Ngon ngu bang chi bao (0/1)

input group "=== 3. SL AO ==="
input double InpSLBufferATR       = 0.2;    // Dem SL ngoai dinh/day ngay (x ATR, chi bao dung 0.2)
input double InpMaxSLATR          = 1.5;    // Ep SL ao khong rong hon x ATR H1 (0 = dung dung SL chi bao)
input bool   InpEmergencySL       = true;   // Dat SL CUU HO that tren san, xa hon SL ao (nen bat)
input double InpEmergencyMult     = 1.5;    // SL cuu ho = x lan khoang SL ao

input group "=== 4. KHOA LAI VA CHOT LOI ==="
input double InpLockStart         = 2.5;    // Lai bao nhieu GIA thi khoa lai (vang: 1 gia = 1$)
input double InpLockTrail         = 1.5;    // Muc khoa bam sau dinh lai bao nhieu GIA
input double InpLockMin           = 0.5;    // Muc khoa luon giu it nhat bao nhieu GIA (da tru spread)
input double InpTP1ClosePct       = 50.0;   // Cham TP1 cua chi bao: chot % lot (0 = khong chot)
input bool   InpTP2CloseAll       = true;   // Cham TP2 cua chi bao: chot het (false = gong theo muc khoa)
input bool   InpRealTP            = true;   // Dat TP2 that tren san
input bool   InpLockRealSL        = true;   // Khi da khoa lai: doi SL that tren san ve muc khoa toi thieu
input double InpPriceUnit         = 0.0;    // 1 "gia" = bao nhieu don vi gia (0 = tu dong: vang 1, BTC 100, FX 10 pip)

input group "=== 5. VON VA BAO VE ==="
input double InpRiskPct           = 1.0;    // Rui ro moi lenh, % von (0 = lot co dinh)
input double InpFixedLot          = 0.01;   // Lot co dinh khi Rui ro = 0
input bool   InpAllowMinLot       = true;   // Rui ro khong du lot toi thieu: van mo lot toi thieu...
input double InpMaxMinLotRiskPct  = 5.0;    // ...nhung bo lenh neu 1 SL > % von nay
input double InpMaxDailyLossPct   = 5.0;    // Lo toi da trong ngay, % von: dong het, nghi den mai (0 = tat)
input int    InpMaxLossTradesDay  = 2;      // Thua N lenh trong ngay: nghi den mai (0 = tat)
input double InpMaxSpread         = 0.8;    // Spread toi da de vao lenh (GIA)
input double InpCommissionPerLot  = -1.0;   // Phi 2 chieu / 1 lot (tien tai khoan). -1 = tu tinh tu lich su
input bool   InpFridayClose       = true;   // Toi thu Sau: dong lenh, khong giu qua cuoi tuan
input int    InpFridayHourGMT     = 20;     // Gio GMT dong thu Sau
input bool   InpNewsFilter        = false;  // Khong vao lenh quanh tin manh USD (chi live)
input int    InpNewsBeforeMin     = 30;     // So phut truoc tin
input int    InpNewsAfterMin      = 30;     // So phut sau tin

input group "=== 6. KHAC ==="
input ulong  InpMagic             = 20261224; // Magic number
input double InpSlippage          = 0.3;    // Truot gia toi da (GIA)
input bool   InpPanel             = true;   // Hien panel va cac duong SL ao / khoa lai / TP
input bool   InpSounds            = true;   // Am thanh
input bool   InpPush              = false;  // Gui thong bao ve dien thoai (MetaQuotes ID)
input bool   InpWriteCSV          = true;   // Ghi nhat ky CSV vao MQL5\Files

//+------------------------------------------------------------------+
//| Du lieu                                                          |
//+------------------------------------------------------------------+
struct STrade
  {
   bool     on;
   bool     seen;       // da thay vi the tren san
   ulong    ticket;
   long     posId;
   int      dir;        // +1 BUY, -1 SELL
   double   entry;
   datetime sig;        // gio nen tin hieu
   double   sl;         // SL ao (gia)
   double   t1;         // TP1 (gia)
   double   t2;         // TP2 (gia)
   double   peak;       // lai lon nhat da dat (don vi gia)
   bool     locked;
   double   lockLv;     // muc khoa (don vi gia, tinh tu entry)
   bool     done1;
   bool     realMoved;  // SL that da ve muc khoa toi thieu
   int      why;        // ly do dang dong (0 = khong)
   double   lots0;
   ulong    openMs;
  };

string   g_sym = "";
int      g_digits = 0;
double   g_point = 0.0;
double   g_tick = 0.0;
double   g_unit = 1.0;      // 1 "gia"
bool     g_netting = false;
bool     g_tester = false;
bool     g_draw = true;
bool     g_ready = false;
string   g_gvp = "";
MqlTick  g_tk;
STrade   g_t;

int      g_h = INVALID_HANDLE;    // chi bao
int      g_hAtr = INVALID_HANDLE;
int      g_off = 0;               // gio server - GMT (giay), chot luc nap chi bao
bool     g_indOnChart = false;
ulong    g_indMs = 0;             // luc nap chi bao
ulong    g_indRetryMs = 0;
int      g_indTries = 0;
bool     g_indOk = false;
string   g_indMsg = "Cho tick dau tien";
string   g_hint1 = "";             // huong dan khac phuc, hien tren panel
string   g_hint2 = "";
datetime g_offBar = 0;
int      g_offBad = 0;

datetime g_sigDone = 0;           // nen tin hieu da xu ly xong
datetime g_lastSig = 0;
int      g_lastDir = 0;
string   g_lastMsg = "chua co";
string   g_status = "";

double   g_ema[5];
double   g_emaClose = 0.0;
bool     g_emaOk = false;

bool     g_buy = true;
bool     g_sell = true;
bool     g_paused = false;

ENUM_ORDER_TYPE_FILLING g_fill = ORDER_FILLING_FOK;
bool     g_fillOk = false;
ulong    g_nextTradeMs = 0;
ulong    g_nextModMs = 0;
double   g_comm = 0.0;

int      g_dayKey = -1;
double   g_dayEq = 0.0;
bool     g_dayStop = false;
double   g_todayPL = 0.0;
int      g_todayWin = 0;
int      g_todayLoss = 0;
bool     g_statsDirty = true;
ulong    g_statsMs = 0;
ulong    g_visMs = 0;
ulong    g_handMs = 0;
int      g_width = 0;              // be rong chart (chi doc khi chart doi, vi la lenh cho giao dien)
string   g_objN[];                 // object da ve
string   g_objK[];                 // noi dung da ve
bool     g_drawn = false;
datetime g_news[];
datetime g_newsLoaded = 0;

//+------------------------------------------------------------------+
//| Tien ich                                                         |
//+------------------------------------------------------------------+
ulong NowMs()
  {
   if(g_tester)
      return (ulong)TimeCurrent() * 1000;
   return GetTickCount64();
  }

double NormPrice(const double p)
  {
   return NormalizeDouble(MathRound(p / g_tick) * g_tick, g_digits);
  }

string Px(const double p)    { return DoubleToString(p, g_digits); }
string Gia(const double d)   { return (d >= 0.0 ? "+" : "") + DoubleToString(d / g_unit, 1); }
string Money(const double v) { return (v >= 0.0 ? "+" : "") + DoubleToString(v, 2); }
string DirName(const int d)  { return (d > 0 ? "BUY" : "SELL"); }
double Spread()              { return MathMax(0.0, g_tk.ask - g_tk.bid); }
double StopsDist()           { return (double)SymbolInfoInteger(g_sym, SYMBOL_TRADE_STOPS_LEVEL) * g_point; }
double FreezeDist()          { return (double)SymbolInfoInteger(g_sym, SYMBOL_TRADE_FREEZE_LEVEL) * g_point; }

string WhyName(const int w)
  {
   switch(w)
     {
      case WHY_SL:     return "SL AO";
      case WHY_LOCK:   return "KHOA LAI";
      case WHY_TP2:    return "TP2";
      case WHY_FLIP:   return "TIN HIEU NGUOC";
      case WHY_FRIDAY: return "THU SAU";
      case WHY_DAY:    return "GIOI HAN NGAY";
      case WHY_HAND:   return "NUT DONG";
     }
   return "";
  }

string GvName(const string k) { return g_gvp + k; }
double GvGet(const string k, const double def)
  {
   string n = GvName(k);
   return (GlobalVariableCheck(n) ? GlobalVariableGet(n) : def);
  }
void GvSet(const string k, const double v) { GlobalVariableSet(GvName(k), v); }

//--- 1 "gia" theo loai symbol
double DetectUnit()
  {
   if(InpPriceUnit > 0.0)
      return InpPriceUnit;
   string s = g_sym;
   StringToUpper(s);
   if(StringFind(s, "XAU") >= 0 || StringFind(s, "GOLD") >= 0)
      return 1.0;
   if(StringFind(s, "XAG") >= 0 || StringFind(s, "SILVER") >= 0)
      return 0.05;
   if(StringFind(s, "BTC") >= 0 || StringFind(s, "XBT") >= 0)
      return 100.0;
   if(g_digits == 3 || g_digits == 5)
      return g_point * 100.0;
   return g_point * 10.0;
  }

//--- cung cong thuc voi chi bao: lam tron (gio server - gio GMT) theo gio
int CalcOffset()
  {
   return (int)(MathRound((double)((long)TimeCurrent() - (long)TimeGMT()) / 3600.0) * 3600.0);
  }

void GmtNow(MqlDateTime &s) { TimeToStruct((datetime)((long)TimeCurrent() - g_off), s); }

bool IsFridayStop()
  {
   if(!InpFridayClose)
      return false;
   MqlDateTime s;
   GmtNow(s);
   return (s.day_of_week == 5 && s.hour >= InpFridayHourGMT);
  }

//+------------------------------------------------------------------+
//| Khoi luong / phi                                                 |
//+------------------------------------------------------------------+
int VolDigits()
  {
   double step = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_STEP);
   if(step <= 0.0)
      step = 0.01;
   return (int)MathMax(0.0, MathCeil(-MathLog10(step) - 1e-9));
  }

double FloorLots(double lots)
  {
   double vmin = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MAX);
   double step = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_STEP);
   if(step <= 0.0)
      step = (vmin > 0.0 ? vmin : 0.01);
   lots = MathFloor(lots / step + 1e-7) * step;
   if(vmax > 0.0 && lots > vmax)
      lots = vmax;
   return NormalizeDouble(lots, VolDigits());
  }

//--- tien lo (tien tai khoan: USD, CENT...) cua 1 lot khi gia chay nguoc dist
double LossPerLot(const int dir, const double entry, const double dist)
  {
   if(dist <= 0.0 || entry <= 0.0)
      return 0.0;
   double p = 0.0;
   ENUM_ORDER_TYPE t = (dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
   double close = (dir > 0 ? entry - dist : entry + dist);
   if(OrderCalcProfit(t, g_sym, 1.0, entry, close, p) && p < 0.0)
      return -p;
   double tv = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tv <= 0.0)
      tv = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_VALUE);
   return (g_tick > 0.0 && tv > 0.0 ? dist / g_tick * tv : 0.0);
  }

double CommissionPrice()
  {
   if(g_comm <= 0.0 || g_tk.bid <= 0.0)
      return 0.0;
   double v = LossPerLot(1, g_tk.bid, g_unit) / g_unit;
   return (v > 0.0 ? g_comm / v : 0.0);
  }

void CalcCommission()
  {
   if(InpCommissionPerLot >= 0.0)
     {
      g_comm = InpCommissionPerLot;
      return;
     }
   datetime to = TimeCurrent();
   if(!HistorySelect((datetime)((long)to - 90L * 86400L), (datetime)((long)to + 3600)))
      return;
   double comm = 0.0, vol = 0.0;
   int seen = 0;
   for(int i = HistoryDealsTotal() - 1; i >= 0 && seen < 2000; i--)
     {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0 || HistoryDealGetString(d, DEAL_SYMBOL) != g_sym)
         continue;
      long tp = HistoryDealGetInteger(d, DEAL_TYPE);
      if(tp != DEAL_TYPE_BUY && tp != DEAL_TYPE_SELL)
         continue;
      seen++;
      comm += MathAbs(HistoryDealGetDouble(d, DEAL_COMMISSION));
      if(HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN)
         vol += HistoryDealGetDouble(d, DEAL_VOLUME);
     }
   if(vol > 0.0)
      g_comm = comm / vol;
  }

//+------------------------------------------------------------------+
//| Nhat ky / thong bao                                              |
//+------------------------------------------------------------------+
void Notify(const string msg)
  {
   Print("[MMB] ", msg);
   if(InpPush && !g_tester)
      SendNotification(EA_NAME + " " + g_sym + ": " + msg);
  }

void Snd(const string f)
  {
   if(InpSounds && !g_tester)
      PlaySound(f);
  }

void Csv(const string ev, const int dir, const double lots, const double price, const double sl,
         const double t1, const double t2, const double profit, const string note)
  {
   if(!InpWriteCSV || MQLInfoInteger(MQL_OPTIMIZATION) != 0)
      return;
   string s = g_sym;
   StringReplace(s, "/", "_");
   StringReplace(s, "\\", "_");
   string fn = "MMIndicatorBot_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "_" + s + ".csv";
   int h = FileOpen(fn, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ, ',');
   if(h == INVALID_HANDLE)
      return;
   bool empty = (FileSize(h) == 0);
   FileSeek(h, 0, SEEK_END);
   if(empty)
      FileWrite(h, "time", "event", "type", "lots", "price", "sl_ao", "tp1", "tp2", "profit", "note");
   FileWrite(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS), ev, (dir > 0 ? "buy" : (dir < 0 ? "sell" : "")),
             DoubleToString(lots, VolDigits()), Px(price), Px(sl), Px(t1), Px(t2), DoubleToString(profit, 2), note);
   FileClose(h);
  }

//+------------------------------------------------------------------+
//| Gui lenh (tu thu FOK/IOC/RETURN)                                  |
//+------------------------------------------------------------------+
bool IsDone(const uint rc)
  {
   return (rc == TRADE_RETCODE_DONE || rc == TRADE_RETCODE_PLACED || rc == TRADE_RETCODE_DONE_PARTIAL);
  }

void AddFill(ENUM_ORDER_TYPE_FILLING &arr[], int &n, const ENUM_ORDER_TYPE_FILLING v)
  {
   for(int i = 0; i < n; i++)
      if(arr[i] == v)
         return;
   if(n < ArraySize(arr))
      arr[n++] = v;
  }

bool SendDeal(MqlTradeRequest &req, MqlTradeResult &res)
  {
   ENUM_ORDER_TYPE_FILLING cand[4];
   int n = 0;
   if(g_fillOk)
      AddFill(cand, n, g_fill);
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
         g_fill = cand[i];
         g_fillOk = true;
         return true;
        }
      if(res.retcode != TRADE_RETCODE_INVALID_FILL)
         return false;
     }
   return false;
  }

void Backoff(const uint rc)
  {
   ulong wait = 1000;
   if(rc == TRADE_RETCODE_TOO_MANY_REQUESTS || rc == TRADE_RETCODE_CONNECTION || rc == TRADE_RETCODE_TIMEOUT || rc == TRADE_RETCODE_LOCKED)
      wait = 3000;
   if(rc == TRADE_RETCODE_SERVER_DISABLES_AT || rc == TRADE_RETCODE_CLIENT_DISABLES_AT)
      wait = 10000;
   if(rc == TRADE_RETCODE_MARKET_CLOSED || rc == TRADE_RETCODE_TRADE_DISABLED || rc == TRADE_RETCODE_NO_MONEY)
      wait = 30000;
   g_nextTradeMs = NowMs() + wait;
  }

ulong SlipPoints() { return (ulong)MathMax(0.0, MathRound(InpSlippage * g_unit / g_point)); }

bool OpenMarket(const int dir, const double lots, const double sl, const double tp, long &posId, double &fill, string &err)
  {
   posId = 0;
   fill = 0.0;
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action    = TRADE_ACTION_DEAL;
   req.symbol    = g_sym;
   req.volume    = lots;
   req.type      = (dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
   req.price     = (dir > 0 ? g_tk.ask : g_tk.bid);
   req.deviation = SlipPoints();
   req.magic     = InpMagic;
   req.comment   = "MMB " + DirName(dir);
   req.type_time = ORDER_TIME_GTC;
   req.sl        = sl;
   req.tp        = tp;
   bool ok = SendDeal(req, res);
   if(!ok && res.retcode == TRADE_RETCODE_INVALID_STOPS)
     {
      // san ECN khong nhan SL/TP luc mo: mo truoc, SyncRealStops() dat sau
      req.sl = 0.0;
      req.tp = 0.0;
      ok = SendDeal(req, res);
     }
   if(!ok)
     {
      err = StringFormat("san tu choi: %u %s", res.retcode, res.comment);
      Backoff(res.retcode);
      return false;
     }
   posId = (long)res.order;
   fill = (res.price > 0.0 ? res.price : req.price);
   if(res.deal > 0 && HistoryDealSelect(res.deal))
     {
      long pid = HistoryDealGetInteger(res.deal, DEAL_POSITION_ID);
      if(pid > 0)
         posId = pid;
      double dp = HistoryDealGetDouble(res.deal, DEAL_PRICE);
      if(dp > 0.0)
         fill = dp;
     }
   return true;
  }

bool CloseVolume(const ulong ticket, const int dir, const double vol, const string why)
  {
   if(NowMs() < g_nextTradeMs)
      return false;
   SymbolInfoTick(g_sym, g_tk);
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action    = TRADE_ACTION_DEAL;
   req.position  = ticket;
   req.symbol    = g_sym;
   req.volume    = vol;
   req.type      = (dir > 0 ? ORDER_TYPE_SELL : ORDER_TYPE_BUY);
   req.price     = (dir > 0 ? g_tk.bid : g_tk.ask);
   req.deviation = SlipPoints();
   req.magic     = InpMagic;
   req.comment   = "MMB " + why;
   if(SendDeal(req, res))
      return true;
   PrintFormat("[MMB] Dong lenh #%I64u (%s) that bai: %u %s", ticket, why, res.retcode, res.comment);
   Backoff(res.retcode);
   return false;
  }

bool ModifyStops(const ulong ticket, const double sl, const double tp)
  {
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action   = TRADE_ACTION_SLTP;
   req.position = ticket;
   req.symbol   = g_sym;
   req.sl       = sl;
   req.tp       = tp;
   req.magic    = InpMagic;
   if(OrderSend(req, res) && IsDone(res.retcode))
      return true;
   PrintFormat("[MMB] Dat SL/TP tren san that bai: %u %s", res.retcode, res.comment);
   return false;
  }

//+------------------------------------------------------------------+
//| Tin tuc                                                          |
//+------------------------------------------------------------------+
bool NewsBlocked(string &why)
  {
   if(!InpNewsFilter || g_tester)
      return false;
   datetime now = TimeTradeServer();
   if(g_newsLoaded == 0 || (long)now - (long)g_newsLoaded >= 1800)
     {
      g_newsLoaded = now;
      ArrayResize(g_news, 0);
      MqlCalendarValue v[];
      if(CalendarValueHistory(v, (datetime)((long)now - 6 * 3600), (datetime)((long)now + 36 * 3600), NULL, "USD"))
         for(int i = 0; i < ArraySize(v); i++)
           {
            MqlCalendarEvent ev;
            if(!CalendarEventById(v[i].event_id, ev) || ev.importance != CALENDAR_IMPORTANCE_HIGH)
               continue;
            int k = ArraySize(g_news);
            ArrayResize(g_news, k + 1);
            g_news[k] = v[i].time;
           }
     }
   for(int i = 0; i < ArraySize(g_news); i++)
      if((long)now >= (long)g_news[i] - InpNewsBeforeMin * 60 && (long)now <= (long)g_news[i] + InpNewsAfterMin * 60)
        {
         why = "tin manh USD luc " + TimeToString(g_news[i], TIME_MINUTES);
         return true;
        }
   return false;
  }

//+------------------------------------------------------------------+
//| Nap chi bao                                                      |
//| Chi bao chot mui gio mot lan luc khoi dong (gio server - GMT).   |
//| Nap khi da co tick moi de khong sai phien A luc cuoi tuan; nap   |
//| lai khi san doi gio mua he/mua dong.                             |
//+------------------------------------------------------------------+
bool UserIndicatorOnChart()
  {
   for(int i = 0; i < ChartIndicatorsTotal(0, 0); i++)
      if(StringFind(ChartIndicatorName(0, 0, i), "MarketMaker") >= 0)
         return true;
   return false;
  }

int CreateIndicator(const bool show)
  {
   // luu y: chi bao co "input group" -> moi nhom phai truyen 1 chuoi rong, neu khong iCustom bao loi 4002.
   // InpShowArrows PHAI la true, neu khong buffer mui ten rong.
   return iCustom(g_sym, InpTF, InpIndName,
                  "", InpIndLang,
                  "", InpAsiaEndH, InpNyStartH, InpNyEndH,
                  "", InpSweepAtr, InpMinScore, InpNyToo,
                  "", show, show, 10,
                  "", InpAtrPeriod, InpMaxBarsCalc,
                  "", true, show, 500, show, 1.5, InpTp1R, InpTp2R, true, show,
                  "", show, false, 500, false, 10, 28, 0.0, 1.0, 8,
                  "", false, false, false, "alert.wav",
                  "", false, "", "", false, false);
  }

void DropIndicator()
  {
   if(g_h == INVALID_HANDLE)
      return;
   if(g_indOnChart)
     {
      for(int i = ChartIndicatorsTotal(0, 0) - 1; i >= 0; i--)
        {
         string nm = ChartIndicatorName(0, 0, i);
         if(StringFind(nm, "MarketMaker") >= 0)
            ChartIndicatorDelete(0, 0, nm);
        }
      g_indOnChart = false;
     }
   IndicatorRelease(g_h);
   g_h = INVALID_HANDLE;
   g_indOk = false;
  }

void LoadIndicator()
  {
   g_off = CalcOffset();
   g_offBad = 0;
   g_indOk = false;
   g_indTries++;
   bool show = (InpShowIndicator && g_draw && _Period == InpTF && !UserIndicatorOnChart());
   ResetLastError();
   g_h = CreateIndicator(show);
   int err = GetLastError();
   g_indMs = NowMs();
   if(g_h == INVALID_HANDLE)
     {
      g_indMsg = "THIEU FILE CHI BAO";
      g_hint1 = "Chep file chi bao vao MQL5\\Indicators,";
      g_hint2 = "dung ten trong tham so InpIndName";
      PrintFormat("[MMB] Khong nap duoc chi bao %s.ex5 (loi %d). Chep file vao MQL5\\Indicators", InpIndName, err);
      g_indRetryMs = NowMs() + 60000;
      return;
     }
   if(show)
      g_indOnChart = ChartIndicatorAdd(0, 0, g_h);
   if(g_hint1 == "")
      g_indMsg = "Dang tinh...";
   PrintFormat("[MMB] Da nap chi bao %s, gio server = GMT%+d", InpIndName, g_off / 3600);
  }

//--- dem mui ten gan day: 0 = chi bao chua tinh dung, can nap lai
int CountArrows(const int bars)
  {
   int c = 0;
   for(int b = BUF_BUY; b <= BUF_SELL; b++)
     {
      double a[];
      int n = CopyBuffer(g_h, b, 0, bars, a);
      for(int i = 0; i < n; i++)
         if(a[i] != EMPTY_VALUE && a[i] > 0.0)
            c++;
     }
   return c;
  }

void EnsureIndicator()
  {
   if(g_h == INVALID_HANDLE)
     {
      if(NowMs() >= g_indRetryMs)
         LoadIndicator();
      return;
     }
   //--- mui gio thay doi (DST): xac nhan 2 nen lien tiep roi nap lai
   datetime b0 = iTime(g_sym, InpTF, 0);
   if(b0 != 0 && b0 != g_offBar)
     {
      g_offBar = b0;
      if(CalcOffset() != g_off)
         g_offBad++;
      else
         g_offBad = 0;
      if(g_offBad >= 2)
        {
         Print("[MMB] Gio server doi so voi GMT -> nap lai chi bao");
         DropIndicator();
         LoadIndicator();
         return;
        }
     }
   if(g_indOk)
      return;
   int bc = BarsCalculated(g_h);
   ulong age = NowMs() - g_indMs;
   if(bc > 0 && age >= 2000)
     {
      int need = MathMin(bc, 600);
      if(CountArrows(need) > 0 || g_indTries >= 4 || bc < 300)
        {
         g_indOk = true;
         g_indMsg = "OK";
         g_hint1 = "";
         g_hint2 = "";
         return;
        }
      if(age >= 20000)
        {
         Print("[MMB] Chi bao chua tra tin hieu nao -> nap lai");
         DropIndicator();
         LoadIndicator();
        }
      return;
     }
   if(bc <= 0 && age >= 20000)
     {
      if(MQLInfoInteger(MQL_DLLS_ALLOWED) == 0)
        {
         g_indMsg = "CHUA BAT DLL";
         g_hint1 = "Tools > Options > Expert Advisors >";
         g_hint2 = "tick Allow DLL imports, roi gan lai bot";
        }
      else
        {
         g_indMsg = "CHI BAO CHUA TINH";
         g_hint1 = "Doi tai xong du lieu H1. Neu van bao,";
         g_hint2 = "xem loi trong tab Experts";
        }
      if(age >= 300000)
        {
         Print("[MMB] ", g_indMsg, ": ", g_hint1, " ", g_hint2);
         DropIndicator();
         LoadIndicator();
        }
     }
  }

double BufAt(const int buf, const datetime t)
  {
   double a[1];
   if(CopyBuffer(g_h, buf, t, 1, a) != 1)
      return EMPTY_VALUE;
   return a[0];
  }

//+------------------------------------------------------------------+
//| Xu huong theo EMA cua chi bao                                    |
//+------------------------------------------------------------------+
bool ReadEma(const datetime bar, double &e[], double &cl)
  {
   for(int i = 0; i < 5; i++)
     {
      double v = BufAt(BUF_EMA5 + i, bar);
      if(v == EMPTY_VALUE || v <= 0.0)
         return false;
      e[i] = v;
     }
   double c[1];
   if(CopyClose(g_sym, InpTF, bar, 1, c) != 1)
      return false;
   cl = c[0];
   return true;
  }

int StackSteps(const double &e[], const int dir)
  {
   int n = 0;
   for(int i = 0; i < 4; i++)
      if(dir * (e[i] - e[i + 1]) > 0.0)
         n++;
   return n;
  }

bool TrendOk(const double &e[], const double cl, const int dir)
  {
   bool a50 = (dir * (cl - e[2]) > 0.0), a200 = (dir * (cl - e[3]) > 0.0), a800 = (dir * (cl - e[4]) > 0.0);
   switch(InpTrendMode)
     {
      case TREND_OFF:       return true;
      case TREND_EMA200:    return a200;
      case TREND_EMA50_200: return (a50 && a200);
      case TREND_EMA_ALL:   return (a50 && a200 && a800);
      case TREND_STACK:     return (StackSteps(e, dir) >= InpStackMin);
     }
   return false;
  }

//+------------------------------------------------------------------+
//| SL / TP dung cong thuc cua chi bao                               |
//+------------------------------------------------------------------+
bool CalcLevels(const datetime bar, const int dir, double &close, double &atr, double &sl, double &t1, double &t2, string &why)
  {
   double a[1];
   if(CopyBuffer(g_hAtr, 0, bar, 1, a) != 1 || a[0] <= 0.0 || a[0] == EMPTY_VALUE)
     {
      why = "chua co ATR";
      return false;
     }
   atr = a[0];
   long g = (long)bar - g_off;
   datetime dayStart = (datetime)(g - g % 86400 + g_off);
   datetime asiaEnd  = (datetime)((long)dayStart + InpAsiaEndH * 3600);
   MqlRates r[];
   int n = CopyRates(g_sym, InpTF, dayStart, bar, r);
   if(n <= 0 || r[n - 1].time != bar)
     {
      why = "chua co du lieu nen";
      return false;
     }
   close = r[n - 1].close;
   double hi = -DBL_MAX, lo = DBL_MAX, ah = -DBL_MAX, al = DBL_MAX;
   for(int i = 0; i < n; i++)
     {
      hi = MathMax(hi, r[i].high);
      lo = MathMin(lo, r[i].low);
      if(r[i].time < asiaEnd)
        {
         ah = MathMax(ah, r[i].high);
         al = MathMin(al, r[i].low);
        }
     }
   sl = (dir > 0 ? lo - InpSLBufferATR * atr : hi + InpSLBufferATR * atr);
   double R = dir * (close - sl);
   if(R <= 0.0)
     {
      why = "SL chi bao khong hop le";
      return false;
     }
   double q = 0.0;
   if(ah > -DBL_MAX)
      q = (dir > 0 ? ah - close : close - al);
   double d1 = InpTp1R * R, d2 = InpTp2R * R;
   if(q > 0.0)
     {
      d1 = MathMin(q, InpTp2R * R);
      d2 = MathMax(q, InpTp2R * R);
     }
   t1 = NormPrice(close + dir * d1);
   t2 = NormPrice(close + dir * d2);
   //--- ep SL ao khong qua rong (TP van giu theo chi bao)
   if(InpMaxSLATR > 0.0 && R > InpMaxSLATR * atr)
      sl = close - dir * InpMaxSLATR * atr;
   sl = NormPrice(sl);
   return true;
  }

//+------------------------------------------------------------------+
//| Luu / khoi phuc lenh (tat may, doi khung, khoi dong lai)          |
//+------------------------------------------------------------------+
void SaveTrade()
  {
   GvSet("tk", (double)g_t.ticket);
   GvSet("sg", (double)(long)g_t.sig);
   GvSet("sl", g_t.sl);
   GvSet("t1", g_t.t1);
   GvSet("t2", g_t.t2);
   GvSet("pk", g_t.peak);
   GvSet("lk", (g_t.locked ? 1.0 : 0.0));
   GvSet("lv", g_t.lockLv);
   GvSet("d1", (g_t.done1 ? 1.0 : 0.0));
   GvSet("rm", (g_t.realMoved ? 1.0 : 0.0));
   GvSet("l0", g_t.lots0);
   GvSet("wy", (double)g_t.why);
  }

ulong FindOwn()
  {
   for(int p = PositionsTotal() - 1; p >= 0; p--)
     {
      ulong t = PositionGetTicket(p);
      if(t == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) == g_sym && (ulong)PositionGetInteger(POSITION_MAGIC) == InpMagic)
         return t;
     }
   return 0;
  }

//--- tai khoan Netting chi giu 1 vi the moi symbol: lenh bot se bi gop vao lenh tay / EA khac
bool NettingBusy()
  {
   if(!g_netting)
      return false;
   for(int p = PositionsTotal() - 1; p >= 0; p--)
      if(PositionGetTicket(p) != 0 && PositionGetString(POSITION_SYMBOL) == g_sym && (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagic)
         return true;
   return false;
  }

//--- goi khi vi the da duoc chon (FindOwn)
void AdoptPosition(const ulong tk)
  {
   int dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1);
   ZeroMemory(g_t);
   g_t.on = true;
   g_t.seen = true;
   g_t.ticket = tk;
   g_t.posId = PositionGetInteger(POSITION_IDENTIFIER);
   g_t.dir = dir;
   g_t.entry = PositionGetDouble(POSITION_PRICE_OPEN);
   g_t.lots0 = PositionGetDouble(POSITION_VOLUME);
   g_t.openMs = NowMs();
   if((ulong)GvGet("tk", 0) == tk && GvGet("sl", 0) > 0.0)
     {
      g_t.sig = (datetime)(long)GvGet("sg", 0);
      g_t.sl = GvGet("sl", 0);
      g_t.t1 = GvGet("t1", 0);
      g_t.t2 = GvGet("t2", 0);
      g_t.peak = GvGet("pk", 0);
      g_t.locked = (GvGet("lk", 0) > 0.5);
      g_t.lockLv = GvGet("lv", 0);
      g_t.done1 = (GvGet("d1", 0) > 0.5);
      g_t.realMoved = (GvGet("rm", 0) > 0.5);
      g_t.lots0 = GvGet("l0", g_t.lots0);
      g_t.why = (int)GvGet("wy", 0);
      PrintFormat("[MMB] Khoi phuc lenh %s #%I64u, SL ao %s", DirName(dir), tk, Px(g_t.sl));
      return;
     }
   //--- mat du lieu luu: tinh lai tu nen tin hieu truoc luc mo lenh
   datetime ot = (datetime)PositionGetInteger(POSITION_TIME);
   int sh = iBarShift(g_sym, InpTF, ot);
   datetime bar = (sh >= 0 ? iTime(g_sym, InpTF, sh + 1) : 0);
   double cl = 0.0, atr = 0.0;
   string why = "";
   if(bar == 0 || !CalcLevels(bar, dir, cl, atr, g_t.sl, g_t.t1, g_t.t2, why) || dir * (g_t.entry - g_t.sl) <= 0.0)
     {
      double a[1];
      if(CopyBuffer(g_hAtr, 0, 1, 1, a) != 1 || a[0] <= 0.0 || a[0] == EMPTY_VALUE)
        {
         g_t.on = false;   // chua co du lieu: thu lai o tick sau
         return;
        }
      g_t.sl = NormPrice(g_t.entry - dir * 1.5 * a[0]);
      g_t.t1 = NormPrice(g_t.entry + dir * 1.5 * a[0]);
      g_t.t2 = NormPrice(g_t.entry + dir * 3.0 * a[0]);
     }
   g_t.sig = bar;
   SaveTrade();
   PrintFormat("[MMB] Khong co du lieu luu, tinh lai SL ao %s cho lenh #%I64u", Px(g_t.sl), tk);
  }

void FinalizeTrade()
  {
   double net = 0.0;
   long rs = -1;
   if(HistorySelectByPosition(g_t.posId))
      for(int i = 0; i < HistoryDealsTotal(); i++)
        {
         ulong d = HistoryDealGetTicket(i);
         net += HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_SWAP) +
                HistoryDealGetDouble(d, DEAL_COMMISSION) + HistoryDealGetDouble(d, DEAL_FEE);
         if(HistoryDealGetInteger(d, DEAL_ENTRY) != DEAL_ENTRY_IN)
            rs = HistoryDealGetInteger(d, DEAL_REASON);
        }
   string why = WhyName(g_t.why);
   if(rs == DEAL_REASON_SL)
      why = (g_t.realMoved ? "SL that tai muc khoa" : "SL CUU HO tren san");
   else
      if(rs == DEAL_REASON_TP)
         why = "TP2 tren san";
      else
         if(why == "")
            why = "dong tay / san dong";
   Notify(StringFormat("DONG %s: %s, %s, lai lon nhat %s gia", DirName(g_t.dir), why, Money(net), Gia(g_t.peak)));
   Csv("CLOSE", g_t.dir, g_t.lots0, (g_t.dir > 0 ? g_tk.bid : g_tk.ask), g_t.sl, g_t.t1, g_t.t2, net, why);
   Snd(net >= 0.0 ? "news.wav" : "stops.wav");
   g_lastMsg = "dong: " + why + " " + Money(net);
   ZeroMemory(g_t);
   GvSet("tk", 0.0);
   g_statsDirty = true;
  }

//+------------------------------------------------------------------+
//| Quan ly lenh dang mo                                             |
//+------------------------------------------------------------------+
double LockMinPrice()
  {
   return MathMax(InpLockMin * g_unit, CommissionPrice() + g_tick);
  }

//--- SL cuu ho / TP2 that tren san
void SyncRealStops(const double cp)
  {
   if(NowMs() < g_nextModMs || g_t.why != WHY_NONE)
      return;
   double curSL = PositionGetDouble(POSITION_SL), curTP = PositionGetDouble(POSITION_TP);
   double wantSL = curSL, wantTP = curTP;
   if(InpEmergencySL)
     {
      double far = NormPrice(g_t.entry - g_t.dir * MathAbs(g_t.entry - g_t.sl) * InpEmergencyMult);
      if(curSL <= 0.0)
         wantSL = far;
     }
   if(InpLockRealSL && g_t.locked && !g_t.realMoved)
      wantSL = NormPrice(g_t.entry + g_t.dir * LockMinPrice());
   if(InpRealTP && InpTP2CloseAll && curTP <= 0.0)
      wantTP = g_t.t2;
   bool chSL = (MathAbs(wantSL - curSL) > g_tick * 0.5), chTP = (MathAbs(wantTP - curTP) > g_tick * 0.5);
   if(!chSL && !chTP)
      return;
   double gap = MathMax(StopsDist(), FreezeDist()) + g_tick;
   //--- SL/TP dang co nam qua sat gia: san se tu choi moi lan sua, cho gia di xa
   if((curTP > 0.0 && g_t.dir * (curTP - cp) < gap) || (curSL > 0.0 && g_t.dir * (cp - curSL) < gap))
      return;
   if(chSL && wantSL > 0.0 && g_t.dir * (cp - wantSL) < gap)
     {
      wantSL = curSL;
      chSL = false;
     }
   if(chTP && wantTP > 0.0 && g_t.dir * (wantTP - cp) < gap)
     {
      wantTP = curTP;
      chTP = false;
     }
   if(!chSL && !chTP)
      return;
   g_nextModMs = NowMs() + 3000;
   if(ModifyStops(g_t.ticket, wantSL, wantTP) && chSL && g_t.locked)
     {
      g_t.realMoved = true;
      SaveTrade();
     }
  }

void ManageTrade()
  {
   ulong tk = FindOwn();
   if(tk == 0)
     {
      if(!g_t.on)
         return;
      if(!g_t.seen && NowMs() - g_t.openMs < 10000)
         return;                       // vi the chua kip hien tren terminal
      FinalizeTrade();
      return;
     }
   if(!g_t.on || (g_t.seen && g_t.ticket != tk))
     {
      if(g_t.on)
         FinalizeTrade();
      if(!PositionSelectByTicket(tk))
         return;
      AdoptPosition(tk);
      if(!g_t.on)
         return;
     }
   if(!PositionSelectByTicket(tk))
      return;
   if(!g_t.seen)
     {
      g_t.seen = true;
      g_t.ticket = tk;
      g_t.posId = PositionGetInteger(POSITION_IDENTIFIER);
      g_t.entry = PositionGetDouble(POSITION_PRICE_OPEN);
      SaveTrade();
     }
   double vol = PositionGetDouble(POSITION_VOLUME);
   int    d = g_t.dir;
   double cp = (d > 0 ? g_tk.bid : g_tk.ask);          // gia dong that
   //--- gia kiem soat: spread gian dot ngot khong duoc lam dinh SL ao / muc khoa
   double ms = InpMaxSpread * g_unit;
   double cc = (d > 0 ? MathMax(g_tk.bid, g_tk.ask - ms) : MathMin(g_tk.ask, g_tk.bid + ms));
   double prof = d * (cp - g_t.entry);
   double profC = d * (cc - g_t.entry);
   bool save = false;

   if(prof > g_t.peak)
     {
      double old = g_t.peak;
      g_t.peak = prof;
      save = (g_t.locked || prof - old > 0.2 * g_unit);
     }

   //--- khoa lai tu InpLockStart gia, keo bam gia
   if(!g_t.locked && g_t.peak >= InpLockStart * g_unit)
     {
      g_t.locked = true;
      g_t.lockLv = 0.0;
      save = true;
     }
   if(g_t.locked)
     {
      double lv = MathMax(LockMinPrice(), g_t.peak - InpLockTrail * g_unit);
      if(lv > g_t.lockLv + g_tick * 0.5)
        {
         if(g_t.lockLv <= 0.0)
            Notify(StringFormat("KHOA LAI %s: lai %s gia, giu it nhat %s gia", DirName(d), Gia(g_t.peak), Gia(lv)));
         g_t.lockLv = lv;
         save = true;
        }
     }

   //--- dieu kien dong
   if(g_t.why == WHY_NONE)
     {
      if(d * (cc - g_t.sl) <= 0.0)
         g_t.why = WHY_SL;
      else
         if(g_t.locked && profC <= g_t.lockLv)
            g_t.why = WHY_LOCK;
         else
            if(InpTP2CloseAll && d * (cp - g_t.t2) >= 0.0)
               g_t.why = WHY_TP2;
            else
               if(IsFridayStop())
                  g_t.why = WHY_FRIDAY;
               else
                  if(g_dayStop)
                     g_t.why = WHY_DAY;
      if(g_t.why != WHY_NONE)
         save = true;
     }
   if(save)
      SaveTrade();
   if(g_t.why != WHY_NONE)
     {
      CloseVolume(tk, d, vol, WhyName(g_t.why));
      return;
     }

   //--- TP1 cua chi bao: chot mot phan
   if(!g_t.done1 && d * (cp - g_t.t1) >= 0.0)
     {
      double part = FloorLots(g_t.lots0 * InpTP1ClosePct / 100.0);
      double vmin = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
      bool can = (InpTP1ClosePct > 0.0 && part >= vmin && vol - part >= vmin - 1e-9);
      if(!can)
        {
         g_t.done1 = true;
         if(InpTP1ClosePct > 0.0)
            Print("[MMB] Cham TP1 nhung lot qua nho de chia -> giu nguyen, muc khoa tiep tuc bam gia");
         SaveTrade();
        }
      else
         if(CloseVolume(tk, d, part, "TP1"))
           {
            g_t.done1 = true;
            SaveTrade();
            g_statsDirty = true;
            Notify(StringFormat("TP1 %s: chot %s lot tai %s", DirName(d), DoubleToString(part, VolDigits()), Px(cp)));
            Csv("TP1", d, part, cp, g_t.sl, g_t.t1, g_t.t2, 0.0, "chot mot phan");
            Snd("news.wav");
           }
      return;
     }
   SyncRealStops(cp);
  }

//+------------------------------------------------------------------+
//| Vao lenh                                                         |
//+------------------------------------------------------------------+
void SigDone(const datetime bar, const string msg)
  {
   g_sigDone = bar;
   GvSet("sd", (double)(long)bar);
   if(msg != "")
     {
      g_lastMsg = msg;
      Print("[MMB] Tin hieu ", DirName(g_lastDir), " ", TimeToString(bar), ": ", msg);
     }
  }

double CalcLots(const int dir, const double price, const double dist, string &why)
  {
   double vmin = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
   double base = MathMin(AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY));
   double per = LossPerLot(dir, price, dist) + g_comm;
   if(InpRiskPct <= 0.0)
     {
      double f = FloorLots(InpFixedLot);
      if(f < vmin)
         f = vmin;
      return f;
     }
   if(per <= 0.0 || base <= 0.0)
     {
      why = "khong tinh duoc gia tri lot";
      return 0.0;
     }
   double lots = FloorLots(base * InpRiskPct / 100.0 / per);
   if(lots >= vmin)
      return lots;
   double pct = 100.0 * vmin * per / base;
   if(!InpAllowMinLot)
     {
      why = StringFormat("von khong du cho lot toi thieu (1 SL = %.1f%% von)", pct);
      return 0.0;
     }
   if(InpMaxMinLotRiskPct > 0.0 && pct > InpMaxMinLotRiskPct)
     {
      why = StringFormat("BO LENH: lot toi thieu, 1 SL = %.1f%% von > %.1f%%", pct, InpMaxMinLotRiskPct);
      return 0.0;
     }
   return vmin;
  }

void TryEntry()
  {
   if(g_h == INVALID_HANDLE || !g_indOk)
     {
      g_status = g_indMsg;
      return;
     }
   datetime b0 = iTime(g_sym, InpTF, 0), bar = iTime(g_sym, InpTF, 1);
   if(b0 == 0 || bar == 0)
      return;
   long age = (long)TimeCurrent() - (long)b0;
   if(bar == g_sigDone)
     {
      g_status = (g_t.on ? "Dang giu lenh" : "Cho nen H1 dong");
      return;
     }
   if(BarsCalculated(g_h) < Bars(g_sym, InpTF) - 1)
      return;                          // chi bao chua tinh xong nen moi
   double vb = BufAt(BUF_BUY, bar), vs = BufAt(BUF_SELL, bar);
   bool isB = (vb != EMPTY_VALUE && vb > 0.0), isS = (vs != EMPTY_VALUE && vs > 0.0);
   if(!isB && !isS)
     {
      if(age > 120)                    // cho them 2 phut phong chi bao tinh cham
         SigDone(bar, "");
      return;
     }
   int dir = (isB ? 1 : -1);
   if(isB && isS)                      // ca hai chieu tren mot nen: chieu nen dong cua
      dir = (iClose(g_sym, InpTF, 1) >= iOpen(g_sym, InpTF, 1) ? 1 : -1);
   g_lastSig = bar;
   g_lastDir = dir;

   if(age > InpMaxEntryDelayMin * 60)
     {
      SigDone(bar, "bo qua, da qua " + IntegerToString(InpMaxEntryDelayMin) + " phut dau nen");
      return;
     }
   if(g_paused)
     {
      SigDone(bar, "bo qua, bot dang TAM DUNG");
      return;
     }
   if((dir > 0 && !g_buy) || (dir < 0 && !g_sell))
     {
      SigDone(bar, "bo qua, chieu " + DirName(dir) + " dang TAT");
      return;
     }
   double e[5], cl = 0.0;
   if(!ReadEma(bar, e, cl))
      return;
   if(!TrendOk(e, cl, dir))
     {
      SigDone(bar, "bo qua, xu huong khong ro / nguoc chieu");
      return;
     }
   if(g_dayStop)
     {
      SigDone(bar, "bo qua, da cham lo toi da trong ngay");
      return;
     }
   if(g_statsDirty)
     {
      g_statsMs = 0;
      UpdateStats();
     }
   if(InpMaxLossTradesDay > 0 && g_todayLoss >= InpMaxLossTradesDay)
     {
      SigDone(bar, StringFormat("bo qua, da thua %d lenh hom nay", g_todayLoss));
      return;
     }
   if(IsFridayStop())
     {
      SigDone(bar, "bo qua, toi thu Sau");
      return;
     }
   if(g_t.on)
     {
      if(g_t.dir == dir)
        {
         SigDone(bar, "da co lenh cung chieu");
         return;
        }
      if(!InpCloseOnOpposite)
        {
         SigDone(bar, "bo qua, dang giu lenh nguoc chieu");
         return;
        }
      if(g_t.why == WHY_NONE)
        {
         g_t.why = WHY_FLIP;
         SaveTrade();
        }
      g_status = "Dong lenh cu de dao chieu";
      return;                          // tick sau se mo khi lenh cu da dong
     }

   if(NettingBusy())
     {
      SigDone(bar, "bo qua, tai khoan Netting dang co lenh khac cung symbol");
      return;
     }

   double close = 0.0, atr = 0.0, sl = 0.0, t1 = 0.0, t2 = 0.0;
   string why = "";
   if(!CalcLevels(bar, dir, close, atr, sl, t1, t2, why))
     {
      g_status = why;
      return;
     }
   double price = (dir > 0 ? g_tk.ask : g_tk.bid);
   //--- dieu kien tam thoi: cho trong cua so vao lenh
   if(Spread() > InpMaxSpread * g_unit)
     {
      g_status = StringFormat("Cho spread giam (%.2f gia)", Spread() / g_unit);
      return;
     }
   if(NewsBlocked(why))
     {
      g_status = "Cho het " + why;
      return;
     }
   if(InpMaxRunATR > 0.0 && dir * (price - close) > InpMaxRunATR * atr + Spread())
     {
      g_status = "Gia da chay xa, cho gia lui ve";
      return;
     }
   double dist = dir * (price - sl);
   if(dist < MathMax(3.0 * Spread(), StopsDist() + g_tick) || dir * (t2 - price) < InpLockStart * g_unit)
     {
      SigDone(bar, "bo qua, gia da sat SL hoac sat TP");
      return;
     }
   double lots = CalcLots(dir, price, dist, why);
   if(lots <= 0.0)
     {
      SigDone(bar, why);
      return;
     }
   if(NowMs() < g_nextTradeMs)
      return;
   double rsl = (InpEmergencySL ? NormPrice(price - dir * dist * MathMax(1.0, InpEmergencyMult)) : 0.0);
   double rtp = (InpRealTP && InpTP2CloseAll ? t2 : 0.0);
   long   posId = 0;
   double fill = 0.0;
   if(!OpenMarket(dir, lots, rsl, rtp, posId, fill, why))
     {
      g_status = why;
      Print("[MMB] Mo lenh that bai, ", why);
      return;
     }
   ZeroMemory(g_t);
   g_t.on = true;
   g_t.ticket = (ulong)posId;
   g_t.posId = posId;
   g_t.dir = dir;
   g_t.entry = fill;
   g_t.sig = bar;
   g_t.sl = sl;
   g_t.t1 = t1;
   g_t.t2 = t2;
   g_t.lots0 = lots;
   g_t.openMs = NowMs();
   g_t.done1 = (dir * (t1 - fill) < InpLockStart * g_unit);  // TP1 qua gan: de muc khoa lo
   SaveTrade();
   double risk = LossPerLot(dir, fill, dir * (fill - sl)) * lots;
   SigDone(bar, StringFormat("DA VAO %s lot tai %s", DoubleToString(lots, VolDigits()), Px(fill)));
   Notify(StringFormat("MO %s %s lot tai %s | SL ao %s (%s gia, ~%.2f) | TP1 %s | TP2 %s", DirName(dir),
                       DoubleToString(lots, VolDigits()), Px(fill), Px(sl), Gia(dir * (sl - fill)), risk, Px(t1), Px(t2)));
   Csv("OPEN", dir, lots, fill, sl, t1, t2, 0.0, StringFormat("ATR %.2f, SL cuu ho %s", atr, Px(rsl)));
   Snd("ok.wav");
   g_statsDirty = true;
  }

//+------------------------------------------------------------------+
//| Ngay moi, gioi han lo, thong ke hom nay                          |
//+------------------------------------------------------------------+
int DayKeyNow()
  {
   MqlDateTime s;
   TimeToStruct(TimeCurrent(), s);
   return s.year * 1000 + s.day_of_year;
  }

datetime DayStartServer() { return (datetime)((long)TimeCurrent() - (long)TimeCurrent() % 86400); }

void CheckNewDay()
  {
   int k = DayKeyNow();
   if(k == g_dayKey)
      return;
   g_dayKey = k;
   if((int)GvGet("dk", -1) == k)
     {
      g_dayEq = GvGet("de", AccountInfoDouble(ACCOUNT_EQUITY));
      g_dayStop = (GvGet("ds", 0) > 0.5);
     }
   else
     {
      g_dayEq = AccountInfoDouble(ACCOUNT_EQUITY);
      g_dayStop = false;
      GvSet("dk", k);
      GvSet("de", g_dayEq);
      GvSet("ds", 0.0);
     }
   CalcCommission();
   g_statsDirty = true;
  }

void CheckDailyLoss()
  {
   if(InpMaxDailyLossPct <= 0.0 || g_dayStop || g_dayEq <= 0.0)
      return;
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   if(eq > g_dayEq * (1.0 - InpMaxDailyLossPct / 100.0))
      return;
   g_dayStop = true;
   GvSet("ds", 1.0);
   Notify(StringFormat("Lo trong ngay cham %.1f%% -> dong lenh, nghi den mai", InpMaxDailyLossPct));
  }

void UpdateStats()
  {
   if(!g_statsDirty || NowMs() - g_statsMs < 1000)
      return;
   g_statsMs = NowMs();
   g_statsDirty = false;
   g_todayPL = 0.0;
   g_todayWin = 0;
   g_todayLoss = 0;
   datetime from = DayStartServer();
   if(!HistorySelect(from, (datetime)((long)TimeCurrent() + 86400)))
      return;
   long   ids[];
   double pl[];
   int n = HistoryDealsTotal();
   for(int i = 0; i < n; i++)
     {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0 || HistoryDealGetString(d, DEAL_SYMBOL) != g_sym || (ulong)HistoryDealGetInteger(d, DEAL_MAGIC) != InpMagic)
         continue;
      double net = HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_SWAP) +
                   HistoryDealGetDouble(d, DEAL_COMMISSION) + HistoryDealGetDouble(d, DEAL_FEE);
      g_todayPL += net;
      long id = HistoryDealGetInteger(d, DEAL_POSITION_ID);
      int k = -1;
      for(int j = ArraySize(ids) - 1; j >= 0; j--)
         if(ids[j] == id)
           {
            k = j;
            break;
           }
      if(k < 0)
        {
         k = ArraySize(ids);
         ArrayResize(ids, k + 1);
         ArrayResize(pl, k + 1);
         ids[k] = id;
         pl[k] = 0.0;
        }
      pl[k] += net;
     }
   for(int j = 0; j < ArraySize(ids); j++)
     {
      if(g_t.on && ids[j] == g_t.posId)
         continue;
      if(pl[j] >= 0.0)
         g_todayWin++;
      else
         g_todayLoss++;
     }
  }

//+------------------------------------------------------------------+
//| Hien thi                                                         |
//+------------------------------------------------------------------+
//--- Chi dung lenh ve KHONG CHO (khong ObjectFind / ChartGet trong luc chay): giao dien MT5 ban
//--- cung khong duoc lam cham viec canh SL ao va muc khoa.
bool ObjDirty(const string n, const string key, bool &isNew)
  {
   int k = ArraySize(g_objN);
   isNew = false;
   for(int i = 0; i < k; i++)
      if(g_objN[i] == n)
        {
         if(g_objK[i] == key)
            return false;
         g_objK[i] = key;
         g_drawn = true;
         return true;
        }
   ArrayResize(g_objN, k + 1, 64);
   ArrayResize(g_objK, k + 1, 64);
   g_objN[k] = n;
   g_objK[k] = key;
   isNew = true;
   g_drawn = true;
   return true;
  }

void ResetDraw()
  {
   ArrayResize(g_objN, 0, 64);
   ArrayResize(g_objK, 0, 64);
   string ln[] = {"SL", "LK", "T1", "T2"};
   for(int i = 0; i < ArraySize(ln); i++)
      ObjectDelete(0, PFX + "L_" + ln[i]);
  }

void Lbl(const string name, const int x, const int y, const string text, const color clr, const int size,
         const string font = "Segoe UI", const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER)
  {
   string n = PFX + name;
   bool isNew = false;
   if(!ObjDirty(n, StringFormat("%d|%d|%d|%d|%s|%s", x, y, (int)clr, (int)anchor, font, text), isNew))
      return;
   if(isNew)
     {
      ObjectCreate(0, n, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
     }
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, anchor);
   ObjectSetString(0, n, OBJPROP_TEXT, (text == "" ? " " : text));
   ObjectSetString(0, n, OBJPROP_FONT, font);
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, n, OBJPROP_COLOR, clr);
  }

void Box(const string name, const int x, const int y, const int w, const int h, const color bg, const color border)
  {
   string n = PFX + name;
   bool isNew = false;
   if(!ObjDirty(n, StringFormat("%d|%d|%d|%d|%d|%d", x, y, w, h, (int)bg, (int)border), isNew))
      return;
   if(isNew)
     {
      ObjectCreate(0, n, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, n, OBJPROP_BORDER_TYPE, BORDER_FLAT);
     }
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, n, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, n, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, n, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, n, OBJPROP_COLOR, border);
  }

void Btn(const string name, const int x, const int y, const int w, const int h, const string text, const color bg, const color fg)
  {
   string n = PFX + name;
   bool isNew = false;
   if(!ObjDirty(n, StringFormat("%d|%d|%d|%d|%d|%d|%s", x, y, w, h, (int)bg, (int)fg, text), isNew))
      return;
   if(isNew)
     {
      ObjectCreate(0, n, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetString(0, n, OBJPROP_FONT, "Segoe UI Semibold");
      ObjectSetInteger(0, n, OBJPROP_FONTSIZE, 8);
      ObjectSetInteger(0, n, OBJPROP_BORDER_COLOR, C_LINE);
     }
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, n, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, n, OBJPROP_YSIZE, h);
   ObjectSetString(0, n, OBJPROP_TEXT, text);
   ObjectSetInteger(0, n, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, n, OBJPROP_COLOR, fg);
   ObjectSetInteger(0, n, OBJPROP_STATE, false);
  }

void HLine(const string name, const double p, const color c, const ENUM_LINE_STYLE st, const string text)
  {
   string n = PFX + "L_" + name;
   if(p <= 0.0)
     {
      for(int i = ArraySize(g_objN) - 1; i >= 0; i--)
         if(g_objN[i] == n)
           {
            ArrayRemove(g_objN, i, 1);
            ArrayRemove(g_objK, i, 1);
            ObjectDelete(0, n);
            g_drawn = true;
           }
      return;
     }
   bool isNew = false;
   if(!ObjDirty(n, Px(p), isNew))
      return;
   if(isNew)
     {
      ObjectCreate(0, n, OBJ_HLINE, 0, 0, p);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, n, OBJPROP_BACK, true);
     }
   ObjectSetDouble(0, n, OBJPROP_PRICE, p);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetString(0, n, OBJPROP_TEXT, text);
   ObjectSetString(0, n, OBJPROP_TOOLTIP, text + " " + Px(p));
  }

string Cut(const string s, const int n) { return (StringLen(s) <= n ? s : StringSubstr(s, 0, n - 2) + ".."); }

void DrawPanel()
  {
   int x = MathMax(4, g_width - PW - 12), y = 26, L = x + 12, Rr = x + PW - 12;
   Box("bg", x, y, PW, PH, C_BG, C_LINE);
   Box("hd", x, y, PW, 30, C_BG2, C_LINE);
   Lbl("t1", L, y + 7, EA_NAME, C_GOLD, 10, "Segoe UI Semibold");
   Lbl("t2", Rr, y + 8, g_sym + "  v" + EA_VERSION, C_DIM, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);

   int yy = y + 38;
   Lbl("i1", L, yy, "Chi bao", C_DIM, 8);
   Lbl("i2", Rr, yy, (g_indOk ? "DANG CHAY" : Cut(g_indMsg, 42)), (g_indOk ? C_GREEN : C_RED), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 18;
   //--- xu huong theo EMA cua chi bao (nen da dong)
   if(g_indOk && BarsCalculated(g_h) > 0)
      g_emaOk = ReadEma(iTime(g_sym, InpTF, 1), g_ema, g_emaClose);
   string tr = "...";
   color  tc = C_DIM;
   if(g_emaOk)
     {
      bool up = TrendOk(g_ema, g_emaClose, 1), dn = TrendOk(g_ema, g_emaClose, -1);
      int su = StackSteps(g_ema, 1);
      tr = (InpTrendMode == TREND_OFF ? "KHONG LOC" : (up ? "TANG RO -> cho BUY" : (dn ? "GIAM RO -> cho SELL" : "KHONG RO -> dung ngoai")));
      tr += StringFormat("  (%d/4)", MathMax(su, 4 - su));
      tc = (up && dn ? C_TXT : (up ? C_GREEN : (dn ? C_RED : C_ORANGE)));
     }
   Lbl("r1", L, yy, "Xu huong H1", C_DIM, 8);
   Lbl("r2", Rr, yy, tr, tc, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 18;
   Lbl("s1", L, yy, "Tin hieu cuoi", C_DIM, 8);
   Lbl("s2", Rr, yy, (g_lastSig > 0 ? DirName(g_lastDir) + "  " + TimeToString(g_lastSig, TIME_DATE | TIME_MINUTES) : "chua co"),
       (g_lastDir > 0 ? C_GREEN : (g_lastDir < 0 ? C_RED : C_DIM)), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 16;
   Lbl("s3", L, yy, Cut(g_lastMsg, 46), C_DIM, 8);
   yy += 22;

   Box("p0", x + 8, yy, PW - 16, 108, C_BG2, C_LINE);
   if(g_t.on)
     {
      double cp = (g_t.dir > 0 ? g_tk.bid : g_tk.ask), pr = g_t.dir * (cp - g_t.entry);
      Lbl("p1", L + 4, yy + 6, DirName(g_t.dir) + " " + DoubleToString(g_t.lots0, VolDigits()) + " @ " + Px(g_t.entry),
          (g_t.dir > 0 ? C_GREEN : C_RED), 9, "Segoe UI Semibold");
      Lbl("p2", Rr - 4, yy + 6, Gia(pr) + " gia", (pr >= 0.0 ? C_GREEN : C_RED), 9, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
      Lbl("p3", L + 4, yy + 26, "SL ao", C_DIM, 8);
      Lbl("p4", Rr - 4, yy + 26, Px(g_t.sl) + "  (" + Gia(g_t.dir * (g_t.sl - g_t.entry)) + ")", C_RED, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
      Lbl("p5", L + 4, yy + 42, "Khoa lai", C_DIM, 8);
      Lbl("p6", Rr - 4, yy + 42, (g_t.locked ? Px(g_t.entry + g_t.dir * g_t.lockLv) + "  (" + Gia(g_t.lockLv) + ")"
                                  : "cho lai " + DoubleToString(InpLockStart, 1) + " gia"), (g_t.locked ? C_GOLD : C_DIM), 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
      Lbl("p7", L + 4, yy + 58, "TP1 chi bao", C_DIM, 8);
      Lbl("p8", Rr - 4, yy + 58, Px(g_t.t1) + (g_t.done1 ? "  (xong)" : "  (" + Gia(g_t.dir * (g_t.t1 - g_t.entry)) + ")"), C_TXT, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
      Lbl("p9", L + 4, yy + 74, "TP2 chi bao", C_DIM, 8);
      Lbl("pa", Rr - 4, yy + 74, Px(g_t.t2) + "  (" + Gia(g_t.dir * (g_t.t2 - g_t.entry)) + ")", C_TXT, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
      Lbl("pb", L + 4, yy + 90, "Lai lon nhat " + Gia(g_t.peak) + " gia", C_DIM, 8);
     }
   else
     {
      Lbl("p1", L + 4, yy + 6, "Chua co lenh", C_DIM, 9, "Segoe UI Semibold");
      string em[] = {"p2", "p4", "p6", "p7", "p8", "p9", "pa", "pb"};
      for(int i = 0; i < ArraySize(em); i++)
         Lbl(em[i], L + 4, yy + 26, "", C_DIM, 8);
      Lbl("p3", L + 4, yy + 26, Cut((g_hint1 != "" ? g_hint1 : g_status), 44), C_TXT, 8);
      Lbl("p5", L + 4, yy + 42, g_hint2, C_TXT, 8);
     }
   yy += 116;

   Lbl("d1", L, yy, "Hom nay", C_DIM, 8);
   Lbl("d2", Rr, yy, Money(g_todayPL) + "   thang " + IntegerToString(g_todayWin) + " / thua " + IntegerToString(g_todayLoss),
       (g_todayPL >= 0.0 ? C_GREEN : C_RED), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 16;
   Lbl("d3", L, yy, "Spread", C_DIM, 8);
   Lbl("d4", Rr, yy, DoubleToString(Spread() / g_unit, 2) + " / " + DoubleToString(InpMaxSpread, 2) + " gia",
       (Spread() <= InpMaxSpread * g_unit ? C_TXT : C_ORANGE), 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
   yy += 16;
   string st = "DANG CHAY";
   color  sc = C_GREEN;
   if(!g_indOk)
     {
      st = "CHO CHI BAO";
      sc = C_ORANGE;
     }
   if(g_paused)
     {
      st = "TAM DUNG";
      sc = C_ORANGE;
     }
   if(g_dayStop || (InpMaxLossTradesDay > 0 && g_todayLoss >= InpMaxLossTradesDay))
     {
      st = "NGHI DEN MAI";
      sc = C_RED;
     }
   if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) == 0 || MQLInfoInteger(MQL_TRADE_ALLOWED) == 0)
     {
      st = "CHUA BAT ALGO TRADING";
      sc = C_RED;
     }
   Lbl("d5", L, yy, "Trang thai", C_DIM, 8);
   Lbl("d6", Rr, yy, st, sc, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 22;

   int bw = (PW - 24) / 2;
   Btn("bBuy", x + 8, yy, bw, 24, (g_buy ? "BUY: BAT" : "BUY: TAT"), (g_buy ? C_GREEN : C_BG2), (g_buy ? C_BG : C_DIM));
   Btn("bSell", x + 16 + bw, yy, bw, 24, (g_sell ? "SELL: BAT" : "SELL: TAT"), (g_sell ? C_RED : C_BG2), (g_sell ? C_TXT : C_DIM));
   yy += 30;
   Btn("bPause", x + 8, yy, bw, 24, (g_paused ? "CHAY TIEP" : "TAM DUNG"), (g_paused ? C_ORANGE : C_BG2), (g_paused ? C_BG : C_TXT));
   bool cf = (g_handMs > GetTickCount64());
   Btn("bClose", x + 16 + bw, yy, bw, 24, (cf ? "BAM LAN NUA" : "DONG LENH"), (cf ? C_RED : C_BG2), C_TXT);
  }

void DrawLines()
  {
   bool on = g_t.on;
   HLine("SL", (on ? g_t.sl : 0.0), C_RED, STYLE_DASH, "SL AO");
   HLine("LK", (on && g_t.locked ? NormPrice(g_t.entry + g_t.dir * g_t.lockLv) : 0.0), C_GOLD, STYLE_SOLID, "KHOA LAI");
   HLine("T1", (on && !g_t.done1 ? g_t.t1 : 0.0), C_GREEN, STYLE_DOT, "TP1");
   HLine("T2", (on ? g_t.t2 : 0.0), C_GREEN, STYLE_DASH, "TP2");
  }

void Refresh(const bool force)
  {
   if(!g_draw || !InpPanel)
      return;
   ulong now = GetTickCount64();
   if(!force && now - g_visMs < 300)
      return;
   g_visMs = now;
   g_drawn = false;
   DrawPanel();
   DrawLines();
   if(g_drawn)
      ChartRedraw(0);
  }

//+------------------------------------------------------------------+
//| Nut bat/tat: nho lai sau khi khoi dong, doi tham so thi theo tham so |
//+------------------------------------------------------------------+
void LoadToggles()
  {
   g_buy = InpAllowBuy;
   g_sell = InpAllowSell;
   g_paused = false;
   double snap = (InpAllowBuy ? 1.0 : 0.0) + (InpAllowSell ? 2.0 : 0.0);
   if(!g_tester && GvGet("in", -1) == snap)
     {
      g_buy = (GvGet("bB", g_buy ? 1 : 0) > 0.5);
      g_sell = (GvGet("bS", g_sell ? 1 : 0) > 0.5);
      g_paused = (GvGet("bP", 0) > 0.5);
     }
   GvSet("in", snap);
   SaveToggles();
  }

void SaveToggles()
  {
   GvSet("bB", (g_buy ? 1.0 : 0.0));
   GvSet("bS", (g_sell ? 1.0 : 0.0));
   GvSet("bP", (g_paused ? 1.0 : 0.0));
  }

//+------------------------------------------------------------------+
//| Su kien                                                          |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_ready = false;
   g_sym = _Symbol;
   g_digits = (int)SymbolInfoInteger(g_sym, SYMBOL_DIGITS);
   g_point = SymbolInfoDouble(g_sym, SYMBOL_POINT);
   g_tick = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_SIZE);
   if(g_tick <= 0.0)
      g_tick = g_point;
   g_unit = DetectUnit();
   g_tester = (MQLInfoInteger(MQL_TESTER) != 0);
   g_draw = (!g_tester || MQLInfoInteger(MQL_VISUAL_MODE) != 0);
   g_netting = (AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
   g_gvp = "MMB_" + IntegerToString((long)InpMagic) + "_" + g_sym + "_";

   if(InpLockStart <= 0.0 || InpLockTrail <= 0.0 || InpLockMin < 0.0 || InpLockMin >= InpLockStart)
     {
      Print("[MMB] Khoa lai: muc bat > 0, khoang bam > 0, muc giu toi thieu phai nho hon muc bat");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpTP1ClosePct < 0.0 || InpTP1ClosePct > 100.0 || InpRiskPct < 0.0 || InpMaxSLATR < 0.0 || InpEmergencyMult < 1.0 ||
      InpSLBufferATR < 0.0 || InpMaxEntryDelayMin < 1 || InpAtrPeriod < 1 || InpTp1R <= 0.0 || InpTp2R <= 0.0 || InpMaxSpread <= 0.0)
     {
      Print("[MMB] Tham so khong hop le: TP1 % 0-100, rui ro >= 0, SL cuu ho >= 1, TP x R > 0, spread toi da > 0");
      return INIT_PARAMETERS_INCORRECT;
     }

   g_hAtr = iATR(g_sym, InpTF, InpAtrPeriod);
   if(g_hAtr == INVALID_HANDLE)
     {
      Print("[MMB] Khong tao duoc ATR");
      return INIT_FAILED;
     }
   ZeroMemory(g_t);
   ZeroMemory(g_tk);
   g_h = INVALID_HANDLE;
   g_indTries = 0;
   g_indRetryMs = 0;
   g_indMsg = "Cho tick dau tien";
   g_hint1 = "";
   g_hint2 = "";
   g_dayKey = -1;
   if(g_tester)
      GlobalVariablesDeleteAll(g_gvp);
   g_sigDone = (datetime)(long)GvGet("sd", 0);
   LoadToggles();
   if(MQLInfoInteger(MQL_DLLS_ALLOWED) == 0)
     {
      Print("[MMB] CHU Y: chi bao can DLL. Bat Tools > Options > Expert Advisors > Allow DLL imports");
      if(!g_tester)
         Alert("MM H1 BOT: chi bao can DLL. Bat Tools > Options > Expert Advisors > Allow DLL imports, roi gan lai bot.");
     }
   if(!g_tester)
      EventSetTimer(1);
   PrintFormat("[MMB] %s v%s | %s | 1 gia = %s | %s | loc xu huong %s | BUY %s SELL %s", EA_NAME, EA_VERSION, g_sym,
               DoubleToString(g_unit, g_digits), (g_netting ? "NETTING" : "HEDGING"), EnumToString(InpTrendMode),
               (g_buy ? "bat" : "tat"), (g_sell ? "bat" : "tat"));
   ResetDraw();
   if(g_draw)
     {
      g_width = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
      ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
     }
   g_ready = true;
   Refresh(true);
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   if(g_t.on)
      SaveTrade();
   DropIndicator();
   if(g_hAtr != INVALID_HANDLE)
      IndicatorRelease(g_hAtr);
   g_hAtr = INVALID_HANDLE;
   ObjectsDeleteAll(0, PFX);
   ChartRedraw(0);
  }

void OnTick()
  {
   if(!g_ready || !SymbolInfoTick(g_sym, g_tk) || g_tk.bid <= 0.0 || g_tk.ask <= 0.0)
      return;
   if(g_indTries == 0)
      g_off = CalcOffset();
   //--- canh lenh truoc, nap chi bao va ve panel sau
   CheckNewDay();
   CheckDailyLoss();
   ManageTrade();
   EnsureIndicator();
   UpdateStats();
   TryEntry();
   Refresh(false);
  }

void OnTimer()
  {
   if(!g_ready || g_tester)
      return;
   //--- dang cho dong lenh (nut bam / san tu choi lan truoc): thu lai ma khong can cho tick
   if(g_t.on && g_t.why != WHY_NONE && SymbolInfoTick(g_sym, g_tk) && g_tk.bid > 0.0 && g_tk.ask > 0.0)
      ManageTrade();
   Refresh(false);
  }

void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
  {
   if(trans.type == TRADE_TRANSACTION_DEAL_ADD && trans.symbol == g_sym)
      g_statsDirty = true;
  }

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      int w = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
      if(w != g_width)
        {
         g_width = w;
         Refresh(true);
        }
      return;
     }
   if(id == CHARTEVENT_OBJECT_DELETE)
     {
      //--- ai do xoa object cua panel: ve lai tu dau
      if(StringFind(sparam, PFX) == 0 && StringFind(sparam, PFX + "L_") != 0)
         ResetDraw();
      return;
     }
   if(id != CHARTEVENT_OBJECT_CLICK || StringFind(sparam, PFX) != 0)
      return;
   string k = StringSubstr(sparam, StringLen(PFX));
   if(k == "bBuy")
      g_buy = !g_buy;
   else
      if(k == "bSell")
         g_sell = !g_sell;
      else
         if(k == "bPause")
            g_paused = !g_paused;
         else
            if(k == "bClose")
              {
               if(g_handMs > GetTickCount64())
                 {
                  g_handMs = 0;
                  if(g_t.on && g_t.why == WHY_NONE)
                    {
                     g_t.why = WHY_HAND;
                     SaveTrade();
                    }
                 }
               else
                  g_handMs = GetTickCount64() + 4000;
              }
            else
               return;
   SaveToggles();
   ResetDraw();
   Refresh(true);
  }
//+------------------------------------------------------------------+
