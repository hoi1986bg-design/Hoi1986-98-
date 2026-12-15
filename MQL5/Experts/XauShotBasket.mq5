//+------------------------------------------------------------------+
//|                                              XauShotBasket.mq5   |
//|                                                        hoi1986   |
//|                                                                  |
//| EA vang (XAUUSD) giao dich theo "RO LENH" (basket), 3 chien luoc |
//| SNIPER / SHOT / SWING. Dung lai tu: bang tham so trong video +   |
//| lich su lenh trong anh chup cua mot EA vang tren MQL5 Market.    |
//|                                                                  |
//| QUAN LY RO (khop tung con so voi lich su lenh 18/11 va 23/10):   |
//|  - Moi tin hieu mo N lenh (mac dinh 5), tat ca CUNG mot SL.      |
//|  - R = khoang cach SL. TP: 2 lenh 0.6R, 2 lenh 1.0R, 1 lenh 3.2R.|
//|    Vi du anh: SL 6.0$ -> TP 3.6 / 6.0 / 19.2 ; SL 5.709$ ->      |
//|    TP 3.426 / 5.709 / 18.269.                                    |
//|  - Gia cham TP1 -> SL cac lenh con lai = entry + (spread + phi)  |
//|    (anh: entry - 0.45 voi lenh SELL).                             |
//|  - Gia cham TP2 -> lenh chay 3.2R trailing cach gia 0.5R.        |
//|  - Lot = % rui ro chia deu cho ca ro (2% / 5 lenh -> 0.03 lot    |
//|    voi von 5042$ va SL 6$, dung nhu anh).                        |
//|  - SWING: lot co dinh 0.01/lenh, so lenh = 1% rui ro / rui ro 1  |
//|    lenh (anh: SL 10.99$ -> 4 lenh, SL 7.4$ -> 5 lenh).           |
//|                                                                  |
//| VAO LENH (EA goc dong ma nguon -> phan nay la TAI DUNG hop ly    |
//| tu cac nhan tren panel: xu huong M15/H1/H4, phien A, NY open,  |
//| DXY, SMT, ADR, "Waiting for a bounce at a level"...):            |
//|  SHOT  : M5 theo xu huong H1, gia hoi ve EMA20 roi pha day/dinh  |
//|          nen hoi -> vao ngay trong nen (tick).                   |
//|  SWING : M5, gia bat lai tai moc (PDH/PDL/PWH/PWL/A/NY open/  |
//|          so tron) -> vao luc mo nen moi.                          |
//|  SNIPER: M5, quet thanh khoan A/PDH/PDL + nen xac nhan manh.  |
//|                                                                  |
//| Chay moi san: tu nhan hau to symbol, so le 2/3, kieu khop lenh,  |
//| stops/freeze level, lot min/step, tai khoan USD/CENT/ECN,        |
//| Hedging (nhieu lenh) va Netting (1 lenh + chot tung phan).       |
//+------------------------------------------------------------------+
#property copyright   "hoi1986"
#property version     "1.00"
#property description "XAU SHOT BASKET: EA vang dang ro lenh (5 lenh/tin hieu, TP 0.6R/1.0R/3.2R, hoa von sau TP1, trailing sau TP2)."
#property description "3 chien luoc M5: SHOT (scalping theo xu huong), SWING (bat lai tai moc), SNIPER (quet thanh khoan)."
#property description "Khong khoa tai khoan/san. Tu thich ung symbol, so le, kieu khop lenh, USD/CENT/ECN, Hedging/Netting."

//+------------------------------------------------------------------+
//| Hang so                                                          |
//+------------------------------------------------------------------+
#define EA_NAME      "XAU SHOT BASKET"
#define EA_VERSION   "1.00"
#define OBJ_PFX      "XSB_"
#define STRAT_SNIPER 1
#define STRAT_SHOT   2
#define STRAT_SWING  3
#define KIND_TP1     1
#define KIND_TP2     2
#define KIND_TP3     3

#define PX 8
#define PY 26
#define PW 300
#define PH 676

#define C_BG     C'14,14,17'
#define C_BG2    C'24,24,29'
#define C_LINE   C'48,48,56'
#define C_TXT    C'225,225,230'
#define C_DIM    C'125,125,135'
#define C_GREEN  C'38,201,98'
#define C_RED    C'235,77,75'
#define C_ORANGE C'240,170,40'
#define C_GOLD   C'212,175,55'

enum ENUM_PANEL_THEME
  {
   THEME_GOLD      = 0, // Vang
   THEME_CYAN_GOLD = 1  // Xanh ngoc + vang
  };

//+------------------------------------------------------------------+
//| Tham so (thu tu va gia tri mac dinh theo bang tham so trong video)|
//+------------------------------------------------------------------+
input group "=== 1. RUI RO ==="
input double InpRiskPercent       = 2.0;   // Rui ro moi tin hieu SNIPER/SHOT, % tai khoan (ca ro). 0 = lot co dinh
input double InpFixedLot          = 0.01;  // Lot MOI lenh khi Rui ro % = 0 (goi y 0.01 / 500 USD)
input int    InpTradesShot        = 5;     // So lenh moi tin hieu SNIPER va SHOT (1-10)
input int    InpTradesSwing       = 5;     // So lenh moi tin hieu SWING (1-10)

input group "=== 2. BAO VE TAI KHOAN ==="
input double InpMaxDailyLossPct   = 5.0;   // Lo toi da trong NGAY, % equity: dong het, nghi den mai (0 = tat)
input double InpMaxTotalLossPct   = 0.0;   // Lo TONG toi da, % so du ban dau: dong het, dung EA (0 = tat)
input double InpDailyTargetPct    = 0.0;   // Muc tieu lai NGAY %: dong het, nghi den mai (0 = tat)
input bool   InpPropFirmMode      = false; // PROP FIRM: rui ro <=1%, lo ngay 4%, lo tong 8%, loc tin BAT
input double InpInitialBalance    = 0.0;   // So du ban dau de tinh lo TONG (0 = tu ghi nhan lan chay dau)
input int    InpMaxLossBasketsDay = 3;     // Thua N ro trong NGAY (moi chien luoc cong lai): ngung vao lenh moi den mai (0 = tat)
input int    InpMaxLossPerStratDay = 2;    // Moi chien luoc thua N ro trong ngay: chien luoc do nghi den mai (0 = tat)
input double InpMaxTotalOpenRiskPct = 4.0; // Tong rui ro dang mo toi da cua TAT CA ro (% so du, 0 = tat)

input group "=== 3. CHI PHI SAN ==="
input bool   InpAllowMinLot       = true;  // Rui ro khong du lot: van mo 1 lenh lot toi thieu cua san
input double InpCommissionPerLot  = -1.0;  // Phi hoa hong 2 chieu / 1 lot (tien tai khoan). -1 = tu tinh tu lich su
input double InpMaxSpreadPips     = 5.0;   // Spread toi da de vao lenh - vang (pip, 1 pip = 0.1$). Standard: 6-8
input double InpMaxSpreadPipsBTC  = 50.0;  // Spread toi da - BTC (pip, 1 pip = 1$)
input bool   InpCostFilter        = true;  // Ca 3 chien luoc: bo qua neu spread + phi > X% khoang TP1
input double InpCostMaxPct        = 20.0;  // X% cua bo loc chi phi

input group "=== 4. PHIEN GIAO DICH (gio GMT) ==="
input int    InpSessionStartGMT   = 7;     // Gio GMT bat dau giao dich (7 = 07:00 GMT)
input int    InpSessionEndGMT     = 19;    // Gio GMT ket thuc giao dich (19 = 19:00 GMT)
input bool   InpBlockNYAfternoon  = false; // true = SHOT khong vao lenh moi trong khung chan ben duoi
input int    InpShotBlockFromGMT  = 12;    // SHOT: chan tu gio GMT (tinh ca gio nay)
input int    InpShotBlockToGMT    = 18;    // SHOT: chan den gio GMT (khong tinh)
input int    InpAsiaStartGMT      = 0;     // Phien A: bat dau (gio GMT)
input int    InpAsiaEndGMT        = 7;     // Phien A: ket thuc (gio GMT)
input int    InpNYOpenHourNY      = 8;     // Gio mo cua New York (gio NY, tu tinh DST)
input int    InpNYOpenMinuteNY    = 0;     // Phut mo cua New York
input int    InpTesterGMTOffset   = 2;     // Chi cho TESTER: may chu la GMT+X (live tu dong)
input bool   InpTesterUSDST       = true;  // Chi cho TESTER: may chu +1 gio theo DST My (san GMT+2/+3)

input group "=== 5. HIEN THI ==="
input bool   InpSounds            = true;  // Am thanh khi mo/dong lenh va khi co diem vao
input bool   InpBottomBar         = true;  // Thanh den o day chart
input bool   InpShowPrevLevels    = true;  // Moc ngay/tuan truoc (cao/thap) tren chart
input bool   InpWatermark         = true;  // Chu chim symbol + phien o nen chart
input bool   InpSessionLines      = true;  // Duong mo phien A/London/New York + Fix London
input bool   InpPopups            = true;  // Thong bao tren chart khi mo/dong lenh
input double InpWeeklyTargetPct   = 3.0;   // Muc tieu TUAN (% so du) cho thanh TUAN tren panel
input bool   InpTradeArrows       = true;  // Mui ten vao lenh + so tien moi lan dong
input bool   InpTradeLines        = true;  // Duong Entry, TP1, TP2, TP3, SL tren chart
input bool   InpContextBar        = true;  // Boi canh: dollar, phien A, NY open, SMT, ADR
input ENUM_PANEL_THEME InpTheme   = THEME_GOLD; // Mau panel
input bool   InpApplyChartStyle   = true;  // Ap mau chart cua EA khi khoi dong

input group "=== 6. CHIEN LUOC (live: panel dieu khien) ==="
input bool   InpSniperOn          = false; // SNIPER bat (video tester: true; panel live trong anh: TAT -> mac dinh TAT)
input bool   InpShotOn            = true;  // SHOT bat
input bool   InpSwingOn           = true;  // SWING bat
input bool   InpSessionsOnly      = true;  // true = chi trong khung gio, false = 24h
input bool   InpResetPanelState   = false; // true = bo trang thai nut da luu, dung lai tham so tren

input group "=== 7. BO LOC ==="
input bool   InpProFilters        = true;  // Bo loc PRO (diem hop luu + khong nguoc H4)
input int    InpProMinScore       = 55;    // Diem hop luu toi thieu cho SHOT (0-100)
input int    InpSwingMinScore     = 50;    // Diem hop luu toi thieu cho SWING (0-100)
input bool   InpADRBrake          = false; // SHOT/SNIPER: phanh ADR (khong vao CUNG chieu khi ADR da het)
input double InpADRBrakePct       = 100.0; // Nguong ADR % de phanh
input int    InpADRDays           = 10;    // So ngay tinh ADR
input double InpMaxATRRatio       = 2.0;   // Bo qua lenh moi khi ATR M5 > x lan trung binh (giat manh/tin). 0 = tat
input bool   InpUseIntermarket    = true;  // Dung DXY + Bac (SMT) cho boi canh
input string InpDXYSymbol         = "";    // Ma DXY (de trong = tu tim, khong co thi tu tinh tu cap USD)
input string InpSMTSymbol         = "";    // Ma so sanh SMT (de trong = tu tim XAGUSD)
input double InpDXYNeutralPct     = 0.05;  // DXY thay doi < X% = trung tinh
input bool   InpNewsFilter        = false; // Loc tin manh USD (Prop firm tu bat)
input int    InpNewsBeforeMin     = 30;    // So phut truoc tin
input int    InpNewsAfterMin      = 30;    // So phut sau tin
input bool   InpWriteCSV          = true;  // Ghi CSV moi lenh mo/dong vao MQL5\Files

input group "=== 8. QUAN LY RO LENH ==="
input double InpTP1R              = 0.6;   // TP1 = x R (R = khoang SL)
input double InpTP2R              = 1.0;   // TP2 = x R
input double InpTP3R              = 3.2;   // TP3 (lenh chay) = x R
input bool   InpBEAfterTP1        = true;  // Cham TP1 -> SL cac lenh con lai ve hoa von
input bool   InpBECoverCosts      = true;  // Hoa von cong them spread + phi
input double InpBEMinLockPips     = 1.0;   // Khoa lai toi thieu khi hoa von (pip)
input bool   InpTrailAfterTP2     = true;  // Cham TP2 -> trailing cac lenh con lai
input double InpTrailR            = 0.5;   // Khoang trailing = x R
input double InpTrailStepPips     = 1.0;   // Buoc doi SL toi thieu (pip)
input int    InpTrendFast         = 21;    // EMA nhanh xac dinh xu huong M15/H1/H4
input int    InpTrendSlow         = 50;    // EMA cham xac dinh xu huong M15/H1/H4

input group "=== 8B. TP AO BAM GIA (an voi san) ==="
input bool   InpVTPOn             = true;  // Bat TP ao: lai tu X gia tro len thi keo TP ao bam theo gia
input double InpVTPStartPrice     = 2.0;   // X: lai bao nhieu GIA thi bat TP ao (vang: 1 gia = 1$ = 10 pip)
input double InpVTPTrailPrice     = 1.0;   // TP ao cach dinh lai bao nhieu GIA (gia lui ve cham TP ao -> dong ca ro)
input double InpVTPStartBTC       = 200.0; // Rieng BTC: lai bao nhieu gia thi bat TP ao
input double InpVTPTrailBTC       = 100.0; // Rieng BTC: TP ao cach dinh bao nhieu gia
input bool   InpVTPMoveRealSL     = true;  // Khi bat TP ao: doi SL that ve hoa von + phi (an toan khi mat mang)
input bool   InpVTPLetRun         = false; // Khi bat TP ao: bo TP that tren san, de TP ao tu chot (gong lai)

input group "=== 9. SNIPER (quet thanh khoan) ==="
input bool   InpSniperNoSameSideAfterLoss = true; // Sau ro THUA: khong vao cung chieu den het ngay
input int    InpSniperCooldownBars  = 6;   // Nghi sau moi ro (so nen M5, 6 = 30 phut)
input int    InpSniperSweepLookback = 6;   // Tim nen quet trong N nen M5 gan nhat
input double InpSniperDispATR       = 0.8; // Nen xac nhan: than nen >= x ATR M5
input double InpSniperSLMinATR      = 0.8; // SL toi thieu (x ATR M5)
input double InpSniperSLMaxATR      = 4.0; // SL toi da (x ATR M5), lon hon thi bo tin hieu
input bool   InpSniperBTCBlock      = true;// BTC: khong mo ro moi trong khung gio duoi
input int    InpSniperBTCBlockFrom  = 12;  // BTC: chan tu gio GMT (tinh ca gio nay)
input int    InpSniperBTCBlockTo    = 16;  // BTC: chan den gio GMT (khong tinh)

input group "=== 10. SHOT (scalping M5) ==="
input bool   InpShotTimeStop        = true; // Dong ro neu chua cham TP1/hoa von sau X phut
input int    InpShotMaxMinutes      = 60;   // X phut toi da cua ro chua duoc bao ve
input bool   InpShotLevelBlock      = true; // Sau ro THUA: chan cung chieu quanh vung gia do
input int    InpShotLevelBlockHours = 6;    // So gio chan vung gia
input double InpShotLevelRadiusPips = 30;   // Ban kinh vung chan (pip, 30 pip = 3$ vang)
input bool   InpShotNoChase         = false;// Bo qua neu gia da chay qua diem kich hoat > X pip
input double InpShotChasePips       = 5;    // X pip (chong duoi gia)
input double InpAntiImpulseATR      = 1.0;  // Chong xung luc: bo qua neu nen nguoc chieu > x ATR M5
input double InpShotSLMinPips       = 30;   // SL toi thieu (pip)
input double InpShotSLMaxPips       = 60;   // SL toi da (pip, anh: 6.0$)
input double InpShotMaxClampPct     = 30;   // SL cau truc vuot max <= X% thi ep ve max; vuot nhieu hon thi BO lenh
input double InpShotSLMinATR        = 0.8;  // SL toi thieu = x ATR M5 (chong dinh SL vi nhieu). 0 = tat
input bool   InpShotNeedM15         = true; // M15 phai CUNG chieu H1 (false = chi can khong nguoc chieu)
input int    InpShotArmBars         = 3;    // Diem kich hoat con hieu luc N nen M5

input group "=== 11. SWING (bat lai tai moc, chi vang) ==="
input double InpSwingRiskPct        = 1.0;  // Rui ro moi ro (% so du). Prop firm: toi da 0.5
input double InpSwingMaxOpenRiskPct = 3.0;  // Tong rui ro mo toi da cua tat ca ro SWING (%)
input bool   InpSwingFullTrades     = false;// true = luon mo du so lenh (lot theo rui ro)
input double InpSwingLotEach        = 0.01; // Lot moi lenh khi false (so lenh tu dieu chinh theo rui ro)
input bool   InpSwingManage         = true; // Hoa von + trailing cho SWING (false = chi TP/SL co dinh)
input int    InpSwingCloseDays      = 5;    // Dong neu sau N ngay chua tung dat +0.5R (0 = tat)
input bool   InpSwingFridayClose    = true; // Toi thu Sau dong ro chua duoc bao ve
input int    InpFridayCloseHourGMT  = 20;   // Gio GMT dong toi thu Sau
input double InpSwingSLMinPips      = 50;   // SL toi thieu (pip)
input double InpSwingSLMaxPips      = 150;  // SL toi da (pip), vuot thi bo tin hieu
input double InpSwingTouchATR       = 0.3;  // Dung sai cham moc (x ATR M5)
input int    InpLevelCooldownHours  = 6;    // Moi moc chi vao 1 lan trong N gio

input group "=== 12. KHAC ==="
input ulong  InpMagic               = 20261118; // Magic number
input double InpSlippagePips        = 3.0;  // Truot gia toi da (pip)
input bool   InpStopsAfterOpen      = false;// San ECN tu choi SL/TP luc mo: dat SL/TP sau khi khop
input bool   InpGoldOnly            = true; // SHOT/SWING chi chay tren vang (XAU/GOLD)

//+------------------------------------------------------------------+
//| Cau truc du lieu                                                 |
//+------------------------------------------------------------------+
struct SBasket
  {
   int      id;
   int      strat;
   int      dir;        // +1 buy, -1 sell
   double   R;          // khoang SL ban dau (gia)
   double   entry;      // gia vao trung binh
   double   sl0;        // SL ban dau
   datetime openTime;
   int      n1;         // so lenh TP1
   int      n2;         // so lenh TP2
   int      n3;         // so lenh TP3
   double   lot;        // lot moi lenh
   double   level;      // moc gia lien quan
   double   mfe;        // loi nhuan lon nhat da dat (gia)
   double   beLock;     // muc khoa hoa von (gia), chot luc cham TP1
   bool     vtpOn;      // TP ao da bat (lai >= X gia)
   bool     vtpHit;     // gia da lui ve TP ao -> dong ca ro
   int      stage;      // 0 chua bao ve, 1 da qua TP1, 2 da qua TP2
   bool     done1;      // netting: da chot phan TP1
   bool     done2;      // netting: da chot phan TP2
   int      legsOpen;   // so lenh dang mo (cap nhat moi tick)
   double   floating;   // lai/lo tha noi
   double   curSL;      // SL hien tai (lenh dau tien)
   ulong    createdMs;
   ulong    emptyMs;
  };

struct SContext
  {
   bool     ok;
   int      trM15;
   int      trH1;
   int      trH4;
   double   atr;
   double   atrAvg;
   int      volState;
   double   e20;
   double   e50;
   double   asiaH;
   double   asiaL;
   bool     asiaReady;
   int      asiaCode;
   int      asiaState;
   double   nyOpen;
   bool     nyReady;
   int      nySide;
   double   dxyChg;
   bool     dxyOk;
   int      dxyDir;
   int      smt;
   bool     smtOk;
   double   adr;
   double   adrPct;
   int      dayDir;
   double   pdh;
   double   pdl;
   double   pwh;
   double   pwl;
   double   dayOpen;
   int      scoreBuy;
   int      scoreSell;
   datetime asiaStart;
   datetime asiaEnd;
   datetime londonOpen;
   datetime nyOpenTime;
   datetime fixAM;
   datetime fixPM;
  };

struct SArm
  {
   bool     active;
   int      dir;
   double   trigger;
   double   invalid;
   double   slRef;
   datetime barTime;
  };

struct SZone
  {
   int      dir;
   double   price;
   datetime until;
  };

struct SModTry
  {
   ulong    ticket;
   ulong    ms;
  };

//+------------------------------------------------------------------+
//| Bien toan cuc                                                    |
//+------------------------------------------------------------------+
string   g_sym = "";
string   g_symPrefix = "";
string   g_symSuffix = "";
int      g_digits = 0;
double   g_point = 0.0;
double   g_tickSize = 0.0;
double   g_pip = 0.0;
bool     g_isGold = false;
bool     g_isBTC = false;
bool     g_netting = false;
bool     g_tester = false;
bool     g_visual = false;
bool     g_draw = true;
bool     g_ready = false;
string   g_gvp = "";
MqlTick  g_tk;
MqlRates g_r[];
datetime g_lastBar = 0;
ulong    g_lastCtxTryMs = 0;

int hATR5 = INVALID_HANDLE;
int hE20  = INVALID_HANDLE;
int hE50  = INVALID_HANDLE;
int hF15  = INVALID_HANDLE;
int hS15  = INVALID_HANDLE;
int hFH1  = INVALID_HANDLE;
int hSH1  = INVALID_HANDLE;
int hFH4  = INVALID_HANDLE;
int hSH4  = INVALID_HANDLE;

bool g_onSniper = false;
bool g_onShot = true;
bool g_onSwing = true;
bool g_sessionsOnly = true;
bool g_paused = false;
bool g_prop = false;

ENUM_ORDER_TYPE_FILLING g_fill = ORDER_FILLING_FOK;
bool     g_fillOk = false;
ulong    g_nextTradeMs = 0;

int      g_gmtOffset = 0;
long     g_offKey = -1;

double   g_commPerLot = 0.0;
double   g_initBal = 0.0;
double   g_dayStartEq = 0.0;
double   g_dayPeakEq = 0.0;
double   g_dayMaxDD = 0.0;
int      g_dayKey = -1;
bool     g_dayStop = false;
bool     g_totalStop = false;
string   g_stopReason = "";
double   g_beLock = 0.0;

string   g_dxySym = "";
bool     g_dxySynth = false;
string   g_fx[6];
double   g_fxW[6];
string   g_smtSym = "";

SContext g_ctx;
SBasket  g_b[];
SArm     g_arm;
SZone    g_blocks[];
SZone    g_used[];
SModTry  g_mod[];
int      g_sniperBlockBuyDay = -1;
int      g_lossToday = 0;
int      g_lossStrat[4];
int      g_sniperBlockSellDay = -1;
datetime g_lastSniperTime = 0;

string   g_stSn = "";
string   g_stSh = "";
string   g_stSw = "";

double   g_today = 0.0;
double   g_todaySt[4];
double   g_week = 0.0;
double   g_month = 0.0;
int      g_wins = 0;
int      g_losses = 0;
int      g_last10[10];
int      g_nLast = 0;
bool     g_statsDirty = true;
ulong    g_lastStatsMs = 0;
ulong    g_lastVisMs = 0;
ulong    g_lastCtxMs = 0;

string   g_popText = "";
color    g_popClr = clrWhite;
ulong    g_popUntilMs = 0;
ulong    g_closeConfirmUntil = 0;
string   g_drawn[];
datetime g_newsTimes[];
datetime g_newsLoaded = 0;

//+------------------------------------------------------------------+
//| Tien ich chung                                                   |
//+------------------------------------------------------------------+
int IMax(const int a, const int b) { return (a > b ? a : b); }
int IMin(const int a, const int b) { return (a < b ? a : b); }

ulong NowMs()
  {
   if(g_tester)
      return (ulong)TimeCurrent() * 1000;
   return GetTickCount64();
  }

double NormPrice(const double p)
  {
   if(g_tickSize <= 0.0)
      return NormalizeDouble(p, g_digits);
   return NormalizeDouble(MathRound(p / g_tickSize) * g_tickSize, g_digits);
  }

double StopsDist()  { return (double)SymbolInfoInteger(g_sym, SYMBOL_TRADE_STOPS_LEVEL) * g_point; }
double FreezeDist() { return (double)SymbolInfoInteger(g_sym, SYMBOL_TRADE_FREEZE_LEVEL) * g_point; }
double Spread()     { return MathMax(0.0, g_tk.ask - g_tk.bid); }

string Money(const double v) { return (v >= 0.0 ? "+" : "") + DoubleToString(v, 2); }
string Px(const double p)    { return DoubleToString(p, g_digits); }
string Mid()                 { return ShortToString(0x00B7); }
string Dot()                 { return ShortToString(0x25CF); }

string Arrow(const int d)
  {
   if(d > 0)
      return ShortToString(0x25B2);
   if(d < 0)
      return ShortToString(0x25BC);
   return ShortToString(0x25C6);
  }

string Cut(const string s, const int n)
  {
   if(StringLen(s) <= n)
      return s;
   return StringSubstr(s, 0, n - 2) + "..";
  }

color Accent() { return (InpTheme == THEME_CYAN_GOLD ? C'0,200,210' : C_GOLD); }

string StratLetter(const int s)
  {
   if(s == STRAT_SNIPER)
      return "N";
   if(s == STRAT_SHOT)
      return "H";
   return "W";
  }

int StratFromLetter(const string l)
  {
   if(l == "N")
      return STRAT_SNIPER;
   if(l == "H")
      return STRAT_SHOT;
   if(l == "W")
      return STRAT_SWING;
   return 0;
  }

string StratName(const int s)
  {
   if(s == STRAT_SNIPER)
      return "SNIPER";
   if(s == STRAT_SHOT)
      return "SHOT";
   if(s == STRAT_SWING)
      return "SWING";
   return "?";
  }

string DirName(const int d) { return (d > 0 ? "BUY" : "SELL"); }

double KindMult(const int k)
  {
   if(k == KIND_TP1)
      return InpTP1R;
   if(k == KIND_TP2)
      return InpTP2R;
   return InpTP3R;
  }

ulong SlippagePoints()
  {
   double pts = MathRound(InpSlippagePips * g_pip / g_point);
   if(pts < 0.0)
      pts = 0.0;
   return (ulong)pts;
  }

//--- cai dat hieu luc (prop firm ghi de)
double EffRisk()      { return (g_prop ? MathMin(InpRiskPercent, 1.0) : InpRiskPercent); }
double EffSwingRisk() { return (g_prop ? MathMin(InpSwingRiskPct, 0.5) : InpSwingRiskPct); }
double EffDailyLoss()
  {
   if(!g_prop)
      return InpMaxDailyLossPct;
   return (InpMaxDailyLossPct > 0.0 ? MathMin(InpMaxDailyLossPct, 4.0) : 4.0);
  }
double EffTotalLoss()
  {
   if(!g_prop)
      return InpMaxTotalLossPct;
   return (InpMaxTotalLossPct > 0.0 ? MathMin(InpMaxTotalLossPct, 8.0) : 8.0);
  }
bool   EffNews()        { return (InpNewsFilter || g_prop); }
// TP ao: vang 1 gia = 1.0; BTC dung input rieng; ma khac 1 gia = 10 pip
double VTPStart()       { return (g_isBTC ? InpVTPStartBTC : (g_isGold ? InpVTPStartPrice : InpVTPStartPrice * 10.0 * g_pip)); }
double VTPTrail()       { return (g_isBTC ? InpVTPTrailBTC : (g_isGold ? InpVTPTrailPrice : InpVTPTrailPrice * 10.0 * g_pip)); }
double RiskBase()       { return MathMin(AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY)); }
double MaxSpreadPrice() { return (g_isBTC ? InpMaxSpreadPipsBTC : InpMaxSpreadPips) * g_pip; }

//+------------------------------------------------------------------+
//| Global Variables (luu trang thai khi khoi dong lai terminal)     |
//+------------------------------------------------------------------+
string GvName(const string k) { return g_gvp + k; }

double GvGet(const string k, const double def)
  {
   string n = GvName(k);
   if(GlobalVariableCheck(n))
      return GlobalVariableGet(n);
   return def;
  }

void GvSet(const string k, const double v) { GlobalVariableSet(GvName(k), v); }
void GvDel(const string k)                 { GlobalVariableDel(GvName(k)); }

//+------------------------------------------------------------------+
//| Gio GMT / DST                                                    |
//+------------------------------------------------------------------+
datetime MakeTime(const int y, const int m, const int d, const int h)
  {
   MqlDateTime s;
   s.year = y;
   s.mon = m;
   s.day = d;
   s.hour = h;
   s.min = 0;
   s.sec = 0;
   s.day_of_week = 0;
   s.day_of_year = 0;
   return StructToTime(s);
  }

datetime NthSunday(const int y, const int m, const int n, const int h)
  {
   datetime first = MakeTime(y, m, 1, 0);
   MqlDateTime s;
   TimeToStruct(first, s);
   int day = 1 + ((7 - s.day_of_week) % 7) + 7 * (n - 1);
   return MakeTime(y, m, day, h);
  }

datetime LastSunday(const int y, const int m, const int h)
  {
   int ny = (m == 12 ? y + 1 : y);
   int nm = (m == 12 ? 1 : m + 1);
   datetime lastDay = (datetime)((long)MakeTime(ny, nm, 1, 0) - 86400);
   MqlDateTime s;
   TimeToStruct(lastDay, s);
   return MakeTime(y, m, s.day - s.day_of_week, h);
  }

bool IsUSDST(const datetime gmt)
  {
   MqlDateTime s;
   TimeToStruct(gmt, s);
   datetime a = NthSunday(s.year, 3, 2, 7);   // 02:00 EST = 07:00 GMT
   datetime b = NthSunday(s.year, 11, 1, 6);  // 02:00 EDT = 06:00 GMT
   return (gmt >= a && gmt < b);
  }

bool IsUKDST(const datetime gmt)
  {
   MqlDateTime s;
   TimeToStruct(gmt, s);
   datetime a = LastSunday(s.year, 3, 1);
   datetime b = LastSunday(s.year, 10, 1);
   return (gmt >= a && gmt < b);
  }

int ServerGMTOffset()
  {
   long key = (long)TimeCurrent() / 60;
   if(key == g_offKey)
      return g_gmtOffset;
   g_offKey = key;
   if(!g_tester)
     {
      long diff = (long)TimeTradeServer() - (long)TimeGMT();
      g_gmtOffset = (int)(MathRound((double)diff / 1800.0) * 1800.0);
     }
   else
     {
      int off = InpTesterGMTOffset * 3600;
      if(InpTesterUSDST && IsUSDST((datetime)((long)TimeCurrent() - off)))
         off += 3600;
      g_gmtOffset = off;
     }
   return g_gmtOffset;
  }

datetime ServerToGMT(const datetime t) { return (datetime)((long)t - ServerGMTOffset()); }
datetime GMTToServer(const datetime t) { return (datetime)((long)t + ServerGMTOffset()); }

int GMTHour()
  {
   MqlDateTime s;
   TimeToStruct(ServerToGMT(TimeCurrent()), s);
   return s.hour;
  }

bool HourInRange(const int h, const int from, const int to)
  {
   if(from == to)
      return true;
   if(from < to)
      return (h >= from && h < to);
   return (h >= from || h < to);
  }

bool InSession()
  {
   if(!g_sessionsOnly)
      return true;
   return HourInRange(GMTHour(), InpSessionStartGMT, InpSessionEndGMT);
  }

bool IsFridayClose()
  {
   MqlDateTime s;
   TimeToStruct(ServerToGMT(TimeCurrent()), s);
   return (s.day_of_week == 5 && s.hour >= InpFridayCloseHourGMT);
  }

//+------------------------------------------------------------------+
//| Nhan dien symbol (hau to, vang/BTC, pip)                          |
//+------------------------------------------------------------------+
void DetectSymbolKind()
  {
   string up = g_sym;
   StringToUpper(up);
   g_isGold = (StringFind(up, "XAU") >= 0 || StringFind(up, "GOLD") >= 0);
   g_isBTC  = (StringFind(up, "BTC") >= 0 || StringFind(up, "XBT") >= 0);
   string bases[] = {"XAUUSD", "GOLD", "BTCUSDT", "BTCUSD", "XBTUSD"};
   g_symPrefix = "";
   g_symSuffix = "";
   for(int k = 0; k < ArraySize(bases); k++)
     {
      int pos = StringFind(up, bases[k]);
      if(pos < 0)
         continue;
      if(pos > 0)
         g_symPrefix = StringSubstr(g_sym, 0, pos);
      int after = pos + StringLen(bases[k]);
      if(after < StringLen(g_sym))
         g_symSuffix = StringSubstr(g_sym, after);
      break;
     }
  }

double DetectPip()
  {
   string s = g_sym;
   StringToUpper(s);
   if(StringFind(s, "XAU") >= 0 || StringFind(s, "GOLD") >= 0)
      return 0.1;
   if(StringFind(s, "XAG") >= 0 || StringFind(s, "SILVER") >= 0)
      return 0.01;
   if(StringFind(s, "BTC") >= 0 || StringFind(s, "XBT") >= 0 || StringFind(s, "ETH") >= 0)
      return 1.0;
   if(g_digits == 3 || g_digits == 5)
      return g_point * 10.0;
   return g_point;
  }

bool SymbolOk(const string nm)
  {
   if(nm == "")
      return false;
   bool custom = false;
   if(!SymbolExist(nm, custom))
      return false;
   return SymbolSelect(nm, true);
  }

string FindSymbolExact(const string base)
  {
   string c[4];
   c[0] = g_symPrefix + base + g_symSuffix;
   c[1] = base + g_symSuffix;
   c[2] = base;
   c[3] = g_symPrefix + base;
   for(int k = 0; k < 4; k++)
      if(SymbolOk(c[k]))
         return c[k];
   int total = SymbolsTotal(false);
   for(int i = 0; i < total; i++)
     {
      string nm = SymbolName(i, false);
      string up = nm;
      StringToUpper(up);
      if(StringFind(up, base) == 0 && StringLen(up) <= StringLen(base) + 4 && SymbolOk(nm))
         return nm;
     }
   return "";
  }

void InitIntermarket()
  {
   g_dxySym = "";
   g_dxySynth = false;
   g_smtSym = "";
   for(int k = 0; k < 6; k++)
     {
      g_fx[k] = "";
      g_fxW[k] = 0.0;
     }
   if(!InpUseIntermarket)
      return;
   if(InpDXYSymbol != "")
     {
      if(SymbolOk(InpDXYSymbol))
         g_dxySym = InpDXYSymbol;
     }
   else
     {
      string cand[] = {"DXY", "USDX", "DX", "USDIDX", "USDINDEX", "DOLLARINDEX"};
      for(int k = 0; k < ArraySize(cand); k++)
        {
         string f = FindSymbolExact(cand[k]);
         if(f != "")
           {
            g_dxySym = f;
            break;
           }
        }
     }
   if(g_dxySym == "")
     {
      // DXY tong hop: log(DXY) = sum(w * log(cap))
      string base[6] = {"EURUSD", "USDJPY", "GBPUSD", "USDCAD", "USDSEK", "USDCHF"};
      double w[6]    = {-0.576, 0.136, -0.119, 0.091, 0.042, 0.036};
      for(int k = 0; k < 6; k++)
        {
         g_fx[k]  = FindSymbolExact(base[k]);
         g_fxW[k] = w[k];
        }
      g_dxySynth = (g_fx[0] != "");
     }
   if(InpSMTSymbol != "")
     {
      if(SymbolOk(InpSMTSymbol))
         g_smtSym = InpSMTSymbol;
     }
   else
      if(g_isGold)
        {
         g_smtSym = FindSymbolExact("XAGUSD");
         if(g_smtSym == "")
            g_smtSym = FindSymbolExact("SILVER");
        }
      else
         if(g_isBTC)
            g_smtSym = FindSymbolExact("ETHUSD");
  }

//+------------------------------------------------------------------+
//| Khoi luong / gia tri tien                                         |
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

double NormalizeLots(double lots)
  {
   double vmin = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
   lots = FloorLots(lots);
   if(lots < vmin)
      lots = vmin;
   return NormalizeDouble(lots, VolDigits());
  }

// Tien lo (tien tai khoan) cua 1 lot khi gia chay nguoc slDist
double LossPerLot(const int dir, const double entry, const double slDist)
  {
   if(slDist <= 0.0 || entry <= 0.0)
      return 0.0;
   double p = 0.0;
   ENUM_ORDER_TYPE t = (dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
   double close = (dir > 0 ? entry - slDist : entry + slDist);
   if(OrderCalcProfit(t, g_sym, 1.0, entry, close, p) && p < 0.0)
      return -p;
   double tv = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tv <= 0.0)
      tv = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_VALUE);
   if(g_tickSize > 0.0 && tv > 0.0)
      return slDist / g_tickSize * tv;
   return 0.0;
  }

double ValuePerPrice()
  {
   double p = (g_tk.bid > 0.0 ? g_tk.bid : SymbolInfoDouble(g_sym, SYMBOL_BID));
   return LossPerLot(1, p, 1.0);
  }

double CommissionPrice()
  {
   if(g_commPerLot <= 0.0)
      return 0.0;
   double v = ValuePerPrice();
   if(v <= 0.0)
      return 0.0;
   return g_commPerLot / v;
  }

double BELock()
  {
   double lock = InpBEMinLockPips * g_pip;
   if(InpBECoverCosts)
     {
      double c = Spread() + CommissionPrice();
      if(c > lock)
         lock = c;
     }
   return lock;
  }

void CalcCommission()
  {
   if(InpCommissionPerLot >= 0.0)
     {
      g_commPerLot = InpCommissionPerLot;
      return;
     }
   datetime to = TimeCurrent();
   datetime from = (datetime)((long)to - 90L * 86400L);
   if(!HistorySelect(from, (datetime)((long)to + 3600)))
      return;
   double comm = 0.0, vol = 0.0;
   int n = HistoryDealsTotal();
   int seen = 0;
   for(int i = n - 1; i >= 0 && seen < 3000; i--)
     {
      ulong t = HistoryDealGetTicket(i);
      if(t == 0)
         continue;
      if(HistoryDealGetString(t, DEAL_SYMBOL) != g_sym)
         continue;
      long tp = HistoryDealGetInteger(t, DEAL_TYPE);
      if(tp != DEAL_TYPE_BUY && tp != DEAL_TYPE_SELL)
         continue;
      seen++;
      comm += MathAbs(HistoryDealGetDouble(t, DEAL_COMMISSION));
      if(HistoryDealGetInteger(t, DEAL_ENTRY) == DEAL_ENTRY_IN)
         vol += HistoryDealGetDouble(t, DEAL_VOLUME);
     }
   if(vol > 0.0)
      g_commPerLot = comm / vol;
  }

//+------------------------------------------------------------------+
//| Ro lenh: luu / doc / tim                                          |
//+------------------------------------------------------------------+
int AddBasket(const SBasket &b)
  {
   int k = ArraySize(g_b);
   ArrayResize(g_b, k + 1);
   g_b[k] = b;
   return k;
  }

void RemoveBasketAt(const int i)
  {
   int n = ArraySize(g_b);
   if(i < 0 || i >= n)
      return;
   for(int k = i; k < n - 1; k++)
      g_b[k] = g_b[k + 1];
   ArrayResize(g_b, n - 1);
  }

int FindBasket(const int id)
  {
   if(id <= 0)
      return -1;
   for(int i = 0; i < ArraySize(g_b); i++)
      if(g_b[i].id == id)
         return i;
   return -1;
  }

bool StrategyActive(const int strat)
  {
   for(int i = 0; i < ArraySize(g_b); i++)
      if(g_b[i].strat == strat)
         return true;
   return false;
  }

bool HasUnprotectedOpposite(const int dir)
  {
   for(int i = 0; i < ArraySize(g_b); i++)
      if(g_b[i].dir == -dir && g_b[i].stage == 0)
         return true;
   return false;
  }

int NextBasketId()
  {
   int seq = (int)GvGet("seq", 0.0) + 1;
   if(seq > 999999)
      seq = 1;
   GvSet("seq", seq);
   return seq;
  }

string BKey(const int id, const string f) { return "b" + IntegerToString(id) + "_" + f; }

void SaveBasketDyn(const int i)
  {
   int id = g_b[i].id;
   GvSet(BKey(id, "mfe"), g_b[i].mfe);
   GvSet(BKey(id, "stg"), g_b[i].stage);
   GvSet(BKey(id, "d1"), g_b[i].done1 ? 1.0 : 0.0);
   GvSet(BKey(id, "d2"), g_b[i].done2 ? 1.0 : 0.0);
   GvSet(BKey(id, "bl"), g_b[i].beLock);
   GvSet(BKey(id, "vh"), g_b[i].vtpHit ? 1.0 : 0.0);
  }

void SaveBasket(const int i)
  {
   int id = g_b[i].id;
   GvSet(BKey(id, "st"), g_b[i].strat);
   GvSet(BKey(id, "d"), g_b[i].dir);
   GvSet(BKey(id, "R"), g_b[i].R);
   GvSet(BKey(id, "e"), g_b[i].entry);
   GvSet(BKey(id, "sl"), g_b[i].sl0);
   GvSet(BKey(id, "t"), (double)(long)g_b[i].openTime);
   GvSet(BKey(id, "n1"), g_b[i].n1);
   GvSet(BKey(id, "n2"), g_b[i].n2);
   GvSet(BKey(id, "n3"), g_b[i].n3);
   GvSet(BKey(id, "lot"), g_b[i].lot);
   GvSet(BKey(id, "lv"), g_b[i].level);
   SaveBasketDyn(i);
  }

void DeleteBasketGV(const int id)
  {
   string f[] = {"st", "d", "R", "e", "sl", "t", "n1", "n2", "n3", "lot", "lv", "mfe", "stg", "d1", "d2", "bl", "vh"};
   for(int k = 0; k < ArraySize(f); k++)
      GvDel(BKey(id, f[k]));
  }

void LoadBaskets()
  {
   ArrayResize(g_b, 0);
   string pre = g_gvp + "b";
   int preLen = StringLen(pre);
   int total = GlobalVariablesTotal();
   int ids[];
   ArrayResize(ids, 0);
   for(int i = 0; i < total; i++)
     {
      string n = GlobalVariableName(i);
      if(StringFind(n, pre) != 0)
         continue;
      int L = StringLen(n);
      if(L <= preLen + 3 || StringSubstr(n, L - 3) != "_st")
         continue;
      int id = (int)StringToInteger(StringSubstr(n, preLen, L - preLen - 3));
      if(id <= 0)
         continue;
      int k = ArraySize(ids);
      ArrayResize(ids, k + 1);
      ids[k] = id;
     }
   for(int k = 0; k < ArraySize(ids); k++)
     {
      int id = ids[k];
      SBasket b;
      ZeroMemory(b);
      b.id       = id;
      b.strat    = (int)GvGet(BKey(id, "st"), STRAT_SHOT);
      b.dir      = (int)GvGet(BKey(id, "d"), 1);
      b.R        = GvGet(BKey(id, "R"), 0.0);
      b.entry    = GvGet(BKey(id, "e"), 0.0);
      b.sl0      = GvGet(BKey(id, "sl"), 0.0);
      b.openTime = (datetime)(long)GvGet(BKey(id, "t"), (double)(long)TimeCurrent());
      b.n1       = (int)GvGet(BKey(id, "n1"), 0);
      b.n2       = (int)GvGet(BKey(id, "n2"), 0);
      b.n3       = (int)GvGet(BKey(id, "n3"), 1);
      b.lot      = GvGet(BKey(id, "lot"), 0.0);
      b.level    = GvGet(BKey(id, "lv"), 0.0);
      b.mfe      = GvGet(BKey(id, "mfe"), 0.0);
      b.stage    = (int)GvGet(BKey(id, "stg"), 0);
      b.done1    = (GvGet(BKey(id, "d1"), 0) > 0.5);
      b.done2    = (GvGet(BKey(id, "d2"), 0) > 0.5);
      b.beLock   = GvGet(BKey(id, "bl"), 0.0);
      b.vtpHit   = (GvGet(BKey(id, "vh"), 0) > 0.5);
      b.vtpOn    = (InpVTPOn && b.mfe >= VTPStart());
      b.createdMs = NowMs();
      if(b.R <= 0.0 || b.entry <= 0.0)
        {
         DeleteBasketGV(id);
         continue;
        }
      AddBasket(b);
     }
  }

//--- comment lenh: "XSB|H|123|2|1" = chien luoc | id ro | so thu tu | loai TP
bool ParseComment(const string c, int &strat, int &id, int &kind)
  {
   string p[];
   int n = StringSplit(c, '|', p);
   if(n < 5 || p[0] != "XSB")
      return false;
   strat = StratFromLetter(p[1]);
   id    = (int)StringToInteger(p[2]);
   kind  = (int)StringToInteger(p[4]);
   return (id > 0 && strat > 0);
  }

void MapPos(const ulong posId, const int id, const int kind)
  {
   if(posId == 0)
      return;
   GvSet("p" + IntegerToString((long)posId), (double)id * 10.0 + kind);
  }

int MapLookup(const long posId, int &kind)
  {
   kind = 0;
   double v = GvGet("p" + IntegerToString(posId), 0.0);
   if(v <= 0.0)
      return 0;
   int id = (int)MathFloor(v / 10.0 + 1e-9);
   kind = (int)MathRound(v - id * 10.0);
   return id;
  }

// lenh dang duoc chon (PositionGetTicket / PositionSelectByTicket)
int PosBasket(int &kind)
  {
   int strat = 0, id = 0;
   kind = 0;
   if(ParseComment(PositionGetString(POSITION_COMMENT), strat, id, kind))
      return id;
   return MapLookup(PositionGetInteger(POSITION_IDENTIFIER), kind);
  }

void LegSplit(const int n, int &k1, int &k2, int &k3)
  {
   if(n <= 1)
     {
      k1 = 0;
      k2 = 1;
      k3 = 0;
      return;
     }
   k3 = (int)MathMax(1.0, MathRound(n * 0.2));
   k1 = (int)MathMax(1.0, MathRound(n * 0.4));
   k2 = n - k1 - k3;
   if(k2 < 0)
     {
      k2 = 0;
      k1 = n - k3;
     }
  }

int MaxKind(const SBasket &b)
  {
   if(b.n3 > 0)
      return KIND_TP3;
   if(b.n2 > 0)
      return KIND_TP2;
   return KIND_TP1;
  }

//+------------------------------------------------------------------+
//| Gui lenh (tu thu FOK/IOC/RETURN), xu ly loi                       |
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
     {
      arr[n] = v;
      n++;
     }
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

void TradeBackoff(const uint rc)
  {
   ulong wait = 1000;
   switch(rc)
     {
      case TRADE_RETCODE_TOO_MANY_REQUESTS:
      case TRADE_RETCODE_CONNECTION:
      case TRADE_RETCODE_TIMEOUT:
      case TRADE_RETCODE_LOCKED:
         wait = 3000;
         break;
      case TRADE_RETCODE_MARKET_CLOSED:
      case TRADE_RETCODE_TRADE_DISABLED:
      case TRADE_RETCODE_NO_MONEY:
         wait = 60000;
         break;
      case TRADE_RETCODE_SERVER_DISABLES_AT:
      case TRADE_RETCODE_CLIENT_DISABLES_AT:
         wait = 10000;
         break;
      default:
         wait = 1000;
     }
   g_nextTradeMs = NowMs() + wait;
  }

bool MarketOpen(const int dir, const double lots, const double sl, const double tp, const string comment, ulong &posId, double &fillPrice)
  {
   posId = 0;
   fillPrice = 0.0;
   SymbolInfoTick(g_sym, g_tk);
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action    = TRADE_ACTION_DEAL;
   req.symbol    = g_sym;
   req.volume    = lots;
   req.type      = (dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
   req.price     = (dir > 0 ? g_tk.ask : g_tk.bid);
   req.deviation = SlippagePoints();
   req.magic     = InpMagic;
   req.comment   = comment;
   req.type_time = ORDER_TIME_GTC;
   if(!InpStopsAfterOpen)
     {
      req.sl = sl;
      req.tp = tp;
     }
   bool ok = SendDeal(req, res);
   if(!ok && res.retcode == TRADE_RETCODE_INVALID_STOPS && !InpStopsAfterOpen)
     {
      // mot so san ECN tu choi SL/TP luc mo: mo tran roi dat sau (ManageLeg)
      req.sl = 0.0;
      req.tp = 0.0;
      ok = SendDeal(req, res);
     }
   if(!ok)
     {
      PrintFormat("[XSB] Mo lenh that bai: retcode=%u (%s) lot=%.2f", res.retcode, res.comment, lots);
      TradeBackoff(res.retcode);
      return false;
     }
   posId = res.order;
   fillPrice = (res.price > 0.0 ? res.price : req.price);
   if(res.deal > 0 && HistoryDealSelect(res.deal))
     {
      long pid = HistoryDealGetInteger(res.deal, DEAL_POSITION_ID);
      if(pid > 0)
         posId = (ulong)pid;
      double dp = HistoryDealGetDouble(res.deal, DEAL_PRICE);
      if(dp > 0.0)
         fillPrice = dp;
     }
   return true;
  }

bool ModifyPos(const ulong ticket, const double sl, const double tp)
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
   if(res.retcode == TRADE_RETCODE_TOO_MANY_REQUESTS || res.retcode == TRADE_RETCODE_CONNECTION ||
      res.retcode == TRADE_RETCODE_TIMEOUT || res.retcode == TRADE_RETCODE_MARKET_CLOSED)
      TradeBackoff(res.retcode);
   return false;
  }

bool ClosePos(const ulong ticket, const int dir, const double vol, const string why)
  {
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
   req.deviation = SlippagePoints();
   req.magic     = InpMagic;
   req.comment   = "XSB close " + why;
   bool ok = SendDeal(req, res);
   if(!ok)
     {
      PrintFormat("[XSB] Dong lenh #%I64u that bai: retcode=%u (%s)", ticket, res.retcode, res.comment);
      TradeBackoff(res.retcode);
     }
   return ok;
  }

// Gioi han 1 lan sua/dong moi giay cho moi lenh (khong spam may chu)
bool CanTryModify(const ulong t)
  {
   ulong now = NowMs();
   int n = ArraySize(g_mod);
   for(int i = 0; i < n; i++)
     {
      if(g_mod[i].ticket != t)
         continue;
      if(now < g_mod[i].ms)
         return false;
      g_mod[i].ms = now + 1000;
      return true;
     }
   if(n >= 300)
     {
      ArrayResize(g_mod, 0);
      n = 0;
     }
   ArrayResize(g_mod, n + 1);
   g_mod[n].ticket = t;
   g_mod[n].ms = now + 1000;
   return true;
  }

int CountOwn()
  {
   int c = 0;
   for(int p = PositionsTotal() - 1; p >= 0; p--)
     {
      ulong t = PositionGetTicket(p);
      if(t == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) == g_sym && (ulong)PositionGetInteger(POSITION_MAGIC) == InpMagic)
         c++;
     }
   return c;
  }

void CloseAllOwn(const string why)
  {
   for(int p = PositionsTotal() - 1; p >= 0; p--)
     {
      ulong t = PositionGetTicket(p);
      if(t == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != g_sym || (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagic)
         continue;
      int dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1);
      double vol = PositionGetDouble(POSITION_VOLUME);
      if(CanTryModify(t))
         ClosePos(t, dir, vol, why);
     }
  }

//+------------------------------------------------------------------+
//| Thong bao / CSV                                                  |
//+------------------------------------------------------------------+
void Notify(const string msg, const color clr)
  {
   Print("[XSB] ", msg);
   if(!InpPopups || !g_draw)
      return;
   g_popText = msg;
   g_popClr = clr;
   g_popUntilMs = GetTickCount64() + 6000;
  }

void Sound(const string file)
  {
   if(InpSounds && !g_tester)
      PlaySound(file);
  }

void CsvWrite(const string ev, const int strat, const int id, const ulong ticket, const int dir,
              const double lots, const double price, const double sl, const double tp, const double profit, const string note)
  {
   if(!InpWriteCSV || MQLInfoInteger(MQL_OPTIMIZATION))
      return;
   string symSafe = g_sym;
   StringReplace(symSafe, "/", "_");
   StringReplace(symSafe, "\\", "_");
   string fn = "XauShotBasket_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "_" + symSafe + ".csv";
   int h = FileOpen(fn, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ, ',');
   if(h == INVALID_HANDLE)
      return;
   bool empty = (FileSize(h) == 0);
   FileSeek(h, 0, SEEK_END);
   if(empty)
      FileWrite(h, "time", "event", "strategy", "basket", "ticket", "type", "lots", "price", "sl", "tp", "profit", "note");
   FileWrite(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS), ev, (strat > 0 ? StratName(strat) : ""), id,
             (long)ticket, (dir > 0 ? "buy" : (dir < 0 ? "sell" : "")), DoubleToString(lots, 2),
             (price > 0.0 ? Px(price) : ""), (sl > 0.0 ? Px(sl) : ""), (tp > 0.0 ? Px(tp) : ""),
             DoubleToString(profit, 2), note);
   FileClose(h);
  }

//+------------------------------------------------------------------+
//| Bo loc tin tuc (lich kinh te MQL5, chi chay live)                 |
//+------------------------------------------------------------------+
void LoadNews()
  {
   if(g_tester)
      return;
   datetime now = TimeTradeServer();
   if(g_newsLoaded != 0 && (long)now - (long)g_newsLoaded < 1800)
      return;
   g_newsLoaded = now;
   ArrayResize(g_newsTimes, 0);
   MqlCalendarValue vals[];
   if(!CalendarValueHistory(vals, (datetime)((long)now - 6 * 3600), (datetime)((long)now + 36 * 3600), NULL, "USD"))
      return;
   int n = ArraySize(vals);
   for(int i = 0; i < n; i++)
     {
      MqlCalendarEvent ev;
      if(!CalendarEventById(vals[i].event_id, ev))
         continue;
      if(ev.importance != CALENDAR_IMPORTANCE_HIGH)
         continue;
      int k = ArraySize(g_newsTimes);
      ArrayResize(g_newsTimes, k + 1);
      g_newsTimes[k] = vals[i].time;
     }
  }

bool NewsBlocked(string &why)
  {
   why = "";
   if(!EffNews() || g_tester)
      return false;
   LoadNews();
   long now = (long)TimeTradeServer();
   for(int i = 0; i < ArraySize(g_newsTimes); i++)
     {
      long t = (long)g_newsTimes[i];
      if(now >= t - InpNewsBeforeMin * 60 && now <= t + InpNewsAfterMin * 60)
        {
         why = "TIN MANH USD luc " + TimeToString(g_newsTimes[i], TIME_MINUTES);
         return true;
        }
     }
   return false;
  }

//+------------------------------------------------------------------+
//| Boi canh thi truong                                              |
//+------------------------------------------------------------------+
double Buf(const int h, const int shift)
  {
   if(h == INVALID_HANDLE)
      return EMPTY_VALUE;
   double a[1];
   if(CopyBuffer(h, 0, shift, 1, a) != 1)
      return EMPTY_VALUE;
   return a[0];
  }

int TrendDir(const int hf, const int hs, const ENUM_TIMEFRAMES tf)
  {
   double f = Buf(hf, 1);
   double s = Buf(hs, 1);
   double c = iClose(g_sym, tf, 1);
   if(f == EMPTY_VALUE || s == EMPTY_VALUE || c <= 0.0)
      return 0;
   if(f > s && c > s)
      return 1;
   if(f < s && c < s)
      return -1;
   return 0;
  }

void ComputeSessionTimes()
  {
   datetime gmtNow = ServerToGMT(TimeCurrent());
   long gDay = (long)gmtNow - ((long)gmtNow % 86400);
   long aStart = gDay + InpAsiaStartGMT * 3600;
   if(InpAsiaEndGMT <= InpAsiaStartGMT)
      aStart -= 86400;
   g_ctx.asiaStart  = GMTToServer((datetime)aStart);
   g_ctx.asiaEnd    = GMTToServer((datetime)(gDay + InpAsiaEndGMT * 3600));
   int uk = (IsUKDST(gmtNow) ? 3600 : 0);
   int ny = (IsUSDST(gmtNow) ? 4 * 3600 : 5 * 3600);
   g_ctx.londonOpen = GMTToServer((datetime)(gDay + 8 * 3600 - uk));
   g_ctx.nyOpenTime = GMTToServer((datetime)(gDay + InpNYOpenHourNY * 3600 + InpNYOpenMinuteNY * 60 + ny));
   g_ctx.fixAM      = GMTToServer((datetime)(gDay + 10 * 3600 + 30 * 60 - uk));
   g_ctx.fixPM      = GMTToServer((datetime)(gDay + 15 * 3600 - uk));
  }

void ComputeDaily()
  {
   g_ctx.pdh = iHigh(g_sym, PERIOD_D1, 1);
   g_ctx.pdl = iLow(g_sym, PERIOD_D1, 1);
   g_ctx.pwh = iHigh(g_sym, PERIOD_W1, 1);
   g_ctx.pwl = iLow(g_sym, PERIOD_W1, 1);
   g_ctx.dayOpen = iOpen(g_sym, PERIOD_D1, 0);
   double sum = 0.0;
   int cnt = 0;
   for(int k = 1; k <= InpADRDays; k++)
     {
      double h = iHigh(g_sym, PERIOD_D1, k);
      double l = iLow(g_sym, PERIOD_D1, k);
      if(h > 0.0 && l > 0.0 && h >= l)
        {
         sum += h - l;
         cnt++;
        }
     }
   g_ctx.adr = (cnt > 0 ? sum / cnt : 0.0);
   double th = iHigh(g_sym, PERIOD_D1, 0);
   double tl = iLow(g_sym, PERIOD_D1, 0);
   g_ctx.adrPct = (g_ctx.adr > 0.0 && th >= tl ? (th - tl) / g_ctx.adr * 100.0 : 0.0);
   double px = g_tk.bid;
   g_ctx.dayDir = (px > g_ctx.dayOpen ? 1 : (px < g_ctx.dayOpen ? -1 : 0));
  }

// 0 trong vung | 1 pha dinh giu | 2 pha day giu | 3 quet dinh quay lai | 4 quet day quay lai | 5 dang hinh thanh | 7 quet 2 dau
void ComputeAsia()
  {
   g_ctx.asiaReady = false;
   g_ctx.asiaCode = 5;
   g_ctx.asiaState = 0;
   datetime now = TimeCurrent();
   if(now < g_ctx.asiaStart)
      return;
   MqlRates a[];
   datetime to = (now < g_ctx.asiaEnd ? now : (datetime)((long)g_ctx.asiaEnd - 1));
   int got = CopyRates(g_sym, PERIOD_M5, g_ctx.asiaStart, to, a);
   if(got <= 0)
      return;
   double hi = a[0].high, lo = a[0].low;
   for(int k = 1; k < got; k++)
     {
      if(a[k].high > hi)
         hi = a[k].high;
      if(a[k].low < lo)
         lo = a[k].low;
     }
   g_ctx.asiaH = hi;
   g_ctx.asiaL = lo;
   if(now < g_ctx.asiaEnd)
      return;
   g_ctx.asiaReady = true;
   MqlRates b[];
   int gb = CopyRates(g_sym, PERIOD_M5, g_ctx.asiaEnd, now, b);
   bool brokeH = false, brokeL = false;
   for(int k = 0; k < gb; k++)
     {
      if(b[k].high > hi)
         brokeH = true;
      if(b[k].low < lo)
         brokeL = true;
     }
   double c = (ArraySize(g_r) > 1 ? g_r[1].close : g_tk.bid);
   if(c < lo)
     {
      g_ctx.asiaCode = 2;
      g_ctx.asiaState = -1;
     }
   else
      if(c > hi)
        {
         g_ctx.asiaCode = 1;
         g_ctx.asiaState = 1;
        }
      else
         if(brokeL && !brokeH)
           {
            g_ctx.asiaCode = 4;
            g_ctx.asiaState = 1;
           }
         else
            if(brokeH && !brokeL)
              {
               g_ctx.asiaCode = 3;
               g_ctx.asiaState = -1;
              }
            else
               if(brokeH && brokeL)
                 {
                  g_ctx.asiaCode = 7;
                  g_ctx.asiaState = 0;
                 }
               else
                 {
                  g_ctx.asiaCode = 0;
                  g_ctx.asiaState = 0;
                 }
  }

void ComputeNY()
  {
   g_ctx.nyReady = false;
   g_ctx.nySide = 0;
   if(TimeCurrent() < g_ctx.nyOpenTime)
      return;
   int sh = iBarShift(g_sym, PERIOD_M5, g_ctx.nyOpenTime, false);
   if(sh < 0)
      return;
   double o = iOpen(g_sym, PERIOD_M5, sh);
   if(o <= 0.0)
      return;
   g_ctx.nyOpen = o;
   g_ctx.nyReady = true;
   double c = g_tk.bid;
   double tol = 0.1 * g_ctx.atr;
   g_ctx.nySide = (c > o + tol ? 1 : (c < o - tol ? -1 : 0));
  }

double PctChangeDay(const string s)
  {
   double o = iOpen(s, PERIOD_D1, 0);
   double c = iClose(s, PERIOD_M1, 0);
   if(o <= 0.0 || c <= 0.0)
      return EMPTY_VALUE;
   return MathLog(c / o) * 100.0;
  }

void ComputeDXY()
  {
   g_ctx.dxyOk = false;
   g_ctx.dxyDir = 0;
   g_ctx.dxyChg = 0.0;
   if(!InpUseIntermarket)
      return;
   if(g_dxySym != "")
     {
      double v = PctChangeDay(g_dxySym);
      if(v == EMPTY_VALUE)
         return;
      g_ctx.dxyChg = v;
     }
   else
      if(g_dxySynth)
        {
         double sum = 0.0;
         bool any = false;
         for(int k = 0; k < 6; k++)
           {
            if(g_fx[k] == "")
               continue;
            double v = PctChangeDay(g_fx[k]);
            if(v == EMPTY_VALUE)
               continue;
            sum += g_fxW[k] * v;
            any = true;
           }
         if(!any)
            return;
         g_ctx.dxyChg = sum;
        }
      else
         return;
   g_ctx.dxyOk = true;
   g_ctx.dxyDir = (g_ctx.dxyChg > InpDXYNeutralPct ? 1 : (g_ctx.dxyChg < -InpDXYNeutralPct ? -1 : 0));
  }

// SMT: vang tao day/dinh moi nhung bac thi khong (va nguoc lai) tren M15
void ComputeSMT()
  {
   g_ctx.smtOk = false;
   g_ctx.smt = 0;
   if(g_smtSym == "")
      return;
   MqlRates g[], s[];
   ArraySetAsSeries(g, true);
   ArraySetAsSeries(s, true);
   if(CopyRates(g_sym, PERIOD_M15, 1, 24, g) < 24)
      return;
   if(CopyRates(g_smtSym, PERIOD_M15, 1, 24, s) < 24)
      return;
   double gRL = g[0].low, gRH = g[0].high, sRL = s[0].low, sRH = s[0].high;
   for(int k = 1; k < 3; k++)
     {
      gRL = MathMin(gRL, g[k].low);
      gRH = MathMax(gRH, g[k].high);
      sRL = MathMin(sRL, s[k].low);
      sRH = MathMax(sRH, s[k].high);
     }
   double gPL = g[3].low, gPH = g[3].high, sPL = s[3].low, sPH = s[3].high;
   for(int k = 4; k < 24; k++)
     {
      gPL = MathMin(gPL, g[k].low);
      gPH = MathMax(gPH, g[k].high);
      sPL = MathMin(sPL, s[k].low);
      sPH = MathMax(sPH, s[k].high);
     }
   bool bull = (gRL < gPL && sRL > sPL);
   bool bear = (gRH > gPH && sRH < sPH);
   g_ctx.smtOk = true;
   g_ctx.smt = (bull && !bear ? 1 : (bear && !bull ? -1 : 0));
  }

// Diem hop luu 0-100 cho mot chieu (thay cho "NEURAL AI" cua EA goc)
int ScoreFor(const int d)
  {
   int s = 0;
   if(g_ctx.trH4 == d)
      s += 15;
   if(g_ctx.trH1 == d)
      s += 20;
   if(g_ctx.trM15 == d)
      s += 15;
   if(g_ctx.asiaState == d)
      s += 15;
   if(g_ctx.nySide == d)
      s += 10;
   if(g_ctx.dxyOk)
     {
      if(g_ctx.dxyDir == -d)
         s += 10;
      else
         if(g_ctx.dxyDir == 0)
            s += 5;
     }
   else
      s += 5;
   if(g_ctx.smt == d)
      s += 5;
   if(g_ctx.adr > 0.0 && g_ctx.adrPct < 100.0)
      s += 10;
   return s;
  }

void UpdateContext()
  {
   g_lastCtxTryMs = NowMs();
   ArraySetAsSeries(g_r, true);
   int got = CopyRates(g_sym, PERIOD_M5, 0, 160, g_r);
   if(got < 60)
     {
      g_ctx.ok = false;
      return;
     }
   double atrs[];
   ArraySetAsSeries(atrs, true);
   int na = CopyBuffer(hATR5, 0, 1, 50, atrs);
   if(na < 20)
     {
      g_ctx.ok = false;
      return;
     }
   g_ctx.atr = atrs[0];
   double s = 0.0;
   for(int k = 0; k < na; k++)
      s += atrs[k];
   g_ctx.atrAvg = s / na;
   double ratio = (g_ctx.atrAvg > 0.0 ? g_ctx.atr / g_ctx.atrAvg : 1.0);
   g_ctx.volState = (ratio < 0.7 ? -1 : (ratio > 1.4 ? 1 : 0));
   g_ctx.e20 = Buf(hE20, 1);
   g_ctx.e50 = Buf(hE50, 1);
   if(g_ctx.e20 == EMPTY_VALUE || g_ctx.e50 == EMPTY_VALUE || g_ctx.atr <= 0.0)
     {
      g_ctx.ok = false;
      return;
     }
   g_ctx.trM15 = TrendDir(hF15, hS15, PERIOD_M15);
   g_ctx.trH1  = TrendDir(hFH1, hSH1, PERIOD_H1);
   g_ctx.trH4  = TrendDir(hFH4, hSH4, PERIOD_H4);
   ComputeSessionTimes();
   ComputeDaily();
   ComputeAsia();
   ComputeNY();
   ComputeDXY();
   ComputeSMT();
   g_ctx.scoreBuy  = ScoreFor(1);
   g_ctx.scoreSell = ScoreFor(-1);
   g_ctx.ok = true;
  }

void LightContext()
  {
   if(!g_ctx.ok || g_tk.bid <= 0.0)
      return;
   ComputeDaily();
   ComputeNY();
   ComputeDXY();
   g_ctx.scoreBuy  = ScoreFor(1);
   g_ctx.scoreSell = ScoreFor(-1);
  }

string SessionName()
  {
   datetime now = TimeCurrent();
   int h = GMTHour();
   if(h >= 21)
      return "DONG CUA";
   if(now >= g_ctx.nyOpenTime)
      return "NEW YORK";
   if(now >= g_ctx.londonOpen)
      return "LONDON";
   return "ASIA";
  }

string AsiaText()
  {
   switch(g_ctx.asiaCode)
     {
      case 0:
         return "Gia trong vung ASIA";
      case 1:
         return "Pha dinh ASIA va giu";
      case 2:
         return "Pha day ASIA va giu";
      case 3:
         return "Quet dinh ASIA roi quay lai";
      case 4:
         return "Quet day ASIA roi quay lai";
      case 7:
         return "Quet ca 2 dau ASIA";
     }
   return "Phien ASIA dang hinh thanh";
  }

//+------------------------------------------------------------------+
//| Vung gia bi chan / moc da dung                                    |
//+------------------------------------------------------------------+
void AddZone(SZone &arr[], const int dir, const double price, const datetime until)
  {
   int k = ArraySize(arr);
   ArrayResize(arr, k + 1);
   arr[k].dir = dir;
   arr[k].price = price;
   arr[k].until = until;
  }

void PurgeZones(SZone &arr[])
  {
   datetime now = TimeCurrent();
   int n = ArraySize(arr);
   int w = 0;
   for(int k = 0; k < n; k++)
     {
      if(arr[k].until <= now)
         continue;
      if(w != k)
         arr[w] = arr[k];
      w++;
     }
   ArrayResize(arr, w);
  }

bool InZone(const SZone &arr[], const int dir, const double price, const double tol)
  {
   datetime now = TimeCurrent();
   for(int k = 0; k < ArraySize(arr); k++)
      if(arr[k].dir == dir && now < arr[k].until && MathAbs(price - arr[k].price) <= tol)
         return true;
   return false;
  }

double UsedTol() { return MathMax(0.3 * g_ctx.atr, 5.0 * g_pip); }

//+------------------------------------------------------------------+
//| Cong kiem tra chung truoc khi vao lenh                            |
//+------------------------------------------------------------------+
bool CommonGate(const int strat, const int dir, string &why)
  {
   why = "";
   if(g_totalStop)
     {
      why = "Dung han: cham lo tong";
      return false;
     }
   if(g_dayStop)
     {
      why = "Nghi den mai: " + g_stopReason;
      return false;
     }
   if(g_paused)
     {
      why = "Dang tam dung";
      return false;
     }
   if(!g_tester)
     {
      if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED))
        {
         why = "Chua bat Algo Trading";
         return false;
        }
      if(!TerminalInfoInteger(TERMINAL_CONNECTED))
        {
         why = "Mat ket noi may chu";
         return false;
        }
     }
   long tm = SymbolInfoInteger(g_sym, SYMBOL_TRADE_MODE);
   if(tm == SYMBOL_TRADE_MODE_DISABLED || tm == SYMBOL_TRADE_MODE_CLOSEONLY)
     {
      why = "San khoa giao dich ma nay";
      return false;
     }
   if((dir > 0 && tm == SYMBOL_TRADE_MODE_SHORTONLY) || (dir < 0 && tm == SYMBOL_TRADE_MODE_LONGONLY))
     {
      why = "San chi cho 1 chieu";
      return false;
     }
   if(NowMs() < g_nextTradeMs)
     {
      why = "Cho san (loi tam thoi)";
      return false;
     }
   if(!g_ctx.ok)
     {
      why = "Dang tai du lieu";
      return false;
     }
   if(g_isBTC && strat == STRAT_SNIPER)
     {
      if(InpSniperBTCBlock && InpSniperBTCBlockFrom != InpSniperBTCBlockTo &&
         HourInRange(GMTHour(), InpSniperBTCBlockFrom, InpSniperBTCBlockTo))
        {
         why = "BTC: dang trong gio chan";
         return false;
        }
     }
   else
      if(!InSession())
        {
         why = "Ngoai gio: chi vao lenh trong khung GIO";
         return false;
        }
   if(strat == STRAT_SHOT && InpBlockNYAfternoon && InpShotBlockFromGMT != InpShotBlockToGMT &&
      HourInRange(GMTHour(), InpShotBlockFromGMT, InpShotBlockToGMT))
     {
      why = "Chan chieu New York";
      return false;
     }
   if(Spread() > MaxSpreadPrice())
     {
      why = StringFormat("Spread cao %.1f pip", Spread() / g_pip);
      return false;
     }
   string nw = "";
   if(NewsBlocked(nw))
     {
      why = nw;
      return false;
     }
   if(InpADRBrake && strat != STRAT_SWING && g_ctx.adrPct >= InpADRBrakePct && g_ctx.dayDir == dir)
     {
      why = StringFormat("Phanh ADR %.0f%%", g_ctx.adrPct);
      return false;
     }
   if(g_netting && ArraySize(g_b) > 0)
     {
      why = "Netting: chi 1 ro moi luc";
      return false;
     }
   if(HasUnprotectedOpposite(dir))
     {
      why = "Co ro nguoc chieu chua bao ve";
      return false;
     }
   if(InpMaxLossBasketsDay > 0 && g_lossToday >= InpMaxLossBasketsDay)
     {
      why = StringFormat("Da thua %d ro hom nay: nghi den mai", g_lossToday);
      return false;
     }
   if(InpMaxLossPerStratDay > 0 && strat >= STRAT_SNIPER && strat <= STRAT_SWING &&
      g_lossStrat[strat] >= InpMaxLossPerStratDay)
     {
      why = StringFormat("%s thua %d ro hom nay: nghi den mai", StratName(strat), g_lossStrat[strat]);
      return false;
     }
   if(InpMaxATRRatio > 0.0 && g_ctx.atrAvg > 0.0 && g_ctx.atr > InpMaxATRRatio * g_ctx.atrAvg)
     {
      why = StringFormat("Bien dong giat: ATR = %.1f lan TB", g_ctx.atr / g_ctx.atrAvg);
      return false;
     }
   return true;
  }

void SetStatus(const int strat, const string s)
  {
   if(strat == STRAT_SNIPER)
      g_stSn = s;
   else
      if(strat == STRAT_SHOT)
         g_stSh = s;
      else
         g_stSw = s;
  }

double OpenRisk(const int strat)
  {
   double risk = 0.0;
   for(int p = PositionsTotal() - 1; p >= 0; p--)
     {
      ulong t = PositionGetTicket(p);
      if(t == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != g_sym || (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagic)
         continue;
      int kind = 0;
      int bi = FindBasket(PosBasket(kind));
      if(bi < 0 || (strat > 0 && g_b[bi].strat != strat))
         continue;
      int dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1);
      double open = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl   = PositionGetDouble(POSITION_SL);
      double vol  = PositionGetDouble(POSITION_VOLUME);
      double dist = (sl <= 0.0 ? g_b[bi].R : (dir > 0 ? open - sl : sl - open));
      if(dist <= 0.0)
         continue;
      risk += LossPerLot(dir, open, dist) * vol;
     }
   return risk;
  }

//+------------------------------------------------------------------+
//| MO RO LENH                                                        |
//+------------------------------------------------------------------+
bool OpenBasket(const int strat, const int dir, double sl, const double level)
  {
   SymbolInfoTick(g_sym, g_tk);
   double px = (dir > 0 ? g_tk.ask : g_tk.bid);
   if(px <= 0.0)
      return false;
   double minD = StopsDist() + Spread() + g_tickSize;
   if(dir > 0 && sl > px - minD)
      sl = px - minD;
   if(dir < 0 && sl < px + minD)
      sl = px + minD;
   sl = NormPrice(sl);
   double R = MathAbs(px - sl);
   if(R <= g_tickSize)
      return false;
   //--- bo loc chi phi
   double cost = Spread() + CommissionPrice();
   if(InpCostFilter && cost > InpCostMaxPct / 100.0 * InpTP1R * R)
     {
      SetStatus(strat, StringFormat("Bo: chi phi %.2f > %.0f%% TP1", cost, InpCostMaxPct));
      return false;
     }
   //--- khoi luong
   double lossLot = LossPerLot(dir, px, R);
   if(lossLot <= 0.0)
     {
      SetStatus(strat, "Khong tinh duoc gia tri lot");
      return false;
     }
   double vmin = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
   int nReq = (strat == STRAT_SWING ? InpTradesSwing : InpTradesShot);
   nReq = IMax(1, IMin(10, nReq));
   int n = nReq;
   double lot = 0.0;
   if(strat == STRAT_SWING && !InpSwingFullTrades)
     {
      lot = NormalizeLots(InpSwingLotEach);
      double money = RiskBase() * EffSwingRisk() / 100.0;
      int fit = (int)MathFloor(money / (lossLot * lot) + 1e-9);
      n = IMin(nReq, fit);
      if(n < 1)
        {
         if(!InpAllowMinLot)
           {
            SetStatus(strat, "Rui ro khong du cho 1 lenh");
            return false;
           }
         n = 1;
         lot = NormalizeLots(vmin);
        }
     }
   else
     {
      double pct = (strat == STRAT_SWING ? EffSwingRisk() : EffRisk());
      if(pct <= 0.0)
         lot = NormalizeLots(InpFixedLot);
      else
        {
         double money = RiskBase() * pct / 100.0;
         double total = money / lossLot;
         lot = FloorLots(total / nReq);
         if(lot < vmin - 1e-12)
           {
            int fit = (int)MathFloor(total / vmin + 1e-9);
            if(fit >= 1)
              {
               n = IMin(nReq, fit);
               lot = NormalizeLots(vmin);
              }
            else
               if(InpAllowMinLot)
                 {
                  n = 1;
                  lot = NormalizeLots(vmin);
                 }
               else
                 {
                  SetStatus(strat, "Rui ro khong du lot toi thieu");
                  return false;
                 }
           }
        }
     }
   if(lot <= 0.0)
      return false;
   //--- tran rui ro mo SWING
   if(strat == STRAT_SWING && InpSwingMaxOpenRiskPct > 0.0)
     {
      double cap = RiskBase() * InpSwingMaxOpenRiskPct / 100.0;
      if(OpenRisk(STRAT_SWING) + lossLot * lot * n > cap)
        {
         SetStatus(strat, "Da cham tran rui ro mo SWING");
         return false;
        }
     }
   //--- tran TONG rui ro mo (moi chien luoc cong lai) - chi chan khi da co ro khac dang rui ro
   if(InpMaxTotalOpenRiskPct > 0.0)
     {
      double other = OpenRisk(0);
      double cap = RiskBase() * InpMaxTotalOpenRiskPct / 100.0;
      if(other > 0.0 && other + lossLot * lot * n > cap)
        {
         SetStatus(strat, StringFormat("Cham tran tong rui ro mo %.1f%%", InpMaxTotalOpenRiskPct));
         return false;
        }
     }
   //--- ky quy
   double margin = 0.0;
   ENUM_ORDER_TYPE ot = (dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
   if(OrderCalcMargin(ot, g_sym, lot * n, px, margin) && margin > AccountInfoDouble(ACCOUNT_MARGIN_FREE) * 0.95)
     {
      SetStatus(strat, "Khong du ky quy");
      return false;
     }
   //--- tao ro
   int k1 = 0, k2 = 0, k3 = 0;
   LegSplit(n, k1, k2, k3);
   SBasket b;
   ZeroMemory(b);
   b.id        = NextBasketId();
   b.strat     = strat;
   b.dir       = dir;
   b.R         = R;
   b.entry     = px;
   b.sl0       = sl;
   b.openTime  = TimeCurrent();
   b.n1        = k1;
   b.n2        = k2;
   b.n3        = k3;
   b.lot       = lot;
   b.level     = level;
   b.createdMs = NowMs();
   int bi = AddBasket(b);
   SaveBasket(bi);
   string letter = StratLetter(strat);
   double minTP = StopsDist() + g_tickSize;
   int opened = 0;
   double sumPx = 0.0;
   if(g_netting)
     {
      double vol = NormalizeLots(lot * n);
      int mk = MaxKind(g_b[bi]);
      double tp = NormPrice(px + dir * KindMult(mk) * R);
      string cmt = StringFormat("XSB|%s|%d|0|%d", letter, b.id, mk);
      ulong pid = 0;
      double fp = 0.0;
      if(MarketOpen(dir, vol, sl, tp, cmt, pid, fp))
        {
         opened = n;
         sumPx = fp * n;
         MapPos(pid, b.id, mk);
         CsvWrite("OPEN", strat, b.id, pid, dir, vol, fp, sl, tp, 0.0, "netting");
        }
     }
   else
     {
      for(int leg = 0; leg < n; leg++)
        {
         int kind = (leg < k1 ? KIND_TP1 : (leg < k1 + k2 ? KIND_TP2 : KIND_TP3));
         SymbolInfoTick(g_sym, g_tk);
         double p = (dir > 0 ? g_tk.ask : g_tk.bid);
         double dist = MathMax(KindMult(kind) * R, minTP);
         double tp = NormPrice(p + dir * dist);
         string cmt = StringFormat("XSB|%s|%d|%d|%d", letter, b.id, leg + 1, kind);
         ulong pid = 0;
         double fp = 0.0;
         if(!MarketOpen(dir, lot, sl, tp, cmt, pid, fp))
            break;
         opened++;
         sumPx += fp;
         MapPos(pid, b.id, kind);
         CsvWrite("OPEN", strat, b.id, pid, dir, lot, fp, sl, tp, 0.0, "TP" + IntegerToString(kind));
        }
     }
   if(opened == 0)
     {
      DeleteBasketGV(b.id);
      RemoveBasketAt(bi);
      SetStatus(strat, "San tu choi lenh, se thu lai");
      return false;
     }
   g_b[bi].entry = sumPx / opened;
   if(!g_netting && opened < n)
     {
      g_b[bi].n1 = IMin(k1, opened);
      g_b[bi].n2 = IMin(k2, IMax(0, opened - k1));
      g_b[bi].n3 = IMax(0, opened - k1 - k2);
     }
   SaveBasket(bi);
   g_statsDirty = true;
   string msg = StringFormat("%s %s x%d lot %.2f @ %s | SL %s | TP %.1fR/%.1fR/%.1fR",
                             StratName(strat), DirName(dir), opened, lot, Px(g_b[bi].entry), Px(sl),
                             InpTP1R, InpTP2R, InpTP3R);
   Notify(msg, dir > 0 ? C_GREEN : C_RED);
   Sound("ok.wav");
   if(g_draw && InpTradeArrows)
      DrawEntryArrow(g_b[bi]);
   SetStatus(strat, "Vao lenh " + DirName(dir) + " x" + IntegerToString(opened));
   return true;
  }

//+------------------------------------------------------------------+
//| QUAN LY RO LENH                                                   |
//+------------------------------------------------------------------+
// Muc chot TP ao tinh theo khoang cach tu gia vao (don vi gia)
double VTPLevel(const SBasket &b)
  {
   double lock = (b.beLock > 0.0 ? b.beLock : MathMin(g_beLock, 0.5 * VTPStart()));
   double floorLv = MathMax(lock, CommissionPrice() + g_tickSize);
   return MathMax(b.mfe - VTPTrail(), floorLv);
  }

void UpdateStage(const int i)
  {
   double fav = (g_b[i].dir > 0 ? g_tk.bid - g_b[i].entry : g_b[i].entry - g_tk.ask);
   bool changed = false;
   if(fav > g_b[i].mfe)
     {
      if(fav - g_b[i].mfe >= 0.05 * g_b[i].R)
         changed = true;
      g_b[i].mfe = fav;
     }
   int st = g_b[i].stage;
   double eps = g_tickSize * 0.5;
   if(st < 2 && g_b[i].mfe >= InpTP2R * g_b[i].R - eps)
      st = 2;
   else
      if(st < 1 && g_b[i].mfe >= InpTP1R * g_b[i].R - eps)
         st = 1;
   if(st != g_b[i].stage)
     {
      g_b[i].stage = st;
      changed = true;
      if(g_b[i].beLock <= 0.0)
         g_b[i].beLock = MathMin(g_beLock, 0.5 * InpTP1R * g_b[i].R);
      string what = (st == 1 ? "cham TP1 -> doi SL ve hoa von" : "cham TP2 -> trailing lenh chay");
      Notify(StringFormat("%s %s #%d: %s", StratName(g_b[i].strat), DirName(g_b[i].dir), g_b[i].id, what), C_GOLD);
     }
   //--- TP AO: lai >= X gia thi bat, muc chot = dinh lai - khoang bam (khong bao gio duoi hoa von + phi)
   if(InpVTPOn && !g_b[i].vtpHit)
     {
      double start = VTPStart();
      if(!g_b[i].vtpOn && g_b[i].mfe >= start - eps)
        {
         g_b[i].vtpOn = true;
         changed = true;
         if(g_b[i].beLock <= 0.0)
            g_b[i].beLock = MathMin(MathMin(g_beLock, 0.5 * InpTP1R * g_b[i].R), 0.5 * start);
         Notify(StringFormat("%s %s #%d: lai %s -> BAT TP AO, chot neu lui ve %s", StratName(g_b[i].strat),
                             DirName(g_b[i].dir), g_b[i].id, Px(g_b[i].mfe), Px(g_b[i].entry + g_b[i].dir * VTPLevel(g_b[i]))), C_GOLD);
        }
      if(g_b[i].vtpOn)
        {
         double lvl = VTPLevel(g_b[i]);
         if(fav <= lvl + eps)
           {
            g_b[i].vtpHit = true;
            changed = true;
            Notify(StringFormat("%s %s #%d: CHOT TP AO (dinh lai %s, chot ~%s)", StratName(g_b[i].strat),
                                DirName(g_b[i].dir), g_b[i].id, Px(g_b[i].mfe), Px(fav)), C_GREEN);
           }
        }
     }
   if(changed)
      SaveBasketDyn(i);
  }


double ClampSL(const int dir, double sl, const double oldSL)
  {
   if(sl <= 0.0)
      return oldSL;
   double minD = StopsDist() + g_tickSize;
   if(dir > 0)
     {
      double lim = NormPrice(g_tk.bid - minD);
      if(sl > lim)
         sl = lim;
      if(oldSL > 0.0 && sl < oldSL)
         return oldSL;
     }
   else
     {
      double lim = NormPrice(g_tk.ask + minD);
      if(sl < lim)
         sl = lim;
      if(oldSL > 0.0 && sl > oldSL)
         return oldSL;
     }
   return sl;
  }

bool TpValid(const int dir, const double tp)
  {
   double minD = StopsDist();
   if(dir > 0)
      return (tp > g_tk.bid + minD);
   return (tp < g_tk.ask - minD);
  }

bool FreezeOk(const int dir, const double sl, const double tp)
  {
   double fz = FreezeDist();
   if(fz <= 0.0)
      return true;
   if(dir > 0)
     {
      if(sl > 0.0 && g_tk.bid - sl <= fz)
         return false;
      if(tp > 0.0 && tp - g_tk.bid <= fz)
         return false;
     }
   else
     {
      if(sl > 0.0 && sl - g_tk.ask <= fz)
         return false;
      if(tp > 0.0 && g_tk.ask - tp <= fz)
         return false;
     }
   return true;
  }

// Netting: 1 lenh gop -> chot tung phan khi cham TP1 / TP2
bool NettingPartial(const int bi, const ulong t, const int dir, const double vol)
  {
   int which = 0;
   double v = 0.0;
   int mk = MaxKind(g_b[bi]);
   if(g_b[bi].stage >= 1 && !g_b[bi].done1 && g_b[bi].n1 > 0 && mk != KIND_TP1)
     {
      which = 1;
      v = g_b[bi].n1 * g_b[bi].lot;
     }
   else
      if(g_b[bi].stage >= 2 && !g_b[bi].done2 && g_b[bi].n2 > 0 && mk != KIND_TP2)
        {
         which = 2;
         v = g_b[bi].n2 * g_b[bi].lot;
        }
   if(which == 0)
      return false;
   v = FloorLots(v);
   if(v <= 0.0 || v >= vol - 1e-9)
     {
      if(which == 1)
         g_b[bi].done1 = true;
      else
         g_b[bi].done2 = true;
      SaveBasketDyn(bi);
      return false;
     }
   if(!CanTryModify(t))
      return true;
   if(ClosePos(t, dir, v, which == 1 ? "TP1" : "TP2"))
     {
      if(which == 1)
         g_b[bi].done1 = true;
      else
         g_b[bi].done2 = true;
      SaveBasketDyn(bi);
     }
   return true;
  }

void ManageLeg(const int bi, const ulong t, const int kind)
  {
   double open = PositionGetDouble(POSITION_PRICE_OPEN);
   double sl   = PositionGetDouble(POSITION_SL);
   double tp   = PositionGetDouble(POSITION_TP);
   double vol  = PositionGetDouble(POSITION_VOLUME);
   int    dir  = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1);
   SBasket b = g_b[bi];
   double R = b.R;
   long age = (long)TimeCurrent() - (long)b.openTime;

   //--- TP ao da cham: dong lenh nay (moi lenh cua ro deu dong)
   if(b.vtpHit)
     {
      if(CanTryModify(t))
         ClosePos(t, dir, vol, "vtp");
      return;
     }

   //--- thoat theo thoi gian
   string why = "";
   if(b.strat == STRAT_SHOT && InpShotTimeStop && b.stage == 0 && age >= (long)InpShotMaxMinutes * 60)
      why = "time";
   if(b.strat == STRAT_SWING && InpSwingCloseDays > 0 && b.mfe < 0.5 * R && age >= (long)InpSwingCloseDays * 86400)
      why = "days";
   if(b.strat == STRAT_SWING && InpSwingFridayClose && b.stage == 0 && IsFridayClose())
      why = "friday";
   if(why != "")
     {
      if(CanTryModify(t))
         ClosePos(t, dir, vol, why);
      return;
     }

   //--- netting: chot tung phan
   if(g_netting && NettingPartial(bi, t, dir, vol))
      return;

   double newSL = sl;
   double newTP = tp;
   bool letRun = (InpVTPOn && InpVTPLetRun && b.vtpOn);

   //--- SL/TP bi thieu (san ECN / mo khong kem SL-TP)
   if(sl <= 0.0 && b.sl0 > 0.0)
     {
      bool hit = (dir > 0 ? g_tk.bid <= b.sl0 : g_tk.ask >= b.sl0);
      if(hit)
        {
         if(CanTryModify(t))
            ClosePos(t, dir, vol, "SL");
         return;
        }
      newSL = b.sl0;
     }
   if(tp <= 0.0 && !letRun)
     {
      int k = (g_netting ? MaxKind(b) : kind);
      if(k >= KIND_TP1 && k <= KIND_TP3)
        {
         double base = (g_netting ? b.entry : open);
         double target = NormPrice(base + dir * KindMult(k) * R);
         bool reached = (dir > 0 ? g_tk.bid >= target : g_tk.ask <= target);
         if(reached)
           {
            if(CanTryModify(t))
               ClosePos(t, dir, vol, "TP");
            return;
           }
         newTP = target;
        }
     }

   //--- hoa von sau TP1, trailing sau TP2
   bool manage = !(b.strat == STRAT_SWING && !InpSwingManage);
   bool vtpSafe = (InpVTPOn && InpVTPMoveRealSL && b.vtpOn);
   if((manage && InpBEAfterTP1 && b.stage >= 1) || vtpSafe)
     {
      double lock = (b.beLock > 0.0 ? b.beLock : MathMin(g_beLock, 0.5 * InpTP1R * R));
      double be = NormPrice(open + dir * lock);
      if(newSL <= 0.0 || (dir > 0 ? be > newSL : be < newSL))
         newSL = be;
     }
   if(manage && InpTrailAfterTP2 && b.stage >= 2 && InpTrailR > 0.0)
     {
      double dist = InpTrailR * R;
      double cand = NormPrice(dir > 0 ? g_tk.bid - dist : g_tk.ask + dist);
      double step = MathMax(InpTrailStepPips * g_pip, g_tickSize);
      if(newSL <= 0.0 || (dir > 0 ? cand >= newSL + step : cand <= newSL - step))
         newSL = cand;
     }
   newSL = ClampSL(dir, newSL, sl);

   bool slChanged = (newSL > 0.0 && MathAbs(newSL - sl) >= g_tickSize * 0.5);
   bool tpRemove  = (letRun && tp > 0.0);
   bool tpChanged = (!letRun && newTP > 0.0 && MathAbs(newTP - tp) >= g_tickSize * 0.5);
   if(tpChanged && !TpValid(dir, newTP))
      tpChanged = false;
   if(!slChanged && !tpChanged && !tpRemove)
      return;
   if(!FreezeOk(dir, sl, tp))
      return;
   if(!CanTryModify(t))
      return;
   ModifyPos(t, slChanged ? newSL : sl, tpRemove ? 0.0 : (tpChanged ? newTP : tp));
  }

// Lenh magic cua EA ma khong con du lieu ro (vd mat Global Variables): dung lai ro tu lenh
int RecoverBasket(const int id, const int kind)
  {
   if(id <= 0)
      return -1;
   int strat = 0, id2 = 0, k2 = 0;
   ParseComment(PositionGetString(POSITION_COMMENT), strat, id2, k2);
   SBasket b;
   ZeroMemory(b);
   b.id    = id;
   b.strat = (strat > 0 ? strat : STRAT_SHOT);
   b.dir   = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1);
   b.entry = PositionGetDouble(POSITION_PRICE_OPEN);
   double tp = PositionGetDouble(POSITION_TP);
   double sl = PositionGetDouble(POSITION_SL);
   int kk = (kind >= KIND_TP1 && kind <= KIND_TP3 ? kind : KIND_TP3);
   double R = 0.0;
   if(tp > 0.0)
      R = MathAbs(tp - b.entry) / KindMult(kk);
   if(R <= 0.0 && sl > 0.0)
      R = MathAbs(sl - b.entry);
   if(R <= 0.0)
      R = InpShotSLMaxPips * g_pip;
   b.R        = R;
   b.sl0      = (sl > 0.0 ? sl : b.entry - b.dir * R);
   b.openTime = (datetime)PositionGetInteger(POSITION_TIME);
   b.n1 = 0;
   b.n2 = 0;
   b.n3 = 1;
   b.lot = PositionGetDouble(POSITION_VOLUME);
   if(sl > 0.0 && (b.dir > 0 ? sl >= b.entry : sl <= b.entry))
     {
      b.stage = 1;
      b.mfe = InpTP1R * R;
     }
   b.done1 = true;
   b.done2 = true;
   b.createdMs = NowMs();
   int i = AddBasket(b);
   SaveBasket(i);
   PrintFormat("[XSB] Khoi phuc ro #%d tu lenh dang mo", id);
   return i;
  }

// Lai/lo cua ro tu lich su giao dich (va xoa ban do lenh -> ro)
double BasketHistoryPL(const SBasket &b)
  {
   double pl = 0.0;
   if(!HistorySelect((datetime)((long)b.openTime - 3600), (datetime)((long)TimeCurrent() + 3600)))
      return 0.0;
   int n = HistoryDealsTotal();
   long pids[];
   ArrayResize(pids, 0);
   for(int pass = 0; pass < 2; pass++)
     {
      for(int k = 0; k < n; k++)
        {
         ulong d = HistoryDealGetTicket(k);
         if(d == 0)
            continue;
         if(HistoryDealGetString(d, DEAL_SYMBOL) != g_sym || (ulong)HistoryDealGetInteger(d, DEAL_MAGIC) != InpMagic)
            continue;
         long pid = HistoryDealGetInteger(d, DEAL_POSITION_ID);
         if(pass == 0)
           {
            int st = 0, id = 0, kd = 0;
            bool mine = false;
            if(HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN && ParseComment(HistoryDealGetString(d, DEAL_COMMENT), st, id, kd))
               mine = (id == b.id);
            if(!mine)
               mine = (MapLookup(pid, kd) == b.id);
            if(!mine)
               continue;
            bool have = false;
            for(int q = 0; q < ArraySize(pids); q++)
               if(pids[q] == pid)
                 {
                  have = true;
                  break;
                 }
            if(!have)
              {
               int m = ArraySize(pids);
               ArrayResize(pids, m + 1);
               pids[m] = pid;
              }
           }
         else
           {
            bool in = false;
            for(int q = 0; q < ArraySize(pids); q++)
               if(pids[q] == pid)
                 {
                  in = true;
                  break;
                 }
            if(!in)
               continue;
            pl += HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_COMMISSION) +
                  HistoryDealGetDouble(d, DEAL_SWAP) + HistoryDealGetDouble(d, DEAL_FEE);
           }
        }
     }
   for(int q = 0; q < ArraySize(pids); q++)
      GvDel("p" + IntegerToString(pids[q]));
   return pl;
  }

void SaveLossCounters()
  {
   GvSet("lossN", g_lossToday);
   for(int s = STRAT_SNIPER; s <= STRAT_SWING; s++)
      GvSet("lossS" + IntegerToString(s), g_lossStrat[s]);
  }

void FinalizeBasket(const int i)
  {
   SBasket b = g_b[i];
   double pl = BasketHistoryPL(b);
   if(pl < 0.0)
     {
      g_lossToday++;
      if(b.strat >= STRAT_SNIPER && b.strat <= STRAT_SWING)
         g_lossStrat[b.strat]++;
      SaveLossCounters();
      if(InpMaxLossBasketsDay > 0 && g_lossToday == InpMaxLossBasketsDay)
         Notify(StringFormat("Da thua %d ro hom nay -> ngung vao lenh moi den mai", g_lossToday), C_ORANGE);
      if(b.strat == STRAT_SHOT && InpShotLevelBlock)
         AddZone(g_blocks, b.dir, b.entry, (datetime)((long)TimeCurrent() + (long)InpShotLevelBlockHours * 3600));
      if(b.strat == STRAT_SNIPER && InpSniperNoSameSideAfterLoss)
        {
         if(b.dir > 0)
            g_sniperBlockBuyDay = g_dayKey;
         else
            g_sniperBlockSellDay = g_dayKey;
        }
     }
   if(b.strat == STRAT_SNIPER)
      g_lastSniperTime = iTime(g_sym, PERIOD_M5, 0);
   Notify(StringFormat("DONG RO %s %s #%d: %s %s", StratName(b.strat), DirName(b.dir), b.id, Money(pl),
                       AccountInfoString(ACCOUNT_CURRENCY)), pl >= 0.0 ? C_GREEN : C_RED);
   CsvWrite("BASKET_CLOSE", b.strat, b.id, 0, b.dir, 0.0, 0.0, 0.0, 0.0, pl, "");
   if(g_draw)
      ObjectsDeleteAll(0, OBJ_PFX + "bl" + IntegerToString(b.id) + "_");
   DeleteBasketGV(b.id);
   RemoveBasketAt(i);
   g_statsDirty = true;
  }

void ManageBaskets()
  {
   int nb = ArraySize(g_b);
   for(int i = 0; i < nb; i++)
     {
      UpdateStage(i);
      g_b[i].legsOpen = 0;
      g_b[i].floating = 0.0;
      g_b[i].curSL = 0.0;
     }
   for(int p = PositionsTotal() - 1; p >= 0; p--)
     {
      ulong t = PositionGetTicket(p);
      if(t == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != g_sym)
         continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagic)
         continue;
      int kind = 0;
      int id = PosBasket(kind);
      int bi = FindBasket(id);
      if(bi < 0)
        {
         bi = RecoverBasket(id, kind);
         if(bi < 0)
            continue;
         UpdateStage(bi);
        }
      g_b[bi].legsOpen++;
      g_b[bi].floating += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
      if(g_b[bi].curSL <= 0.0)
         g_b[bi].curSL = PositionGetDouble(POSITION_SL);
      ManageLeg(bi, t, kind);
     }
   //--- ro khong con lenh nao -> tong ket
   ulong now = NowMs();
   for(int i = ArraySize(g_b) - 1; i >= 0; i--)
     {
      if(g_b[i].legsOpen > 0)
        {
         g_b[i].emptyMs = 0;
         continue;
        }
      if(now - g_b[i].createdMs < 3000)
         continue;
      if(!g_tester)
        {
         if(g_b[i].emptyMs == 0)
           {
            g_b[i].emptyMs = now;
            continue;
           }
         if(now - g_b[i].emptyMs < 1500)
            continue;
        }
      FinalizeBasket(i);
     }
  }

//+------------------------------------------------------------------+
//| CHIEN LUOC SHOT: hoi ve EMA20 M5 roi pha day/dinh nen hoi          |
//+------------------------------------------------------------------+
void EvaluateShot()
  {
   if(!g_onShot)
     {
      g_stSh = "";
      g_arm.active = false;
      return;
     }
   if(InpGoldOnly && !g_isGold)
     {
      g_stSh = "Chi chay tren vang (InpGoldOnly)";
      return;
     }
   if(g_arm.active && iBarShift(g_sym, PERIOD_M5, g_arm.barTime, false) > InpShotArmBars)
     {
      g_arm.active = false;
      g_stSh = "Het hieu luc diem kich hoat";
     }
   if(StrategyActive(STRAT_SHOT))
     {
      g_arm.active = false;
      return;
     }
   if(!g_ctx.ok || ArraySize(g_r) < 6)
      return;
   int d = g_ctx.trH1;
   if(g_arm.active && g_arm.dir != d)
      g_arm.active = false;
   if(d == 0)
     {
      g_arm.active = false;
      g_stSh = "Cho: H1 di ngang";
      return;
     }
   if(g_ctx.trM15 == -d || (InpShotNeedM15 && g_ctx.trM15 != d))
     {
      g_arm.active = false;
      g_stSh = (g_ctx.trM15 == -d ? "Cho: M15 nguoc chieu H1" : "Cho: M15 chua cung chieu H1");
      return;
     }
   if(InpProFilters)
     {
      if(g_ctx.trH4 == -d)
        {
         g_arm.active = false;
         g_stSh = "Loc PRO: H4 nguoc chieu H1";
         return;
        }
      int sc = ScoreFor(d);
      if(sc < InpProMinScore)
        {
         g_arm.active = false;
         g_stSh = StringFormat("Loc PRO: diem hop luu %d < %d", sc, InpProMinScore);
         return;
        }
     }
   double e20 = g_ctx.e20, e50 = g_ctx.e50, atr = g_ctx.atr;
   MqlRates r1 = g_r[1];
   MqlRates r2 = g_r[2];
   MqlRates r3 = g_r[3];
   if(d < 0)
     {
      if(!(e20 < e50))
        {
         g_arm.active = false;
         g_stSh = "Cho M5 xep EMA giam (SELL)";
         return;
        }
      if(r1.close > e50 + 0.2 * atr)
        {
         g_arm.active = false;
         g_stSh = "Hoi qua sau (tren EMA50 M5)";
         return;
        }
      if(r1.close - r1.open > InpAntiImpulseATR * atr)
        {
         g_arm.active = false;
         g_stSh = "Chong xung luc: nen tang qua manh";
         return;
        }
      bool touched = (r1.high >= e20 - 0.3 * atr);
      // nhip hoi that: nen vua dong la nen tang, hoac nen truoc tang va nen vua dong chi la nen nho
      bool retrace = (r1.close > r1.open || (r2.close > r2.open && MathAbs(r1.close - r1.open) < 0.5 * atr));
      if(touched && retrace)
        {
         g_arm.active  = true;
         g_arm.dir     = -1;
         g_arm.trigger = r1.low;
         g_arm.invalid = MathMax(r1.high, r2.high);
         g_arm.slRef   = MathMax(g_arm.invalid, r3.high);
         g_arm.barTime = g_r[0].time;
         g_stSh = "San sang SELL khi gia < " + Px(g_arm.trigger);
         Sound("request.wav");
        }
      else
         if(!g_arm.active)
            g_stSh = "Cho nhip hoi ve EMA20 M5 de SELL";
     }
   else
     {
      if(!(e20 > e50))
        {
         g_arm.active = false;
         g_stSh = "Cho M5 xep EMA tang (BUY)";
         return;
        }
      if(r1.close < e50 - 0.2 * atr)
        {
         g_arm.active = false;
         g_stSh = "Hoi qua sau (duoi EMA50 M5)";
         return;
        }
      if(r1.open - r1.close > InpAntiImpulseATR * atr)
        {
         g_arm.active = false;
         g_stSh = "Chong xung luc: nen giam qua manh";
         return;
        }
      bool touched = (r1.low <= e20 + 0.3 * atr);
      bool retrace = (r1.close < r1.open || (r2.close < r2.open && MathAbs(r1.close - r1.open) < 0.5 * atr));
      if(touched && retrace)
        {
         g_arm.active  = true;
         g_arm.dir     = 1;
         g_arm.trigger = r1.high;
         g_arm.invalid = MathMin(r1.low, r2.low);
         g_arm.slRef   = MathMin(g_arm.invalid, r3.low);
         g_arm.barTime = g_r[0].time;
         g_stSh = "San sang BUY khi gia > " + Px(g_arm.trigger);
         Sound("request.wav");
        }
      else
         if(!g_arm.active)
            g_stSh = "Cho nhip hoi ve EMA20 M5 de BUY";
     }
  }

void TryShotTrigger()
  {
   if(!g_arm.active || !g_onShot || !g_ctx.ok)
      return;
   int d = g_arm.dir;
   double px = (d > 0 ? g_tk.ask : g_tk.bid);
   if(d < 0 && g_tk.bid > g_arm.invalid + g_tickSize)
     {
      g_arm.active = false;
      g_stSh = "Huy: gia vuot dinh nhip hoi";
      return;
     }
   if(d > 0 && g_tk.ask < g_arm.invalid - g_tickSize)
     {
      g_arm.active = false;
      g_stSh = "Huy: gia thung day nhip hoi";
      return;
     }
   bool hit = (d < 0 ? g_tk.bid < g_arm.trigger : g_tk.ask > g_arm.trigger);
   if(!hit)
      return;
   if(InpShotNoChase && MathAbs(px - g_arm.trigger) > InpShotChasePips * g_pip)
     {
      g_arm.active = false;
      g_stSh = "Bo: gia da chay qua xa diem kich hoat";
      return;
     }
   if(StrategyActive(STRAT_SHOT))
     {
      g_arm.active = false;
      return;
     }
   string why = "";
   if(!CommonGate(STRAT_SHOT, d, why))
     {
      g_stSh = why;
      return;
     }
   if(InpShotLevelBlock && InZone(g_blocks, d, px, InpShotLevelRadiusPips * g_pip))
     {
      g_stSh = "Vung gia bi chan sau ro thua";
      return;
     }
   double buf = 0.1 * g_ctx.atr + Spread();
   double sl = (d < 0 ? g_arm.slRef + buf : g_arm.slRef - buf);
   double R = MathAbs(sl - px);
   double mx = InpShotSLMaxPips * g_pip;
   double mn = MathMax(InpShotSLMinPips * g_pip, InpShotSLMinATR * g_ctx.atr);
   if(mn > mx + g_tickSize)
     {
      g_arm.active = false;
      g_stSh = StringFormat("Bo: ATR lon, SL can %.1f > toi da %.1f", mn, mx);
      return;
     }
   if(R > mx)
     {
      if(R > mx * (1.0 + InpShotMaxClampPct / 100.0))
        {
         g_arm.active = false;
         g_stSh = StringFormat("Bo: SL cau truc %.1f qua xa (toi da %.1f)", R, mx);
         return;
        }
      R = mx;
     }
   if(R < mn)
      R = mn;
   sl = px - d * R;
   if(OpenBasket(STRAT_SHOT, d, sl, g_arm.trigger))
      g_arm.active = false;
  }

//+------------------------------------------------------------------+
//| CHIEN LUOC SWING: gia bat lai tai moc                             |
//+------------------------------------------------------------------+
void AddLevel(double &lv[], string &ln[], const double p, const string name)
  {
   if(p <= 0.0)
      return;
   double tol = MathMax(0.2 * g_ctx.atr, 2.0 * g_pip);
   for(int k = 0; k < ArraySize(lv); k++)
      if(MathAbs(lv[k] - p) <= tol)
         return;
   int n = ArraySize(lv);
   ArrayResize(lv, n + 1);
   ArrayResize(ln, n + 1);
   lv[n] = p;
   ln[n] = name;
  }

void BuildLevels(double &lv[], string &ln[])
  {
   ArrayResize(lv, 0);
   ArrayResize(ln, 0);
   AddLevel(lv, ln, g_ctx.pdh, "PDH");
   AddLevel(lv, ln, g_ctx.pdl, "PDL");
   AddLevel(lv, ln, g_ctx.pwh, "PWH");
   AddLevel(lv, ln, g_ctx.pwl, "PWL");
   if(g_ctx.asiaReady)
     {
      AddLevel(lv, ln, g_ctx.asiaH, "ASIA H");
      AddLevel(lv, ln, g_ctx.asiaL, "ASIA L");
     }
   if(g_ctx.nyReady)
      AddLevel(lv, ln, g_ctx.nyOpen, "NY OPEN");
   AddLevel(lv, ln, g_ctx.dayOpen, "DAY OPEN");
   double step = (g_isGold ? 50.0 : (g_isBTC ? 1000.0 : 0.0));
   if(step > 0.0 && g_tk.bid > 0.0)
     {
      double base = MathFloor(g_tk.bid / step) * step;
      AddLevel(lv, ln, base, "SO TRON " + DoubleToString(base, 0));
      AddLevel(lv, ln, base + step, "SO TRON " + DoubleToString(base + step, 0));
     }
  }

bool SwingDirOk(const int d)
  {
   if(!(g_ctx.trH1 == d || g_ctx.trH4 == d))
      return false;
   if(g_ctx.trH4 == -d)
      return false;
   if(InpProFilters && ScoreFor(d) < InpSwingMinScore)
      return false;
   return true;
  }

void EvaluateSwing()
  {
   if(!g_onSwing)
     {
      g_stSw = "";
      return;
     }
   if(InpGoldOnly && !g_isGold)
     {
      g_stSw = "Chi chay tren vang (InpGoldOnly)";
      return;
     }
   if(!g_ctx.ok || ArraySize(g_r) < 6)
      return;
   if(InpSwingFridayClose && IsFridayClose())
     {
      g_stSw = "Toi thu Sau: khong mo SWING moi";
      return;
     }
   double lv[];
   string ln[];
   BuildLevels(lv, ln);
   double atr = g_ctx.atr;
   double tol = InpSwingTouchATR * atr;
   MqlRates r1 = g_r[1];
   MqlRates r2 = g_r[2];
   bool anyDir = false;
   for(int pass = 0; pass < 2; pass++)
     {
      int d = (pass == 0 ? -1 : 1);
      if(!SwingDirOk(d))
         continue;
      anyDir = true;
      for(int k = 0; k < ArraySize(lv); k++)
        {
         double L = lv[k];
         double range = r1.high - r1.low;
         bool ok = false;
         if(d < 0)
           {
            double upWick = r1.high - MathMax(r1.open, r1.close);
            ok = (r1.high >= L - tol && r1.high <= L + atr && r1.close < L - 0.05 * atr &&
                  (r1.close < r1.open || (range > 0.0 && upWick >= 0.4 * range)) &&
                  g_r[3].close < L && g_r[4].close < L);
           }
         else
           {
            double dnWick = MathMin(r1.open, r1.close) - r1.low;
            ok = (r1.low <= L + tol && r1.low >= L - atr && r1.close > L + 0.05 * atr &&
                  (r1.close > r1.open || (range > 0.0 && dnWick >= 0.4 * range)) &&
                  g_r[3].close > L && g_r[4].close > L);
           }
         if(!ok)
            continue;
         if(InZone(g_used, d, L, UsedTol()))
            continue;
         double px = (d > 0 ? g_tk.ask : g_tk.bid);
         double ext = (d < 0 ? MathMax(MathMax(r1.high, r2.high), L) : MathMin(MathMin(r1.low, r2.low), L));
         double sl = ext - d * (0.25 * atr + Spread());
         if((d < 0 && sl <= px) || (d > 0 && sl >= px))
            continue;
         double R = MathAbs(px - sl);
         double mn = InpSwingSLMinPips * g_pip;
         double mx = InpSwingSLMaxPips * g_pip;
         if(R > mx)
           {
            g_stSw = StringFormat("Bo moc %s: SL %.0f pip > %.0f", ln[k], R / g_pip, InpSwingSLMaxPips);
            continue;
           }
         if(R < mn)
            sl = px - d * mn;
         string why = "";
         if(!CommonGate(STRAT_SWING, d, why))
           {
            g_stSw = why;
            return;
           }
         if(OpenBasket(STRAT_SWING, d, sl, L))
           {
            AddZone(g_used, d, L, (datetime)((long)TimeCurrent() + (long)InpLevelCooldownHours * 3600));
            g_stSw = DirName(d) + ": bat lai tai " + ln[k] + " " + Px(L);
           }
         return;
        }
     }
   if(StrategyActive(STRAT_SWING))
      return;
   if(!anyDir)
      g_stSw = "Cho xu huong H1/H4 ro rang";
   else
      g_stSw = "Cho gia bat lai tai moc...";
  }

//+------------------------------------------------------------------+
//| CHIEN LUOC SNIPER: quet thanh khoan + nen xac nhan                |
//+------------------------------------------------------------------+
void EvaluateSniper()
  {
   if(!g_onSniper)
     {
      g_stSn = "";
      return;
     }
   if(!g_ctx.ok || ArraySize(g_r) < InpSniperSweepLookback + 4)
      return;
   if(StrategyActive(STRAT_SNIPER))
      return;
   if(g_lastSniperTime > 0)
     {
      int since = iBarShift(g_sym, PERIOD_M5, g_lastSniperTime, false);
      if(since >= 0 && since < InpSniperCooldownBars)
        {
         g_stSn = StringFormat("Nghi %d/%d nen sau ro truoc", since, InpSniperCooldownBars);
         return;
        }
     }
   double lv[];
   string ln[];
   int ld[];
   ArrayResize(lv, 0);
   ArrayResize(ln, 0);
   ArrayResize(ld, 0);
   for(int q = 0; q < 4; q++)
     {
      double p = 0.0;
      string nm = "";
      int d = 0;
      if(q == 0 && g_ctx.asiaReady)
        {
         p = g_ctx.asiaH;
         nm = "ASIA H";
         d = -1;
        }
      if(q == 1 && g_ctx.asiaReady)
        {
         p = g_ctx.asiaL;
         nm = "ASIA L";
         d = 1;
        }
      if(q == 2)
        {
         p = g_ctx.pdh;
         nm = "PDH";
         d = -1;
        }
      if(q == 3)
        {
         p = g_ctx.pdl;
         nm = "PDL";
         d = 1;
        }
      if(p <= 0.0 || d == 0)
         continue;
      int m = ArraySize(lv);
      ArrayResize(lv, m + 1);
      ArrayResize(ln, m + 1);
      ArrayResize(ld, m + 1);
      lv[m] = p;
      ln[m] = nm;
      ld[m] = d;
     }
   double atr = g_ctx.atr;
   int look = IMax(1, InpSniperSweepLookback);
   for(int k = 0; k < ArraySize(lv); k++)
     {
      int d = ld[k];
      double L = lv[k];
      if(d > 0 && g_sniperBlockBuyDay == g_dayKey)
         continue;
      if(d < 0 && g_sniperBlockSellDay == g_dayKey)
         continue;
      if(InZone(g_used, d, L, UsedTol()))
         continue;
      if(InpProFilters && g_ctx.trH4 == -d && g_ctx.smt != d)
         continue;
      int j = -1;
      for(int i = 1; i <= look && i + 1 < ArraySize(g_r); i++)
        {
         if(d < 0 && g_r[i].high > L && g_r[i].close < L && g_r[i + 1].close < L)
           {
            j = i;
            break;
           }
         if(d > 0 && g_r[i].low < L && g_r[i].close > L && g_r[i + 1].close > L)
           {
            j = i;
            break;
           }
        }
      if(j < 0)
         continue;
      MqlRates r1 = g_r[1];
      double body = MathAbs(r1.close - r1.open);
      bool disp = false;
      if(d < 0)
         disp = (r1.close < r1.open && body >= InpSniperDispATR * atr && r1.close < L && (j == 1 || r1.close < g_r[j].low));
      else
         disp = (r1.close > r1.open && body >= InpSniperDispATR * atr && r1.close > L && (j == 1 || r1.close > g_r[j].high));
      if(!disp)
         continue;
      double ext = (d < 0 ? g_r[1].high : g_r[1].low);
      for(int i = 1; i <= j; i++)
         ext = (d < 0 ? MathMax(ext, g_r[i].high) : MathMin(ext, g_r[i].low));
      double px = (d > 0 ? g_tk.ask : g_tk.bid);
      double sl = ext - d * (0.15 * atr + Spread());
      if((d < 0 && sl <= px) || (d > 0 && sl >= px))
         continue;
      double R = MathAbs(px - sl);
      if(R > InpSniperSLMaxATR * atr)
        {
         g_stSn = "Bo: SL qua xa (" + ln[k] + ")";
         continue;
        }
      if(R < InpSniperSLMinATR * atr)
         sl = px - d * InpSniperSLMinATR * atr;
      string why = "";
      if(!CommonGate(STRAT_SNIPER, d, why))
        {
         g_stSn = why;
         return;
        }
      if(OpenBasket(STRAT_SNIPER, d, sl, L))
        {
         long dayEnd = (long)TimeCurrent() - ((long)TimeCurrent() % 86400) + 86400;
         AddZone(g_used, d, L, (datetime)dayEnd);
         g_lastSniperTime = g_r[0].time;
         g_stSn = DirName(d) + ": quet " + ln[k] + " " + Px(L);
        }
      return;
     }
   g_stSn = "Cho quet thanh khoan ASIA/PDH/PDL";
  }

//+------------------------------------------------------------------+
//| Ngay moi / bao ve tai khoan                                       |
//+------------------------------------------------------------------+
void CheckNewDay()
  {
   int key = (int)((long)TimeCurrent() / 86400);
   if(key == g_dayKey)
      return;
   bool first = (g_dayKey < 0);
   g_dayKey = key;
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   int savedKey = (int)GvGet("dayKey", -1);
   if(first && savedKey == key)
     {
      g_dayStartEq = GvGet("dayEq", eq);
      g_dayStop = (GvGet("dayStop", 0) > 0.5);
      g_lossToday = (int)GvGet("lossN", 0);
      for(int s = STRAT_SNIPER; s <= STRAT_SWING; s++)
         g_lossStrat[s] = (int)GvGet("lossS" + IntegerToString(s), 0);
     }
   else
     {
      g_dayStartEq = eq;
      g_dayStop = false;
      GvSet("dayKey", key);
      GvSet("dayEq", eq);
      GvSet("dayStop", 0);
      g_lossToday = 0;
      ArrayInitialize(g_lossStrat, 0);
      SaveLossCounters();
     }
   g_stopReason = (g_dayStop ? "da cham gioi han ngay" : "");
   g_dayPeakEq = eq;
   g_dayMaxDD = 0.0;
   g_statsDirty = true;
   CalcCommission();
  }

void StopDay(const string why)
  {
   g_dayStop = true;
   g_stopReason = why;
   GvSet("dayStop", 1);
   g_arm.active = false;
   CloseAllOwn(why);
   Notify("NGHI DEN MAI: " + why, C_ORANGE);
  }

void CheckGuards()
  {
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   if(eq > g_dayPeakEq)
      g_dayPeakEq = eq;
   if(g_dayPeakEq > 0.0)
     {
      double dd = (g_dayPeakEq - eq) / g_dayPeakEq * 100.0;
      if(dd > g_dayMaxDD)
         g_dayMaxDD = dd;
     }
   double dl = EffDailyLoss();
   if(!g_dayStop && dl > 0.0 && g_dayStartEq > 0.0 && eq <= g_dayStartEq * (1.0 - dl / 100.0))
      StopDay(StringFormat("lo ngay %.1f%%", dl));
   if(!g_dayStop && InpDailyTargetPct > 0.0 && g_dayStartEq > 0.0 && eq >= g_dayStartEq * (1.0 + InpDailyTargetPct / 100.0))
      StopDay(StringFormat("dat muc tieu ngay %.1f%%", InpDailyTargetPct));
   double tl = EffTotalLoss();
   if(!g_totalStop && tl > 0.0 && g_initBal > 0.0 && eq <= g_initBal * (1.0 - tl / 100.0))
     {
      g_totalStop = true;
      GvSet("totStop", 1);
      g_arm.active = false;
      CloseAllOwn("total");
      Notify(StringFormat("DUNG HAN: lo tong %.1f%% so du ban dau", tl), C_RED);
     }
   if((g_dayStop || g_totalStop) && ArraySize(g_b) > 0)
      CloseAllOwn("guard");
  }

//+------------------------------------------------------------------+
//| Thong ke tu lich su (hom nay / tuan / thang / win rate / 10 lenh) |
//+------------------------------------------------------------------+
void UpdateStats()
  {
   g_statsDirty = false;
   g_lastStatsMs = GetTickCount64();
   datetime now = TimeCurrent();
   long dayStart = (long)now - ((long)now % 86400);
   MqlDateTime s;
   TimeToStruct(now, s);
   long weekStart = dayStart - (long)((s.day_of_week + 6) % 7) * 86400;
   long monthStart = (long)MakeTime(s.year, s.mon, 1, 0);
   long from = (weekStart < monthStart ? weekStart : monthStart) - 7L * 86400L;
   g_today = 0.0;
   g_week = 0.0;
   g_month = 0.0;
   ArrayInitialize(g_todaySt, 0.0);
   g_wins = 0;
   g_losses = 0;
   g_nLast = 0;
   if(!HistorySelect((datetime)from, (datetime)((long)now + 3600)))
      return;
   int n = HistoryDealsTotal();
   long     pids[];
   int      pst[];
   double   pnet[];
   long     pclose[];
   ArrayResize(pids, 0);
   ArrayResize(pst, 0);
   ArrayResize(pnet, 0);
   ArrayResize(pclose, 0);
   for(int k = 0; k < n; k++)
     {
      ulong d = HistoryDealGetTicket(k);
      if(d == 0)
         continue;
      if((ulong)HistoryDealGetInteger(d, DEAL_MAGIC) != InpMagic || HistoryDealGetString(d, DEAL_SYMBOL) != g_sym)
         continue;
      long tp = HistoryDealGetInteger(d, DEAL_TYPE);
      if(tp != DEAL_TYPE_BUY && tp != DEAL_TYPE_SELL)
         continue;
      long entry = HistoryDealGetInteger(d, DEAL_ENTRY);
      long pid = HistoryDealGetInteger(d, DEAL_POSITION_ID);
      long t = HistoryDealGetInteger(d, DEAL_TIME);
      double net = HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_COMMISSION) +
                   HistoryDealGetDouble(d, DEAL_SWAP) + HistoryDealGetDouble(d, DEAL_FEE);
      int idx = -1;
      for(int q = ArraySize(pids) - 1; q >= 0; q--)
         if(pids[q] == pid)
           {
            idx = q;
            break;
           }
      if(idx < 0)
        {
         idx = ArraySize(pids);
         ArrayResize(pids, idx + 1);
         ArrayResize(pst, idx + 1);
         ArrayResize(pnet, idx + 1);
         ArrayResize(pclose, idx + 1);
         pids[idx] = pid;
         pst[idx] = 0;
         pnet[idx] = 0.0;
         pclose[idx] = 0;
        }
      if(entry == DEAL_ENTRY_IN)
        {
         int st = 0, id = 0, kd = 0;
         if(ParseComment(HistoryDealGetString(d, DEAL_COMMENT), st, id, kd))
            pst[idx] = st;
        }
      pnet[idx] += net;
      if(entry == DEAL_ENTRY_OUT || entry == DEAL_ENTRY_OUT_BY || entry == DEAL_ENTRY_INOUT)
         pclose[idx] = t;
      if(t >= dayStart)
        {
         g_today += net;
         if(pst[idx] >= 1 && pst[idx] <= 3)
            g_todaySt[pst[idx]] += net;
        }
      if(t >= weekStart)
         g_week += net;
      if(t >= monthStart)
         g_month += net;
     }
   int m = ArraySize(pids);
   for(int q = 0; q < m; q++)
     {
      if(pclose[q] < monthStart)
         continue;
      if(pnet[q] >= 0.0)
         g_wins++;
      else
         g_losses++;
     }
   // 10 lenh dong gan nhat (theo thoi gian dong)
   bool used[];
   ArrayResize(used, m);
   for(int q = 0; q < m; q++)
      used[q] = false;
   for(int slot = 0; slot < 10; slot++)
     {
      int best = -1;
      for(int q = 0; q < m; q++)
        {
         if(used[q] || pclose[q] <= 0)
            continue;
         if(best < 0 || pclose[q] > pclose[best])
            best = q;
        }
      if(best < 0)
         break;
      used[best] = true;
      g_last10[slot] = (pnet[best] > 0.0 ? 1 : (pnet[best] < 0.0 ? -1 : 0));
      g_nLast++;
     }
  }

double FloatingAll()
  {
   double f = 0.0;
   for(int i = 0; i < ArraySize(g_b); i++)
      f += g_b[i].floating;
   return f;
  }

double FloatingStrat(const int strat)
  {
   double f = 0.0;
   for(int i = 0; i < ArraySize(g_b); i++)
      if(g_b[i].strat == strat)
         f += g_b[i].floating;
   return f;
  }

//+------------------------------------------------------------------+
//| Do hoa: tien ich                                                  |
//+------------------------------------------------------------------+
void ObjLabel(const string name, const int x, const int y, const string text, const color clr, const int size,
              const string font = "Segoe UI", const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER)
  {
   string n = OBJ_PFX + name;
   if(ObjectFind(0, n) < 0)
     {
      ObjectCreate(0, n, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, n, OBJPROP_BACK, false);
     }
   string tx = (text == "" ? " " : text);
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, anchor);
   ObjectSetString(0, n, OBJPROP_TEXT, tx);
   ObjectSetString(0, n, OBJPROP_FONT, font);
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, n, OBJPROP_COLOR, clr);
  }

void ObjRect(const string name, const int x, const int y, const int w, const int h, const color bg, const color border)
  {
   string n = OBJ_PFX + name;
   if(ObjectFind(0, n) < 0)
     {
      ObjectCreate(0, n, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, n, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, n, OBJPROP_BACK, false);
     }
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, n, OBJPROP_XSIZE, IMax(1, w));
   ObjectSetInteger(0, n, OBJPROP_YSIZE, IMax(1, h));
   ObjectSetInteger(0, n, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, n, OBJPROP_COLOR, border);
  }

void ObjButton(const string name, const int x, const int y, const int w, const int h, const string text,
               const color bg, const color fg, const int size)
  {
   string n = OBJ_PFX + name;
   if(ObjectFind(0, n) < 0)
     {
      ObjectCreate(0, n, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetString(0, n, OBJPROP_FONT, "Segoe UI Semibold");
     }
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, n, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, n, OBJPROP_YSIZE, h);
   ObjectSetString(0, n, OBJPROP_TEXT, text);
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, n, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, n, OBJPROP_COLOR, fg);
   ObjectSetInteger(0, n, OBJPROP_BORDER_COLOR, C_LINE);
   ObjectSetInteger(0, n, OBJPROP_STATE, false);
  }

void TrackDrawn(const string n)
  {
   int k = ArraySize(g_drawn);
   ArrayResize(g_drawn, k + 1);
   g_drawn[k] = n;
   if(k + 1 > 150)
     {
      ObjectDelete(0, g_drawn[0]);
      for(int i = 0; i < k; i++)
         g_drawn[i] = g_drawn[i + 1];
      ArrayResize(g_drawn, k);
     }
  }

void DrawSeg(const string name, const datetime t1, const datetime t2, const double p, const color clr,
             const ENUM_LINE_STYLE st, const string label)
  {
   string n = OBJ_PFX + name;
   if(p <= 0.0)
     {
      ObjectDelete(0, n);
      ObjectDelete(0, n + "_t");
      return;
     }
   if(ObjectFind(0, n) < 0)
     {
      ObjectCreate(0, n, OBJ_TREND, 0, t1, p, t2, p);
      ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, n, OBJPROP_BACK, true);
     }
   ObjectMove(0, n, 0, t1, p);
   ObjectMove(0, n, 1, t2, p);
   ObjectSetInteger(0, n, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, 1);
   if(label == "")
      return;
   string tn = n + "_t";
   if(ObjectFind(0, tn) < 0)
     {
      ObjectCreate(0, tn, OBJ_TEXT, 0, t2, p);
      ObjectSetInteger(0, tn, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, tn, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, tn, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
      ObjectSetString(0, tn, OBJPROP_FONT, "Segoe UI");
      ObjectSetInteger(0, tn, OBJPROP_FONTSIZE, 7);
     }
   ObjectMove(0, tn, 0, t2, p);
   ObjectSetString(0, tn, OBJPROP_TEXT, label);
   ObjectSetInteger(0, tn, OBJPROP_COLOR, clr);
  }

void DrawVLine(const string name, const datetime t, const color clr, const string label)
  {
   string n = OBJ_PFX + name;
   if(t <= 0)
      return;
   if(ObjectFind(0, n) < 0)
     {
      ObjectCreate(0, n, OBJ_VLINE, 0, t, 0);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, n, OBJPROP_BACK, true);
      ObjectSetInteger(0, n, OBJPROP_STYLE, STYLE_DOT);
     }
   ObjectMove(0, n, 0, t, 0);
   ObjectSetInteger(0, n, OBJPROP_COLOR, clr);
   ObjectSetString(0, n, OBJPROP_TEXT, label);
   double top = ChartGetDouble(0, CHART_PRICE_MAX, 0);
   double bot = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   if(top <= 0.0 || top <= bot)
      return;
   string tn = n + "_t";
   double py = top - (top - bot) * 0.07;
   if(ObjectFind(0, tn) < 0)
     {
      ObjectCreate(0, tn, OBJ_TEXT, 0, t, py);
      ObjectSetInteger(0, tn, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, tn, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, tn, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);
      ObjectSetString(0, tn, OBJPROP_FONT, "Segoe UI Semibold");
      ObjectSetInteger(0, tn, OBJPROP_FONTSIZE, 7);
     }
   ObjectMove(0, tn, 0, t, py);
   ObjectSetString(0, tn, OBJPROP_TEXT, " " + label);
   ObjectSetInteger(0, tn, OBJPROP_COLOR, clr);
  }

void DrawEntryArrow(const SBasket &b)
  {
   string n = OBJ_PFX + "ar" + IntegerToString(b.id);
   if(ObjectFind(0, n) >= 0)
      return;
   if(!ObjectCreate(0, n, (b.dir > 0 ? OBJ_ARROW_BUY : OBJ_ARROW_SELL), 0, b.openTime, b.entry))
      return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, b.dir > 0 ? C_GREEN : C_RED);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, 2);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
   TrackDrawn(n);
  }

void DrawCloseResult(const ulong deal, const datetime t, const double price, const double net)
  {
   string n = OBJ_PFX + "rs" + IntegerToString((long)deal);
   if(ObjectFind(0, n) >= 0)
      return;
   if(!ObjectCreate(0, n, OBJ_TEXT, 0, t, price))
      return;
   ObjectSetString(0, n, OBJPROP_TEXT, Money(net));
   ObjectSetString(0, n, OBJPROP_FONT, "Segoe UI Semibold");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, 7);
   ObjectSetInteger(0, n, OBJPROP_COLOR, net >= 0.0 ? C_GREEN : C_RED);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, ANCHOR_LEFT);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
   TrackDrawn(n);
  }

int TextW(const string s, const int size, const string font)
  {
   uint w = 0, h = 0;
   TextSetFont(font, -size * 10);
   if(!TextGetSize(s, w, h))
      return StringLen(s) * 6;
   return (int)w;
  }

//+------------------------------------------------------------------+
//| Do hoa: moc gia, phien, ro lenh                                   |
//+------------------------------------------------------------------+
void DrawLevels()
  {
   if(!g_draw || !g_ctx.ok)
      return;
   datetime now = TimeCurrent();
   datetime dayStart = iTime(g_sym, PERIOD_D1, 0);
   datetime tEnd = (datetime)((long)now + 12L * PeriodSeconds(PERIOD_CURRENT));
   if(InpShowPrevLevels)
     {
      DrawSeg("lv_pdh", dayStart, tEnd, g_ctx.pdh, C'90,140,220', STYLE_DOT, "PDH " + Px(g_ctx.pdh));
      DrawSeg("lv_pdl", dayStart, tEnd, g_ctx.pdl, C'90,140,220', STYLE_DOT, "PDL " + Px(g_ctx.pdl));
      DrawSeg("lv_pwh", dayStart, tEnd, g_ctx.pwh, C'170,110,220', STYLE_DASHDOT, "PWH " + Px(g_ctx.pwh));
      DrawSeg("lv_pwl", dayStart, tEnd, g_ctx.pwl, C'170,110,220', STYLE_DASHDOT, "PWL " + Px(g_ctx.pwl));
     }
   if(InpContextBar)
     {
      if(g_ctx.asiaH > 0.0 && g_ctx.asiaL > 0.0)
        {
         string n = OBJ_PFX + "lv_asia";
         datetime t2 = (now < g_ctx.asiaEnd ? now : g_ctx.asiaEnd);
         if(ObjectFind(0, n) < 0)
           {
            ObjectCreate(0, n, OBJ_RECTANGLE, 0, g_ctx.asiaStart, g_ctx.asiaH, t2, g_ctx.asiaL);
            ObjectSetInteger(0, n, OBJPROP_FILL, true);
            ObjectSetInteger(0, n, OBJPROP_BACK, true);
            ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
            ObjectSetInteger(0, n, OBJPROP_COLOR, C'28,30,44');
           }
         ObjectMove(0, n, 0, g_ctx.asiaStart, g_ctx.asiaH);
         ObjectMove(0, n, 1, t2, g_ctx.asiaL);
         DrawSeg("lv_ash", g_ctx.asiaStart, tEnd, g_ctx.asiaH, C'70,80,120', STYLE_DOT, "ASIA H");
         DrawSeg("lv_asl", g_ctx.asiaStart, tEnd, g_ctx.asiaL, C'70,80,120', STYLE_DOT, "ASIA L");
        }
      if(g_ctx.nyReady)
         DrawSeg("lv_ny", g_ctx.nyOpenTime, tEnd, g_ctx.nyOpen, C'200,120,255', STYLE_DASH, "NY OPEN " + Px(g_ctx.nyOpen));
     }
   if(InpSessionLines)
     {
      DrawVLine("vl_as", g_ctx.asiaStart, C'70,80,120', "ASIA");
      DrawVLine("vl_ld", g_ctx.londonOpen, C'60,120,200', "LONDON");
      DrawVLine("vl_ny", g_ctx.nyOpenTime, C'200,120,255', "NEW YORK");
      DrawVLine("vl_fa", g_ctx.fixAM, C'120,100,50', "FIX LONDON AM");
      DrawVLine("vl_fp", g_ctx.fixPM, C'160,130,50', "FIX LONDON PM");
     }
  }

void DrawBasketLines()
  {
   datetime tEnd = (datetime)((long)TimeCurrent() + 15L * PeriodSeconds(PERIOD_CURRENT));
   for(int i = 0; i < ArraySize(g_b); i++)
     {
      int d = g_b[i].dir;
      string p = "bl" + IntegerToString(g_b[i].id) + "_";
      datetime t1 = g_b[i].openTime;
      double R = g_b[i].R;
      double e = g_b[i].entry;
      DrawSeg(p + "e", t1, tEnd, e, C_TXT, STYLE_DOT,
              StringFormat("%s %s #%d", StratName(g_b[i].strat), DirName(d), g_b[i].id));
      DrawSeg(p + "t1", t1, tEnd, (g_b[i].n1 > 0 ? e + d * InpTP1R * R : 0.0), C_GREEN, STYLE_DASH, "TP1");
      DrawSeg(p + "t2", t1, tEnd, (g_b[i].n2 > 0 ? e + d * InpTP2R * R : 0.0), C_GREEN, STYLE_DASH, "TP2");
      DrawSeg(p + "t3", t1, tEnd, (g_b[i].n3 > 0 ? e + d * InpTP3R * R : 0.0), C_GREEN, STYLE_DASH, "TP3");
      double sl = (g_b[i].curSL > 0.0 ? g_b[i].curSL : g_b[i].sl0);
      DrawSeg(p + "sl", t1, tEnd, sl, C_RED, STYLE_SOLID, "SL");
      bool vt = (InpVTPOn && g_b[i].vtpOn && !g_b[i].vtpHit);
      DrawSeg(p + "vt", t1, tEnd, (vt ? e + d * VTPLevel(g_b[i]) : 0.0), C_GOLD, STYLE_DASHDOT,
              vt ? StringFormat("TP AO +%.2f", VTPLevel(g_b[i])) : "");
     }
  }

//+------------------------------------------------------------------+
//| Do hoa: panel                                                     |
//+------------------------------------------------------------------+
bool ConditionsText(string &txt)
  {
   if(g_totalStop)
     {
      txt = "DUNG HAN: cham lo tong";
      return false;
     }
   if(g_dayStop)
     {
      txt = "NGHI DEN MAI: " + g_stopReason;
      return false;
     }
   if(g_paused)
     {
      txt = "TAM DUNG (bam CHAY TIEP)";
      return false;
     }
   if(!g_tester && (!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED)))
     {
      txt = "CHUA BAT ALGO TRADING";
      return false;
     }
   if(Spread() > MaxSpreadPrice())
     {
      txt = StringFormat("SPREAD CAO %.1f > %.1f pip", Spread() / g_pip, MaxSpreadPrice() / g_pip);
      return false;
     }
   if(!g_isBTC && !InSession())
     {
      txt = "NGOAI GIO GIAO DICH";
      return false;
     }
   string nw = "";
   if(NewsBlocked(nw))
     {
      txt = nw;
      return false;
     }
   if(!g_ctx.ok)
     {
      txt = "DANG TAI DU LIEU...";
      return false;
     }
   if(InpMaxLossBasketsDay > 0 && g_lossToday >= InpMaxLossBasketsDay)
     {
      txt = StringFormat("THUA %d RO HOM NAY: NGHI DEN MAI", g_lossToday);
      return false;
     }
   if(InpMaxATRRatio > 0.0 && g_ctx.atrAvg > 0.0 && g_ctx.atr > InpMaxATRRatio * g_ctx.atrAvg)
     {
      txt = StringFormat("BIEN DONG GIAT (ATR %.1fx TB)", g_ctx.atr / g_ctx.atrAvg);
      return false;
     }
   txt = "DIEU KIEN OK";
   return true;
  }

string StratStatus(const int strat, const bool on)
  {
   if(!on)
      return "Dang tat (bam BAT de chay)";
   for(int i = 0; i < ArraySize(g_b); i++)
     {
      if(g_b[i].strat != strat)
         continue;
      string stg = (g_b[i].stage == 0 ? "cho TP1" : (g_b[i].stage == 1 ? "da hoa von, cho TP2" : "trailing lenh chay"));
      if(g_b[i].vtpHit)
         stg = "dang chot TP AO";
      else
         if(g_b[i].vtpOn)
            stg = StringFormat("TP AO +%.2f (dinh +%.2f)", VTPLevel(g_b[i]), g_b[i].mfe);
      return StringFormat("DANG GIU %s x%d @ %s | %s", DirName(g_b[i].dir), g_b[i].legsOpen, Px(g_b[i].entry), stg);
     }
   string s = (strat == STRAT_SNIPER ? g_stSn : (strat == STRAT_SHOT ? g_stSh : g_stSw));
   if(s == "")
      s = "Dang cho tin hieu...";
   return s;
  }

string StratDetail(const int strat)
  {
   if(strat == STRAT_SNIPER)
      return StringFormat("Quet ASIA/PDH/PDL | %d lenh | rui ro %.1f%%", InpTradesShot, EffRisk());
   if(strat == STRAT_SHOT)
      return StringFormat("TP %.1fR/%.1fR/%.1fR | SL %.0f-%.0f pip | %.1f%%", InpTP1R, InpTP2R, InpTP3R,
                          InpShotSLMinPips, InpShotSLMaxPips, EffRisk());
   return StringFormat("Bat moc | rui ro %.1f%% | tran %.1f%% | lot %.2f", EffSwingRisk(), InpSwingMaxOpenRiskPct, InpSwingLotEach);
  }

color StateColor(const int s) { return (s > 0 ? C_GREEN : (s < 0 ? C_RED : C_DIM)); }

void DrawStratBlock(const string key, const string btn, const int strat, const string name, const bool on, const int x, const int y, const int w)
  {
   color ac = Accent();
   ObjRect(key + "bg", x + 10, y, w - 20, 54, C_BG2, on ? ac : C_LINE);
   ObjRect(key + "bar", x + 10, y, 3, 54, on ? C_GREEN : C_LINE, on ? C_GREEN : C_LINE);
   ObjLabel(key + "n", x + 20, y + 5, Dot() + " " + name, on ? C_TXT : C_DIM, 8, "Segoe UI Semibold");
   double pl = g_todaySt[strat] + FloatingStrat(strat);
   ObjLabel(key + "pl", x + w - 70, y + 5, Money(pl), pl >= 0.0 ? C_GREEN : C_RED, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   ObjButton(btn, x + w - 62, y + 4, 44, 18, on ? "BAT" : "TAT", on ? C'20,90,50' : C'60,60,66', C_TXT, 7);
   bool active = StrategyActive(strat);
   ObjLabel(key + "s", x + 20, y + 24, Cut(StratStatus(strat, on), 56), on ? (active ? C_GOLD : C_TXT) : C_DIM, 7);
   ObjLabel(key + "d", x + 20, y + 38, Cut(StratDetail(strat), 60), C_DIM, 7);
  }

void DrawPanel()
  {
   int x = PX, y = PY, w = PW;
   color ac = Accent();
   string mid = Mid();
   ObjRect("p_bg", x, y, w, PH, C_BG, ac);
   ObjLabel("p_title", x + 14, y + 8, EA_NAME, C_GOLD, 12, "Arial Black");
   ObjLabel("p_sub", x + 14, y + 31, "BASKET ENGINE " + mid + " 3 CHIEN LUOC " + mid + " v" + EA_VERSION, C_DIM, 7);
   //--- tai san
   string asset = (g_isGold ? "GOLD" : (g_isBTC ? "BITCOIN" : "KHAC"));
   ObjRect("p_asset", x + 10, y + 50, 190, 24, C_BG2, ac);
   ObjLabel("p_asset_t", x + 18, y + 54, Dot() + " " + asset + "   " + g_sym, ac, 9, "Segoe UI Semibold");
   ObjLabel("p_mode", x + w - 12, y + 56, (g_netting ? "NETTING" : "HEDGING"), C_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER);
   //--- trang thai
   bool live = !g_tester;
   ObjLabel("p_live", x + 14, y + 82, Dot() + (live ? " LIVE" : " TESTER"), live ? C_GREEN : C_ORANGE, 8, "Segoe UI Semibold");
   ObjLabel("p_gmt", x + w - 12, y + 83, StringFormat("May chu GMT%+d  |  %s GMT", ServerGMTOffset() / 3600,
            TimeToString(ServerToGMT(TimeCurrent()), TIME_MINUTES)), C_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER);
   string cond = "";
   bool ok = ConditionsText(cond);
   ObjRect("p_cond", x + 10, y + 100, w - 20, 22, C_BG2, C_LINE);
   ObjLabel("p_cond_t", x + 18, y + 104, Dot() + " " + Cut(cond, 34), ok ? C_GREEN : C_ORANGE, 8, "Segoe UI Semibold");
   ObjLabel("p_spr", x + w - 18, y + 105, StringFormat("Spread %.1f", Spread() / g_pip), C_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER);
   //--- ket qua hom nay
   double fl = FloatingAll();
   double todayAll = g_today + fl;
   double pct = (g_dayStartEq > 0.0 ? todayAll / g_dayStartEq * 100.0 : 0.0);
   ObjRect("p_today", x + 10, y + 128, w - 20, 66, C_BG2, C_LINE);
   ObjLabel("p_today_l", x + 18, y + 133, "KET QUA HOM NAY", C_DIM, 7);
   ObjLabel("p_today_v", x + 18, y + 146, Money(todayAll), todayAll >= 0.0 ? C_GREEN : C_RED, 20, "Segoe UI Semibold");
   ObjLabel("p_today_p", x + w - 18, y + 135, StringFormat("%+.2f%%", pct), todayAll >= 0.0 ? C_GREEN : C_RED, 9, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   ObjLabel("p_today_c", x + w - 18, y + 152, AccountInfoString(ACCOUNT_CURRENCY), C_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER);
   ObjLabel("p_today_r", x + w - 18, y + 176, "Da dong " + Money(g_today) + " | Tha noi " + Money(fl), C_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER);
   //--- thong ke
   int sy = y + 202;
   int tot = g_wins + g_losses;
   ObjLabel("p_s1l", x + 16, sy, "VON (EQUITY)", C_DIM, 7);
   ObjLabel("p_s2l", x + 100, sy, "THANG NAY", C_DIM, 7);
   ObjLabel("p_s3l", x + 176, sy, "TY LE THANG", C_DIM, 7);
   ObjLabel("p_s4l", x + 246, sy, "DD NGAY", C_DIM, 7);
   ObjLabel("p_s1v", x + 16, sy + 13, DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2), C_TXT, 8, "Segoe UI Semibold");
   ObjLabel("p_s2v", x + 100, sy + 13, Money(g_month), g_month >= 0.0 ? C_GREEN : C_RED, 8, "Segoe UI Semibold");
   ObjLabel("p_s3v", x + 176, sy + 13, (tot > 0 ? StringFormat("%.0f%% (%d)", 100.0 * g_wins / tot, tot) : "--"), C_TXT, 8, "Segoe UI Semibold");
   ObjLabel("p_s4v", x + 246, sy + 13, StringFormat("%.1f%%", g_dayMaxDD), g_dayMaxDD > 2.0 ? C_ORANGE : C_TXT, 8, "Segoe UI Semibold");
   //--- bien dong / phien
   int vy = y + 238;
   string vol = (g_ctx.volState < 0 ? "THAP" : (g_ctx.volState > 0 ? "CAO" : "BINH THUONG"));
   color vc = (g_ctx.volState < 0 ? C_DIM : (g_ctx.volState > 0 ? C_ORANGE : C_GREEN));
   ObjLabel("p_vol_l", x + 16, vy, "BIEN DONG", C_DIM, 7);
   ObjLabel("p_vol_v", x + 100, vy - 1, vol + "  " + mid + "  ATR M5 " + DoubleToString(g_ctx.atr, 2), vc, 8, "Segoe UI Semibold");
   ObjLabel("p_ses_l", x + 16, vy + 17, "PHIEN", C_DIM, 7);
   ObjLabel("p_ses_v", x + 100, vy + 16, SessionName() + (InSession() ? "" : "  (ngoai gio)"), ac, 8, "Segoe UI Semibold");
   //--- diem hop luu
   int cy = vy + 38;
   int sB = g_ctx.scoreBuy, sS = g_ctx.scoreSell;
   int sc = IMax(sB, sS);
   int sd = (sB > sS ? 1 : (sS > sB ? -1 : 0));
   ObjLabel("p_sc_l", x + 16, cy, "DIEM HOP LUU", C_DIM, 7);
   ObjRect("p_sc_bg", x + 100, cy + 3, 140, 8, C_LINE, C_LINE);
   color scC = (sd > 0 ? C_GREEN : (sd < 0 ? C_RED : C_DIM));
   ObjRect("p_sc_fg", x + 100, cy + 3, IMax(1, (int)MathRound(140.0 * sc / 100.0)), 8, scC, scC);
   ObjLabel("p_sc_v", x + w - 14, cy - 1, IntegerToString(sc) + " " + Arrow(sd), scC, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   //--- 10 lenh gan nhat
   int ly = cy + 20;
   ObjLabel("p_l10", x + 16, ly, "10 LENH GAN", C_DIM, 7);
   for(int k = 0; k < 10; k++)
     {
      color c = C_LINE;
      if(k < g_nLast)
         c = (g_last10[k] > 0 ? C_GREEN : (g_last10[k] < 0 ? C_RED : C_DIM));
      ObjLabel("p_d" + IntegerToString(k), x + 100 + k * 15, ly - 4, Dot(), c, 11);
     }
   //--- xu huong
   int ty = ly + 20;
   ObjLabel("p_tr_l", x + 16, ty, "XU HUONG", C_DIM, 7);
   ObjLabel("p_tr1", x + 100, ty - 1, "M15 " + Arrow(g_ctx.trM15), StateColor(g_ctx.trM15), 8, "Segoe UI Semibold");
   ObjLabel("p_tr2", x + 160, ty - 1, "H1 " + Arrow(g_ctx.trH1), StateColor(g_ctx.trH1), 8, "Segoe UI Semibold");
   ObjLabel("p_tr3", x + 212, ty - 1, "H4 " + Arrow(g_ctx.trH4), StateColor(g_ctx.trH4), 8, "Segoe UI Semibold");
   //--- chien luoc
   int gy = ty + 24;
   ObjLabel("p_st_h", x + 14, gy, Dot() + " CHIEN LUOC", ac, 8, "Segoe UI Semibold");
   ObjRect("p_st_ln", x + 110, gy + 8, w - 124, 1, C_LINE, C_LINE);
   DrawStratBlock("p_b1", "btnSn", STRAT_SNIPER, "SNIPER  " + mid + "  M5", g_onSniper, x, gy + 18, w);
   DrawStratBlock("p_b2", "btnSh", STRAT_SHOT, "SHOT " + mid + " SCALPING  M5", g_onShot, x, gy + 76, w);
   DrawStratBlock("p_b3", "btnSw", STRAT_SWING, "SWING " + mid + " BAT MOC  M5", g_onSwing, x, gy + 134, w);
   //--- dieu khien
   int ky = gy + 196;
   ObjLabel("p_ct_h", x + 14, ky, Dot() + " DIEU KHIEN", ac, 8, "Segoe UI Semibold");
   ObjRect("p_ct_ln", x + 110, ky + 8, w - 124, 1, C_LINE, C_LINE);
   int by = ky + 18;
   int bw = (w - 20 - 12) / 3;
   ObjButton("btnPause", x + 10, by, bw, 34, (g_paused ? "CHAY TIEP" : "TAM DUNG"), (g_paused ? C'110,80,20' : C_BG2), C_TXT, 8);
   string hrs = (g_sessionsOnly ? StringFormat("GIO %02d-%02d GMT", InpSessionStartGMT, InpSessionEndGMT) : "GIO: 24H");
   ObjButton("btnHours", x + 16 + bw, by, bw, 34, hrs, (g_sessionsOnly ? C'20,70,45' : C_BG2), C_TXT, 7);
   bool conf = (GetTickCount64() < g_closeConfirmUntil);
   ObjButton("btnClose", x + 22 + 2 * bw, by, bw, 34, (conf ? "XAC NHAN?" : "DONG HET"), (conf ? C'170,40,40' : C'70,25,25'), C_TXT, 8);
   int qy = by + 44;
   ObjButton("btnProp", x + 10, qy, 130, 30, (g_prop ? "PROP FIRM: BAT" : "PROP FIRM: TAT"), (g_prop ? C'20,70,110' : C_BG2), C_TXT, 8);
   double used = (g_dayStartEq > 0.0 ? MathMax(0.0, (g_dayStartEq - AccountInfoDouble(ACCOUNT_EQUITY)) / g_dayStartEq * 100.0) : 0.0);
   double dl = EffDailyLoss();
   ObjLabel("p_dr_l", x + 152, qy, "LO NGAY / GIOI HAN", C_DIM, 7);
   ObjLabel("p_dr_v", x + 152, qy + 12, StringFormat("%.1f%% / %s", used, (dl > 0.0 ? DoubleToString(dl, 1) + "%" : "tat")),
            (dl > 0.0 && used > dl * 0.7 ? C_ORANGE : C_TXT), 9, "Segoe UI Semibold");
   //--- muc tieu tuan
   int wy = qy + 42;
   double bal = AccountInfoDouble(ACCOUNT_BALANCE);
   double wpct = (bal - g_week > 0.0 ? g_week / (bal - g_week) * 100.0 : 0.0);
   ObjLabel("p_wk_l", x + 16, wy, "TUAN", C_DIM, 7);
   ObjRect("p_wk_bg", x + 60, wy + 3, 150, 8, C_LINE, C_LINE);
   double frac = (InpWeeklyTargetPct > 0.0 ? MathMax(0.0, MathMin(1.0, wpct / InpWeeklyTargetPct)) : 0.0);
   color wc = (wpct >= InpWeeklyTargetPct && InpWeeklyTargetPct > 0.0 ? C_GOLD : (wpct >= 0.0 ? C_GREEN : C_RED));
   ObjRect("p_wk_fg", x + 60, wy + 3, IMax(1, (int)MathRound(150.0 * frac)), 8, wc, wc);
   ObjLabel("p_wk_v", x + w - 14, wy - 1, StringFormat("%+.2f%% / %.1f%%", wpct, InpWeeklyTargetPct), wc, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   ObjLabel("p_ft", x + w / 2, y + PH - 16, "hoi1986 " + mid + " giao dich co rui ro, khong dam bao loi nhuan", C_DIM, 7, "Segoe UI", ANCHOR_UPPER);
  }

int CtxItem(const string key, const int x, const string text, const color c, const bool bold)
  {
   string font = (bold ? "Segoe UI Semibold" : "Segoe UI");
   ObjLabel(key, x, 4, text, c, 8, font);
   return x + TextW(text, 8, font) + 24;
  }

void DrawContextBar()
  {
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   ObjRect("c_bg", 0, 0, cw, 22, C'8,8,10', C'8,8,10');
   int x = PX + 6;
   x = CtxItem("c0", x, "BOI CANH THI TRUONG", C_GOLD, true);
   string d = Dot() + " ";
   //--- dollar
   string t;
   color c;
   if(!g_ctx.dxyOk)
     {
      t = d + "$ khong co du lieu";
      c = C_DIM;
     }
   else
     {
      string w = (g_ctx.dxyDir == 0 ? "trung tinh" : (g_ctx.dxyDir > 0 ? "manh" : "yeu"));
      t = d + "$ " + Arrow(g_ctx.dxyDir) + " " + w + " " + StringFormat("%+.2f%%", g_ctx.dxyChg) + (g_dxySynth ? " (tinh)" : "");
      c = (g_ctx.dxyDir > 0 ? C_RED : (g_ctx.dxyDir < 0 ? C_GREEN : C_TXT));
     }
   x = CtxItem("c1", x, t, c, false);
   //--- phien A
   x = CtxItem("c2", x, d + AsiaText(), StateColor(g_ctx.asiaState), false);
   //--- NY open
   if(g_ctx.nyReady)
     {
      double dist = (g_tk.bid - g_ctx.nyOpen) / g_pip;
      t = d + "NY OPEN " + Arrow(g_ctx.nySide) + " " + DoubleToString(MathAbs(dist), 0) + " p";
      c = StateColor(g_ctx.nySide);
     }
   else
     {
      t = d + "NY OPEN chua mo (" + TimeToString(ServerToGMT(g_ctx.nyOpenTime), TIME_MINUTES) + " GMT)";
      c = C_DIM;
     }
   x = CtxItem("c3", x, t, c, false);
   //--- SMT
   if(!g_ctx.smtOk)
     {
      t = d + "SMT khong co du lieu";
      c = C_DIM;
     }
   else
      if(g_ctx.smt == 0)
        {
         t = d + "SMT khong phan ky";
         c = C_DIM;
        }
      else
        {
         t = d + "SMT " + Arrow(g_ctx.smt) + " phan ky";
         c = StateColor(g_ctx.smt);
        }
   x = CtxItem("c4", x, t, c, false);
   //--- ADR
   string room = (g_ctx.adrPct >= 100.0 ? "HET BIEN" : (g_ctx.adrPct >= 60.0 ? "CON IT" : "CON NHIEU"));
   c = (g_ctx.adrPct >= 100.0 ? C_ORANGE : (g_ctx.adrPct >= 60.0 ? C_GOLD : C_GREEN));
   x = CtxItem("c5", x, d + StringFormat("ADR %.0f%% - ", g_ctx.adrPct) + room, c, false);
  }

void DrawBottomBar()
  {
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS);
   ObjRect("bb_bg", 0, ch - 20, cw, 20, C'8,8,10', C'8,8,10');
   ObjLabel("bb_l", PX + 6, ch - 17, EA_NAME, C_GOLD, 8, "Segoe UI Semibold");
   ObjLabel("bb_m", cw / 2, ch - 17, "BASKET ENGINE " + Mid() + " SNIPER " + Mid() + " SHOT " + Mid() + " SWING", C_DIM, 7, "Segoe UI", ANCHOR_UPPER);
   ObjLabel("bb_r", cw - 10, ch - 17, "Magic " + IntegerToString((long)InpMagic), C_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER);
  }

void DrawWatermark()
  {
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS);
   int cx = PX + PW + (cw - PX - PW) / 2;
   ObjLabel("wm1", cx, ch / 2 - 20, g_sym, C'30,30,36', 44, "Arial Black", ANCHOR_CENTER);
   ObjLabel("wm2", cx, ch / 2 + 22, SessionName() + "  " + Mid() + "  M5", C'34,34,40', 14, "Segoe UI Semibold", ANCHOR_CENTER);
   ObjectSetInteger(0, OBJ_PFX + "wm1", OBJPROP_BACK, true);
   ObjectSetInteger(0, OBJ_PFX + "wm2", OBJPROP_BACK, true);
  }

void DrawTag()
  {
   if(g_tk.bid <= 0.0)
      return;
   datetime t = (datetime)((long)TimeCurrent() + 3L * PeriodSeconds(PERIOD_CURRENT));
   double todayAll = g_today + FloatingAll();
   string a = OBJ_PFX + "tagA";
   string b = OBJ_PFX + "tagB";
   if(ObjectFind(0, a) < 0)
     {
      ObjectCreate(0, a, OBJ_TEXT, 0, t, g_tk.bid);
      ObjectSetInteger(0, a, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, a, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, a, OBJPROP_HIDDEN, true);
      ObjectSetString(0, a, OBJPROP_FONT, "Segoe UI Semibold");
      ObjectSetInteger(0, a, OBJPROP_FONTSIZE, 10);
     }
   if(ObjectFind(0, b) < 0)
     {
      ObjectCreate(0, b, OBJ_TEXT, 0, t, g_tk.bid);
      ObjectSetInteger(0, b, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);
      ObjectSetInteger(0, b, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, b, OBJPROP_HIDDEN, true);
      ObjectSetString(0, b, OBJPROP_FONT, "Segoe UI");
      ObjectSetInteger(0, b, OBJPROP_FONTSIZE, 7);
     }
   ObjectMove(0, a, 0, t, g_tk.bid);
   ObjectMove(0, b, 0, t, g_tk.bid);
   ObjectSetString(0, a, OBJPROP_TEXT, "HOM NAY " + Money(todayAll) + " " + AccountInfoString(ACCOUNT_CURRENCY));
   ObjectSetInteger(0, a, OBJPROP_COLOR, todayAll >= 0.0 ? C_GREEN : C_RED);
   string st = (ArraySize(g_b) > 0 ? "Dang giu " + IntegerToString(ArraySize(g_b)) + " ro" : (g_arm.active ? "San sang vao lenh" : "Dang tim diem vao"));
   ObjectSetString(0, b, OBJPROP_TEXT, st + " " + Mid() + " " + SessionName());
   ObjectSetInteger(0, b, OBJPROP_COLOR, C_DIM);
  }

void DrawPopup()
  {
   string bg = OBJ_PFX + "pop_bg";
   string tx = OBJ_PFX + "pop_tx";
   if(g_popText == "" || GetTickCount64() > g_popUntilMs)
     {
      ObjectDelete(0, bg);
      ObjectDelete(0, tx);
      return;
     }
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int tw = TextW(g_popText, 9, "Segoe UI Semibold") + 40;
   int x = PX + PW + 20;
   int room = cw - x - 20;
   if(room > tw)
      x += (room - tw) / 2;
   ObjRect("pop_bg", x, 34, tw, 28, C'20,20,24', g_popClr);
   ObjLabel("pop_tx", x + tw / 2, 48, g_popText, g_popClr, 9, "Segoe UI Semibold", ANCHOR_CENTER);
  }

void ApplyChartStyle()
  {
   ChartSetInteger(0, CHART_MODE, CHART_CANDLES);
   ChartSetInteger(0, CHART_SHOW_GRID, false);
   ChartSetInteger(0, CHART_COLOR_BACKGROUND, C'12,12,14');
   ChartSetInteger(0, CHART_COLOR_FOREGROUND, C'140,140,145');
   ChartSetInteger(0, CHART_COLOR_GRID, C'28,28,32');
   ChartSetInteger(0, CHART_COLOR_CHART_UP, Accent());
   ChartSetInteger(0, CHART_COLOR_CHART_DOWN, C'130,130,135');
   ChartSetInteger(0, CHART_COLOR_CANDLE_BULL, Accent());
   ChartSetInteger(0, CHART_COLOR_CANDLE_BEAR, C'38,38,42');
   ChartSetInteger(0, CHART_COLOR_CHART_LINE, C'130,130,135');
   ChartSetInteger(0, CHART_COLOR_BID, C'90,90,95');
   ChartSetInteger(0, CHART_COLOR_ASK, C'60,60,65');
   ChartSetInteger(0, CHART_COLOR_STOP_LEVEL, C_RED);
   ChartSetInteger(0, CHART_SHOW_ONE_CLICK, false);
   ChartSetInteger(0, CHART_SHOW_OHLC, false);
   ChartSetInteger(0, CHART_SHIFT, true);
   ChartSetInteger(0, CHART_FOREGROUND, false);
  }

void RefreshVisuals(const bool force)
  {
   if(!g_draw)
      return;
   ulong now = GetTickCount64();
   ulong period = (g_tester ? 300 : 500);
   if(!force && now - g_lastVisMs < period)
      return;
   g_lastVisMs = now;
   if(force || now - g_lastCtxMs >= 2000)
     {
      g_lastCtxMs = now;
      LightContext();
     }
   if(g_statsDirty || now - g_lastStatsMs >= 5000)
      UpdateStats();
   DrawPanel();
   if(InpContextBar)
      DrawContextBar();
   if(InpBottomBar)
      DrawBottomBar();
   if(InpWatermark)
      DrawWatermark();
   if(InpTradeLines)
      DrawBasketLines();
   DrawTag();
   DrawPopup();
   ChartRedraw(0);
  }

//+------------------------------------------------------------------+
//| Trang thai nut panel (luu khi chay live)                          |
//+------------------------------------------------------------------+
void SaveToggles()
  {
   if(g_tester)
      return;
   GvSet("tSn", g_onSniper ? 1 : 0);
   GvSet("tSh", g_onShot ? 1 : 0);
   GvSet("tSw", g_onSwing ? 1 : 0);
   GvSet("tSes", g_sessionsOnly ? 1 : 0);
   GvSet("tPause", g_paused ? 1 : 0);
   GvSet("tProp", g_prop ? 1 : 0);
  }

void LoadToggles()
  {
   g_onSniper     = InpSniperOn;
   g_onShot       = InpShotOn;
   g_onSwing      = InpSwingOn;
   g_sessionsOnly = InpSessionsOnly;
   g_paused       = false;
   g_prop         = InpPropFirmMode;
   if(g_tester)
      return;
   if(InpResetPanelState)
     {
      SaveToggles();
      return;
     }
   if(GlobalVariableCheck(GvName("tSn")))
     {
      g_onSniper     = (GvGet("tSn", 0) > 0.5);
      g_onShot       = (GvGet("tSh", 1) > 0.5);
      g_onSwing      = (GvGet("tSw", 1) > 0.5);
      g_sessionsOnly = (GvGet("tSes", 1) > 0.5);
      g_paused       = (GvGet("tPause", 0) > 0.5);
      g_prop         = (GvGet("tProp", 0) > 0.5) || InpPropFirmMode;
     }
  }

//+------------------------------------------------------------------+
//| SU KIEN                                                           |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_sym      = _Symbol;
   g_digits   = (int)SymbolInfoInteger(g_sym, SYMBOL_DIGITS);
   g_point    = SymbolInfoDouble(g_sym, SYMBOL_POINT);
   g_tickSize = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_SIZE);
   if(g_tickSize <= 0.0)
      g_tickSize = g_point;
   DetectSymbolKind();
   g_pip = DetectPip();
   if(g_pip < g_tickSize)
      g_pip = g_tickSize;
   g_tester  = (MQLInfoInteger(MQL_TESTER) != 0);
   g_visual  = (MQLInfoInteger(MQL_VISUAL_MODE) != 0);
   g_draw    = (!g_tester || g_visual);
   g_netting = (AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
   g_gvp     = "XSB_" + IntegerToString((long)InpMagic) + "_" + g_sym + "_";

   //--- kiem tra tham so
   if(InpTP1R <= 0.0 || InpTP2R <= 0.0 || InpTP3R <= 0.0 || InpTradesShot < 1 || InpTradesShot > 10 ||
      InpTradesSwing < 1 || InpTradesSwing > 10 || InpShotSLMinPips <= 0.0 || InpShotSLMaxPips < InpShotSLMinPips ||
      InpSwingSLMinPips <= 0.0 || InpSwingSLMaxPips < InpSwingSLMinPips || InpTrendFast < 2 || InpTrendSlow <= InpTrendFast ||
      InpSessionStartGMT < 0 || InpSessionStartGMT > 23 || InpSessionEndGMT < 0 || InpSessionEndGMT > 24 ||
      InpAsiaStartGMT < 0 || InpAsiaStartGMT > 23 || InpAsiaEndGMT < 0 || InpAsiaEndGMT > 23)
     {
      Print("[XSB] Tham so khong hop le: TP x R > 0, so lenh 1-10, SL min <= max, EMA nhanh < cham, gio 0-23");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpVTPOn && (InpVTPStartPrice <= 0.0 || InpVTPTrailPrice <= 0.0 || InpVTPStartBTC <= 0.0 || InpVTPTrailBTC <= 0.0))
     {
      Print("[XSB] TP ao: muc bat va khoang bam phai > 0");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpShotMaxClampPct < 0.0 || InpShotSLMinATR < 0.0 || InpMaxATRRatio < 0.0 || InpMaxTotalOpenRiskPct < 0.0 ||
      InpMaxLossBasketsDay < 0 || InpMaxLossPerStratDay < 0)
     {
      Print("[XSB] Tham so chong SL khong duoc am");
      return INIT_PARAMETERS_INCORRECT;
     }

   //--- chi bao
   hATR5 = iATR(g_sym, PERIOD_M5, 14);
   hE20  = iMA(g_sym, PERIOD_M5, 20, 0, MODE_EMA, PRICE_CLOSE);
   hE50  = iMA(g_sym, PERIOD_M5, 50, 0, MODE_EMA, PRICE_CLOSE);
   hF15  = iMA(g_sym, PERIOD_M15, InpTrendFast, 0, MODE_EMA, PRICE_CLOSE);
   hS15  = iMA(g_sym, PERIOD_M15, InpTrendSlow, 0, MODE_EMA, PRICE_CLOSE);
   hFH1  = iMA(g_sym, PERIOD_H1, InpTrendFast, 0, MODE_EMA, PRICE_CLOSE);
   hSH1  = iMA(g_sym, PERIOD_H1, InpTrendSlow, 0, MODE_EMA, PRICE_CLOSE);
   hFH4  = iMA(g_sym, PERIOD_H4, InpTrendFast, 0, MODE_EMA, PRICE_CLOSE);
   hSH4  = iMA(g_sym, PERIOD_H4, InpTrendSlow, 0, MODE_EMA, PRICE_CLOSE);
   if(hATR5 == INVALID_HANDLE || hE20 == INVALID_HANDLE || hE50 == INVALID_HANDLE || hF15 == INVALID_HANDLE ||
      hS15 == INVALID_HANDLE || hFH1 == INVALID_HANDLE || hSH1 == INVALID_HANDLE || hFH4 == INVALID_HANDLE || hSH4 == INVALID_HANDLE)
     {
      Print("[XSB] Khong tao duoc chi bao");
      return INIT_FAILED;
     }

   ZeroMemory(g_ctx);
   ZeroMemory(g_arm);
   ZeroMemory(g_tk);
   ArrayInitialize(g_todaySt, 0.0);
   ArrayInitialize(g_last10, 0);
   ArrayResize(g_blocks, 0);
   ArrayResize(g_used, 0);
   ArrayResize(g_mod, 0);
   ArrayResize(g_drawn, 0);
   g_dayKey = -1;
   g_lastBar = 0;
   g_offKey = -1;

   if(g_tester)
      GlobalVariablesDeleteAll(g_gvp);   // moi lan backtest bat dau sach
   LoadToggles();
   InitIntermarket();
   LoadBaskets();

   //--- so du ban dau cho gioi han lo tong
   g_initBal = InpInitialBalance;
   if(g_initBal <= 0.0)
     {
      g_initBal = GvGet("init", 0.0);
      if(g_initBal <= 0.0)
        {
         g_initBal = AccountInfoDouble(ACCOUNT_BALANCE);
         GvSet("init", g_initBal);
        }
     }
   g_totalStop = (!g_tester && GvGet("totStop", 0) > 0.5);

   SymbolInfoTick(g_sym, g_tk);
   CheckNewDay();
   UpdateContext();

   if(g_draw)
     {
      if(InpApplyChartStyle)
         ApplyChartStyle();
      RefreshVisuals(true);
     }
   if(!g_tester)
      EventSetTimer(1);

   PrintFormat("[XSB] %s v%s | %s | pip=%s | %s | GMT%+d | DXY=%s | SMT=%s | phi/lot=%.2f | ro dang mo=%d",
               EA_NAME, EA_VERSION, g_sym, DoubleToString(g_pip, g_digits), (g_netting ? "NETTING" : "HEDGING"),
               ServerGMTOffset() / 3600, (g_dxySym != "" ? g_dxySym : (g_dxySynth ? "tong hop" : "khong")),
               (g_smtSym != "" ? g_smtSym : "khong"), g_commPerLot, ArraySize(g_b));
   if(!g_isGold && InpGoldOnly)
      Print("[XSB] Luu y: symbol khong phai vang -> SHOT/SWING tat (InpGoldOnly). SNIPER van chay.");
   if(g_netting)
      Print("[XSB] Tai khoan NETTING: moi ro la 1 lenh gop, TP1/TP2 duoc chot tung phan.");
   g_ready = true;
   return INIT_SUCCEEDED;
  }

void ReleaseHandle(int &h)
  {
   if(h != INVALID_HANDLE)
      IndicatorRelease(h);
   h = INVALID_HANDLE;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0, OBJ_PFX);
   ReleaseHandle(hATR5);
   ReleaseHandle(hE20);
   ReleaseHandle(hE50);
   ReleaseHandle(hF15);
   ReleaseHandle(hS15);
   ReleaseHandle(hFH1);
   ReleaseHandle(hSH1);
   ReleaseHandle(hFH4);
   ReleaseHandle(hSH4);
   ChartRedraw(0);
  }

void OnTick()
  {
   if(!g_ready)
      return;
   if(!SymbolInfoTick(g_sym, g_tk))
      return;
   if(g_tk.bid <= 0.0 || g_tk.ask <= 0.0)
      return;
   CheckNewDay();
   g_beLock = BELock();
   ManageBaskets();
   CheckGuards();
   datetime t0 = iTime(g_sym, PERIOD_M5, 0);
   bool newBar = (t0 != 0 && t0 != g_lastBar);
   if(newBar || (!g_ctx.ok && NowMs() - g_lastCtxTryMs >= 1000))
     {
      if(newBar)
         g_lastBar = t0;
      PurgeZones(g_blocks);
      PurgeZones(g_used);
      UpdateContext();
      if(g_ctx.ok && newBar)
        {
         EvaluateSniper();
         EvaluateSwing();
         EvaluateShot();
        }
      if(g_draw)
         DrawLevels();
     }
   TryShotTrigger();
   RefreshVisuals(false);
  }

void OnTimer()
  {
   if(!g_ready || g_tester)
      return;
   SymbolInfoTick(g_sym, g_tk);
   RefreshVisuals(false);
  }

void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
  {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD)
      return;
   if(trans.symbol != g_sym)
      return;
   ulong d = trans.deal;
   if(d == 0 || !HistoryDealSelect(d))
      return;
   if((ulong)HistoryDealGetInteger(d, DEAL_MAGIC) != InpMagic)
      return;
   g_statsDirty = true;
   long entry = HistoryDealGetInteger(d, DEAL_ENTRY);
   if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_OUT_BY && entry != DEAL_ENTRY_INOUT)
      return;
   long pid = HistoryDealGetInteger(d, DEAL_POSITION_ID);
   double net = HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_COMMISSION) +
                HistoryDealGetDouble(d, DEAL_SWAP) + HistoryDealGetDouble(d, DEAL_FEE);
   double price = HistoryDealGetDouble(d, DEAL_PRICE);
   double vol = HistoryDealGetDouble(d, DEAL_VOLUME);
   datetime t = (datetime)HistoryDealGetInteger(d, DEAL_TIME);
   int kind = 0;
   int id = MapLookup(pid, kind);
   int bi = FindBasket(id);
   int strat = (bi >= 0 ? g_b[bi].strat : 0);
   // lenh dong: BUY dong = deal SELL
   int dir = (HistoryDealGetInteger(d, DEAL_TYPE) == DEAL_TYPE_SELL ? 1 : -1);
   CsvWrite("CLOSE", strat, id, (ulong)pid, dir, vol, price, 0.0, 0.0, net, HistoryDealGetString(d, DEAL_COMMENT));
   Sound(net >= 0.0 ? "news.wav" : "stops.wav");
   if(g_draw && InpTradeArrows)
      DrawCloseResult(d, t, price, net);
  }

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      RefreshVisuals(true);
      return;
     }
   if(id != CHARTEVENT_OBJECT_CLICK)
      return;
   if(StringFind(sparam, OBJ_PFX) != 0)
      return;
   string k = StringSubstr(sparam, StringLen(OBJ_PFX));
   if(k == "btnSn")
      g_onSniper = !g_onSniper;
   else
      if(k == "btnSh")
        {
         g_onShot = !g_onShot;
         if(!g_onShot)
            g_arm.active = false;
        }
      else
         if(k == "btnSw")
            g_onSwing = !g_onSwing;
         else
            if(k == "btnPause")
              {
               g_paused = !g_paused;
               if(g_paused)
                  g_arm.active = false;
              }
            else
               if(k == "btnHours")
                  g_sessionsOnly = !g_sessionsOnly;
               else
                  if(k == "btnProp")
                     g_prop = !g_prop;
                  else
                     if(k == "btnClose")
                       {
                        ulong now = GetTickCount64();
                        if(now < g_closeConfirmUntil)
                          {
                           g_closeConfirmUntil = 0;
                           g_arm.active = false;
                           CloseAllOwn("panel");
                           Notify("DA GUI LENH DONG TAT CA LENH CUA EA", C_ORANGE);
                          }
                        else
                           g_closeConfirmUntil = now + 4000;
                       }
                     else
                        return;
   SaveToggles();
   ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
   RefreshVisuals(true);
  }
//+------------------------------------------------------------------+
