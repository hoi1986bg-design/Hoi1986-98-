//+------------------------------------------------------------------+
//|                                               SwingStatsBot.mq5   |
//|                                                        hoi1986   |
//|                                                                  |
//| BOT 3 KHUNG M15 / M30 / H1 ĐÃ TÍCH HỢP SẴN CHỈ BÁO                |
//| "Swing Statistics Full Suite". Chỉ cần MỘT file .ex5 này: không  |
//| cần file chỉ báo, không cần bật "Allow DLL imports".             |
//|                                                                  |
//| BỘ CHỈ BÁO BÊN TRONG (đối chiếu từng sóng với chỉ báo gốc)        |
//|  - ZigZag theo ATR: giá quay đầu 2.0 x ATR(14) thì chốt đỉnh/đáy |
//|    và bắt đầu SÓNG MỚI. Chỉ xác nhận khi nến đã đóng.            |
//|  - 300 sóng gần nhất cho ra P50, P75, P90 (độ dài sóng), trung   |
//|    vị số nến, độ hồi, xác suất kéo tới P75/P90.                  |
//|  - Mục tiêu: P50/P75/P90 tính từ chân sóng hiện tại.             |
//|                                                                  |
//| LUẬT VÀO LỆNH: đúng theo con số chỉ báo in trên chart            |
//|  - Số XANH hiện ở ĐỈNH: SELL.   Số ĐỎ hiện ở ĐÁY: BUY.           |
//|  - Con số chỉ hiện khi giá đã quay đầu đủ 2 x ATR và nến đã đóng,|
//|    bot vào ngay lúc đó. Mỗi khung M15 / M30 / H1 một lệnh riêng. |
//|  - Có thể lọc bớt: 3 khung cùng chiều, hoặc thêm sóng hồi ngắn.  |
//|                                                                  |
//| QUẢN LÝ LỆNH (ăn ngắn)                                           |
//|  - SL ẢO tại đúng đỉnh/đáy của con số. Không gửi SL/TP lên sàn;  |
//|    đường SL ẢO vẫn hiện trên chart của bạn.                      |
//|  - Lãi +1.5 giá: khóa lãi, kéo mức chốt bám theo giá.            |
//|  - Khung đó hiện số ngược lại: đóng lệnh, vào chiều mới.         |
//|  - Kiểu BÁM SÓNG: chốt một phần tại P90, giữ tới sóng ngược.     |
//|                                                                  |
//| Chạy mọi sàn: tự nhận hậu tố symbol, số lẻ, kiểu khớp lệnh,      |
//| stops/freeze level, lot min/step, tài khoản USD/CENT/ECN,        |
//| Hedging và Netting.                                              |
//+------------------------------------------------------------------+
#property copyright   "hoi1986"
#property version     "1.11"
#property description "Bot 3 khung M15, M30, H1 đã tích hợp sẵn bộ chỉ báo Swing Statistics Full Suite."
#property description "Không cần file chỉ báo, không cần bật DLL. Số xanh ở đỉnh: SELL. Số đỏ ở đáy: BUY. SL ảo, khóa lãi từ 1.5 giá."
#property description "Gắn vào MỘT chart vàng (khung nào cũng được) và bật Algo Trading."

#define EA_NAME    "SWING STATS BOT"
#define EA_VERSION "1.11"
#define PFX        "SSB_"
#define NTF        3
#define MIN_SWINGS 30

//--- lý do đóng lệnh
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
#define C_GREEN  C'52,211,153'
#define C_RED    C'248,113,113'
#define C_ORANGE C'240,170,40'
#define C_GOLD   C'251,191,36'
#define C_VIOLET C'167,139,250'
#define C_BLUE   C'96,182,255'

#define PW 330
#define IW 246

enum ENUM_FILTER
  {
   FILTER_FULL = 0, // CHẶT: 3 khung cùng chiều + sóng hồi ngắn
   FILTER_TF   = 1, // 3 KHUNG: chỉ cần 3 khung cùng chiều
   FILTER_OFF  = 2  // MỌI ĐỈNH ĐÁY: xanh SELL, đỏ BUY (tick thật: LỖ)
  };

enum ENUM_LOCK
  {
   LOCK_WAVE  = 0,  // BÁM SÓNG: chạm TP1 thì dời về hòa vốn, giữ tới sóng ngược
   LOCK_WIDE  = 1,  // BÁM RỘNG: thêm kéo SL cách đỉnh lãi 5 ATR
   LOCK_TIGHT = 2   // KHÓA +1.5 GIÁ: ăn ngắn, khóa lãi rồi bám sát giá
  };

enum ENUM_TPL
  {
   TPL_NONE = 0,    // Không dùng
   TPL_P50  = 1,    // P50 của chỉ báo
   TPL_P75  = 2,    // P75 của chỉ báo
   TPL_P90  = 3     // P90 của chỉ báo
  };

input group "=== 1. KHUNG GIỜ VÀ CHIỀU VÀO LỆNH ==="
input bool   InpM15               = true;   // Vào lệnh theo khung M15
input bool   InpM30               = true;   // Vào lệnh theo khung M30
input bool   InpH1                = true;   // Vào lệnh theo khung H1
input bool   InpAllowBuy          = true;   // Cho phép BUY
input bool   InpAllowSell         = true;   // Cho phép SELL
input ENUM_FILTER InpFilter       = FILTER_OFF; // Vào lệnh theo
input double InpPullbackX         = 1.0;    // Sóng hồi tối đa = x lần trung vị số nến (lọc CHẶT)
input double InpMinRetrace        = 0.0;    // Sóng mới phải hồi ít nhất % sóng trước (0 = tắt)
input int    InpMaxEntryDelayMin  = 5;      // Chỉ vào trong N phút đầu nến mới
input double InpMaxRunATR         = 0.3;    // Chờ nếu giá đã chạy xa giá đóng nến > x ATR (0 = tắt)
input bool   InpCloseOnOpposite   = true;   // Có sóng ngược chiều hợp lệ: đóng lệnh đang giữ

input group "=== 2. THAM SỐ CHỈ BÁO (giống hệt chỉ báo gốc) ==="
input double InpZigAtr            = 2.0;    // ZigZag: giá quay đầu bao nhiêu x ATR
input int    InpSwings            = 300;    // Số sóng dùng để thống kê
input int    InpAtrPeriod         = 14;     // Chu kỳ ATR
input int    InpMaxBarsCalc       = 3000;   // Số nến tính mỗi khung

input group "=== 3. SL ẢO ==="
input double InpSLBufferATR       = 0.0;    // Đệm SL ngoài chân sóng (x ATR, 0 = đúng chân sóng)
input double InpMaxSLATR          = 0.0;    // Ép SL ảo không rộng hơn x ATR (0 = không ép)
input double InpMaxSLGia          = 0.0;    // Ép SL ảo không rộng hơn N GIÁ (0 = không ép)
input bool   InpEmergencySL       = false;  // Đặt thêm SL CỨU HỘ thật trên sàn (sàn sẽ nhìn thấy)
input double InpEmergencyMult     = 1.5;    // SL cứu hộ = x lần khoảng SL ảo

input group "=== 4. CHỐT LỜI VÀ KHÓA LÃI ==="
input ENUM_LOCK InpLockMode       = LOCK_TIGHT; // Kiểu giữ lãi
input ENUM_TPL  InpTP1Level       = TPL_P90; // TP1: chốt một phần tại
input double InpTP1ClosePct       = 50.0;   // TP1: chốt % lot (0 = chỉ dời SL về hòa vốn)
input ENUM_TPL  InpTP2Level       = TPL_NONE; // TP2: chốt hết tại (Không dùng = giữ tới sóng ngược)
input bool   InpRealTP            = false;  // Đặt TP2 thật trên sàn (sàn sẽ nhìn thấy)
input double InpLockStart         = 1.5;    // Bắt đầu kéo SL khi lãi bao nhiêu GIÁ (vàng: 1 giá = 1$)
input double InpLockMin           = 0.3;    // Hòa vốn / khóa lãi giữ ít nhất bao nhiêu GIÁ
input double InpWideATR           = 5.0;    // BÁM RỘNG: cách đỉnh lãi x ATR
input double InpTightATR          = 0.0;    // KHÓA +1.5 GIÁ: mức chốt cách đỉnh lãi x ATR...
input double InpTightGia          = 0.5;    // ...và ít nhất bao nhiêu GIÁ
input bool   InpLockRealSL        = false;  // Khi đã khóa lãi: đặt SL thật trên sàn ở mức hòa vốn (sàn sẽ nhìn thấy)
input double InpPriceUnit         = 0.0;    // 1 "giá" = bao nhiêu đơn vị giá (0 = tự động: vàng 1)

input group "=== 5. VỐN VÀ BẢO VỆ ==="
input double InpRiskPct           = 0.25;   // Rủi ro mỗi lệnh, % vốn (0 = lot cố định)
input double InpFixedLot          = 0.01;   // Lot cố định khi Rủi ro = 0
input bool   InpAllowMinLot       = true;   // Rủi ro không đủ lot tối thiểu: vẫn mở lot tối thiểu...
input double InpMaxMinLotRiskPct  = 2.0;    // ...nhưng bỏ lệnh nếu 1 SL > % vốn này
input double InpMaxTotalRiskPct   = 6.0;    // Tổng rủi ro các lệnh đang mở, tối đa % vốn (0 = tắt)
input int    InpMaxTrades         = 3;      // Số lệnh mở cùng lúc tối đa (mỗi khung 1 lệnh)
input double InpMaxDailyLossPct   = 5.0;    // Lỗ tối đa trong ngày, % vốn: đóng hết, nghỉ đến mai (0 = tắt)
input int    InpMaxLossTradesDay  = 4;      // Thua N lệnh trong ngày: nghỉ đến mai (0 = tắt)
input double InpMaxSpread         = 0.8;    // Spread tối đa để vào lệnh (GIÁ)
input double InpMaxSpreadSL       = 10.0;   // Spread tối đa bằng % khoảng SL (0 = tắt)
input double InpCommissionPerLot  = -1.0;   // Phí 2 chiều / 1 lot (tiền tài khoản). -1 = tự tính từ lịch sử
input bool   InpFridayClose       = true;   // Tối thứ Sáu: đóng lệnh, không giữ qua cuối tuần
input int    InpFridayHourGMT     = 20;     // Giờ GMT đóng thứ Sáu
input int    InpServerGMT         = 99;     // Giờ server = GMT+? (99 = tự nhận)
input bool   InpNewsFilter        = false;  // Không vào lệnh quanh tin mạnh USD (chỉ khi chạy thật)
input int    InpNewsBeforeMin     = 30;     // Số phút trước tin
input int    InpNewsAfterMin      = 30;     // Số phút sau tin

input group "=== 6. HIỂN THỊ VÀ KHÁC ==="
input bool   InpPanel             = true;   // Hiện bảng điều khiển của bot
input bool   InpShowIndicator     = true;   // Vẽ chỉ báo lên chart (zigzag, P50/P75/P90, bảng thống kê)
input int    InpDrawSwings        = 40;     // Số sóng vẽ trên chart
input ulong  InpMagic             = 20261226; // Magic number (M15 +15, M30 +30, H1 +60)
input double InpSlippage          = 0.3;    // Trượt giá tối đa (GIÁ)
input bool   InpSounds            = true;   // Âm thanh
input bool   InpPush              = false;  // Gửi thông báo về điện thoại (MetaQuotes ID)
input bool   InpWriteCSV          = true;   // Ghi nhật ký CSV vào MQL5\Files

//+------------------------------------------------------------------+
//| Dữ liệu                                                          |
//+------------------------------------------------------------------+
const ENUM_TIMEFRAMES TFS[NTF] = {PERIOD_M15, PERIOD_M30, PERIOD_H1};
const string          TFN[NTF] = {"M15", "M30", "H1"};
const int             TFM[NTF] = {15, 30, 60};        // cộng vào magic

struct SPiv                 // một đỉnh / đáy của ZigZag
  {
   int      i;              // thứ tự nến
   datetime t;
   double   p;
   int      s;              // +1 đỉnh, -1 đáy
   int      cf;             // nến xác nhận
   datetime cft;
   double   ca;             // ATR tại nến xác nhận
  };

struct SSig                 // sóng mới vừa được xác nhận
  {
   datetime bar;            // giờ mở của nến xác nhận
   int      dir;            // +1 sóng tăng, -1 sóng giảm
   double   close;
   double   atr;
   double   sl;             // chân sóng = đỉnh/đáy vừa in số
   double   sz;             // con số của đỉnh/đáy đó (cỡ sóng vừa xong)
   double   lv[4];          // [1] P50, [2] P75, [3] P90
   int      pb;             // số nến của sóng hồi vừa xong
   double   mb;             // trung vị số nến
   double   retr;           // sóng mới / sóng trước
   double   ratio;          // sóng mới / trung vị cùng chiều
  };

struct STrade
  {
   bool     on;
   bool     seen;       // đã thấy vị thế trên sàn
   ulong    ticket;
   long     posId;
   int      dir;        // +1 BUY, -1 SELL
   double   entry;
   datetime sig;        // giờ nến tín hiệu
   double   sl;         // SL ảo (giá), chỉ kéo theo chiều có lợi
   double   t1;         // TP1 (giá, 0 = không dùng)
   double   t2;         // TP2 (giá, 0 = giữ tới sóng ngược)
   double   atr;        // ATR của khung lúc vào lệnh
   double   peak;       // lãi lớn nhất đã đạt (đơn vị giá)
   bool     locked;     // SL ảo đã ở vùng có lãi
   double   lockLv;     // SL ảo tính từ entry (đơn vị giá, + là có lãi)
   bool     done1;
   bool     realMoved;  // SL thật đã về mức hòa vốn
   int      why;        // lý do đang đóng (0 = không)
   double   lots0;
   ulong    openMs;
   int      mv;         // số lần SL ảo đã dời
   double   lv0;        // mức khóa lãi đầu tiên (tính từ entry)
   double   lvLog;      // mức SL ảo đã ghi nhật ký gần nhất
   datetime tOpen;      // giờ server lúc mở lệnh
  };

string   g_sym = "";
int      g_digits = 0;
double   g_point = 0.0;
double   g_tick = 0.0;
double   g_unit = 1.0;      // 1 "giá"
bool     g_netting = false;
bool     g_tester = false;
bool     g_draw = true;
double   g_barPx = 8.0;     // bề rộng một nến trên chart (điểm ảnh)
bool     g_ready = false;
string   g_gvp = "";
MqlTick  g_tk;
STrade   g_t[NTF];
SSig     g_pend[NTF];           // sóng mới đang chờ vào lệnh
bool     g_pendOn[NTF];
bool     g_judged[NTF];         // đã xét bộ lọc
datetime g_pendTo[NTF];         // hạn vào lệnh
datetime g_sigDone[NTF];        // nến tín hiệu đã xử lý xong
string   g_wait[NTF];           // đang chờ điều kiện gì
string   g_log[5];              // nhật ký ngắn trên bảng
color    g_logC[5];

int      g_off = 0;               // giờ server - GMT (giây)
bool     g_offOk = false;
int      g_offBad = 0;
datetime g_offBar = 0;

bool     g_tf[NTF];
bool     g_buy = true;
bool     g_sell = true;
bool     g_paused = false;
bool     g_info = true;
int      g_filter = FILTER_FULL;
int      g_lock = LOCK_WAVE;

ENUM_ORDER_TYPE_FILLING g_fill = ORDER_FILLING_FOK;
bool     g_fillOk = false;
ulong    g_nextOpenMs = 0;
ulong    g_nextClose[NTF];
ulong    g_nextMod[NTF];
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
string   g_state = "";            // kết quả tự kiểm tra
color    g_stateC = C_DIM;
bool     g_stateOk = false;
ulong    g_stateMs = 0;
int      g_width = 0;             // bề rộng chart
int      g_shiftOld = -1;         // khoảng đẩy nến trước khi gắn bot
double   g_shiftSize = 20.0;
string   g_objN[];                // object đã vẽ
string   g_objK[];                // nội dung đã vẽ
bool     g_drawn = false;
bool     g_orig = false;          // chart đã có chỉ báo gốc
int      g_suiteRev = -1;
datetime g_news[];
datetime g_newsLoaded = 0;

//+------------------------------------------------------------------+
//| Tiện ích                                                         |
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

//+------------------------------------------------------------------+
//| BỘ CHỈ BÁO: tính y như Swing Statistics gốc                      |
//+------------------------------------------------------------------+
//--- phân vị kiểu chỉ báo gốc: mảng đã xếp tăng dần, lấy phần tử floor((n-1)*p + 0.5)
double Pick(const double &v[], const double p)
  {
   int n = ArraySize(v);
   return (n > 0 ? v[(int)MathFloor((n - 1) * p + 0.5)] : 0.0);
  }

class CSuite
  {
public:
   int      k;              // khung thứ mấy
   int      sec;
   bool     ok;
   string   msg;
   int      rev;            // tăng mỗi khi có nến mới / nạp lại
   datetime last;           // nến đã đóng cuối cùng
   datetime cur;            // nến đang chạy
   ulong    firstMs;
   ulong    retryMs;
   int      n;              // số nến đang giữ, tính cả nến đang chạy
   //--- ZigZag theo nến đã đóng
   SPiv     pv[];
   int      npv;
   int      dir;            // chiều sóng hiện tại
   double   ext;            // đỉnh / đáy xa nhất của sóng hiện tại
   datetime extT;
   double   close;
   double   atr;            // ATR nến đã đóng cuối
   //--- thống kê
   int      ns;             // số sóng thống kê
   double   szs[];          // cỡ các sóng, xếp tăng dần
   double   p50, p75, p90;
   double   medAtr;         // trung vị cỡ sóng theo ATR
   double   medBars;
   double   sd[2][4];       // [0] sóng tăng, [1] sóng giảm: P50, P75, P90, số nến
   int      hist[9];        // phân bố cỡ sóng theo ATR
   int      rb[7];          // phân bố độ hồi
   int      rn;
   double   prior;          // cỡ sóng trước
   //--- sóng mới xác nhận tại nến đã đóng cuối cùng
   bool     hasSig;
   SSig     sig;
   //--- trực tiếp theo nến đang chạy (chỉ để hiển thị)
   double   lx;
   datetime lxT;
   double   lAtr;

private:
   double   m_sum13;        // tổng TR của (chu kỳ - 1) nến đã đóng cuối
   double   m_pc;

   void Push(const int i, const datetime t, const double p, const int s, const int cf, const datetime cft, const double ca)
     {
      ArrayResize(pv, npv + 1, 512);
      pv[npv].i = i;
      pv[npv].t = t;
      pv[npv].p = p;
      pv[npv].s = s;
      pv[npv].cf = cf;
      pv[npv].cft = cft;
      pv[npv].ca = ca;
      npv++;
     }

   void Clear()
     {
      ArrayResize(pv, 0, 512);
      ArrayResize(szs, 0, 512);
      npv = 0;
      n = 0;
      dir = 0;
      ext = 0.0;
      extT = 0;
      close = 0.0;
      atr = 0.0;
      ns = 0;
      p50 = p75 = p90 = 0.0;
      medAtr = 0.0;
      medBars = 0.0;
      ArrayInitialize(sd, 0.0);
      ArrayInitialize(hist, 0);
      ArrayInitialize(rb, 0);
      rn = 0;
      prior = 0.0;
      hasSig = false;
      ZeroMemory(sig);
      lx = 0.0;
      lxT = 0;
      lAtr = 0.0;
      m_sum13 = 0.0;
      m_pc = 0.0;
     }

   //--- r[0..c-1], nến cuối đang chạy
   void Calc(const MqlRates &r[], const int c)
     {
      Clear();
      n = c;
      const int ap = InpAtrPeriod;
      double tr[], a[];
      ArrayResize(tr, c);
      ArrayResize(a, c);
      tr[0] = 0.0;
      a[0] = 0.0;
      double sum = 0.0;
      for(int i = 1; i < c - 1; i++)
        {
         tr[i] = MathMax(r[i].high, r[i - 1].close) - MathMin(r[i].low, r[i - 1].close);
         sum += tr[i];
         if(i > ap)
            sum -= tr[i - ap];
         a[i] = (i >= ap ? sum / ap : 0.0);
        }
      for(int i = c - ap; i < c - 1; i++)
         m_sum13 += tr[i];
      m_pc = r[c - 2].close;

      int s0 = MathMax(ap, c - InpMaxBarsCalc);
      dir = (r[s0].close >= r[s0].open ? 1 : -1);
      Push(s0, r[s0].time, (dir > 0 ? r[s0].low : r[s0].high), -dir, s0, r[s0].time, a[s0]);
      ext = (dir > 0 ? r[s0].high : r[s0].low);
      int ie = s0;
      for(int i = s0 + 1; i < c - 1; i++)
        {
         double turn = InpZigAtr * a[i];
         if(dir > 0)
           {
            if(r[i].high >= ext)
              {
               ext = r[i].high;
               ie = i;
              }
            else
               if(ext - r[i].low >= turn)
                 {
                  Push(ie, r[ie].time, ext, 1, i, r[i].time, a[i]);
                  dir = -1;
                  ext = r[i].low;
                  ie = i;
                 }
           }
         else
           {
            if(r[i].low <= ext)
              {
               ext = r[i].low;
               ie = i;
              }
            else
               if(r[i].high - ext >= turn)
                 {
                  Push(ie, r[ie].time, ext, -1, i, r[i].time, a[i]);
                  dir = 1;
                  ext = r[i].high;
                  ie = i;
                 }
           }
        }
      extT = r[ie].time;
      close = r[c - 2].close;
      atr = a[c - 2];
      lx = ext;
      lxT = extT;
      lAtr = atr;
      Stats();
      if(npv > 1 && ns >= MIN_SWINGS && pv[npv - 1].cf == c - 2)
        {
         double up = (dir > 0 ? sd[0][0] : sd[1][0]), size = MathAbs(ext - pv[npv - 1].p);
         hasSig = true;
         sig.bar = r[c - 2].time;
         sig.dir = dir;
         sig.close = close;
         sig.atr = atr;
         sig.sl = pv[npv - 1].p;
         sig.sz = prior;
         sig.lv[0] = 0.0;
         sig.lv[1] = sig.sl + dir * p50;
         sig.lv[2] = sig.sl + dir * p75;
         sig.lv[3] = sig.sl + dir * p90;
         sig.pb = pv[npv - 1].i - pv[npv - 2].i;
         sig.mb = medBars;
         sig.retr = (prior > 0.0 ? size / prior : 0.0);
         sig.ratio = (up > 0.0 ? size / up : 0.0);
        }
     }

   //--- thống kê trên các sóng đã xong gần nhất (tối đa InpSwings)
   void Stats()
     {
      ns = MathMin(npv - 1, InpSwings);
      if(ns < 1)
        {
         ns = 0;
         return;
        }
      double ra[], br[], u[], ub[], d[], db[];
      ArrayResize(szs, ns);
      ArrayResize(ra, ns);
      ArrayResize(br, ns);
      ArrayResize(u, ns);
      ArrayResize(ub, ns);
      ArrayResize(d, ns);
      ArrayResize(db, ns);
      int nu = 0, nd = 0;
      for(int q = 0; q < ns; q++)
        {
         int j = npv - ns + q;                       // sóng kết thúc tại pv[j]
         double s = MathAbs(pv[j].p - pv[j - 1].p), b = pv[j].i - pv[j - 1].i;
         szs[q] = s;
         br[q] = b;
         ra[q] = (pv[j].ca > 0.0 ? s / pv[j].ca : 0.0);
         hist[(int)MathMin(8.0, MathFloor(ra[q]))]++;
         if(pv[j].s > 0)
           {
            u[nu] = s;
            ub[nu++] = b;
           }
         else
           {
            d[nd] = s;
            db[nd++] = b;
           }
         if(j >= 2)
           {
            double pr = MathAbs(pv[j - 1].p - pv[j - 2].p);
            double x = (pr > 0.0 ? s / pr : 9.0);
            int z = (x < 0.382 ? 0 : (x < 0.5 ? 1 : (x < 0.618 ? 2 : (x < 0.786 ? 3 : (x < 1.0 ? 4 : (x < 1.618 ? 5 : 6))))));
            rb[z]++;
            rn++;
           }
        }
      prior = szs[ns - 1];
      ArrayResize(u, nu);
      ArrayResize(ub, nu);
      ArrayResize(d, nd);
      ArrayResize(db, nd);
      ArraySort(szs);
      ArraySort(ra);
      ArraySort(br);
      ArraySort(u);
      ArraySort(ub);
      ArraySort(d);
      ArraySort(db);
      p50 = Pick(szs, 0.50);
      p75 = Pick(szs, 0.75);
      p90 = Pick(szs, 0.90);
      medAtr = Pick(ra, 0.50);
      medBars = Pick(br, 0.50);
      sd[0][0] = Pick(u, 0.50);
      sd[0][1] = Pick(u, 0.75);
      sd[0][2] = Pick(u, 0.90);
      sd[0][3] = Pick(ub, 0.50);
      sd[1][0] = Pick(d, 0.50);
      sd[1][1] = Pick(d, 0.75);
      sd[1][2] = Pick(d, 0.90);
      sd[1][3] = Pick(db, 0.50);
     }

public:
   void Reset(const int kk)
     {
      k = kk;
      sec = PeriodSeconds(TFS[kk]);
      ok = false;
      msg = "đang tải";
      last = 0;
      cur = 0;
      firstMs = 0;
      retryMs = 0;
      rev = 0;
      Clear();
     }

   bool Load()
     {
      if(firstMs == 0)
         firstMs = NowMs();
      retryMs = NowMs() + 1000;
      int full = InpMaxBarsCalc + InpAtrPeriod + 2;
      int total = Bars(g_sym, TFS[k]);
      //--- lần đầu gắn bot MT5 còn đang tải lịch sử: chờ tối đa 30 giây
      bool young = (!g_tester && !ok && total < full && NowMs() - firstMs < 30000);
      int want = MathMin(total, full);
      MqlRates r[];
      int c = (want > 0 ? CopyRates(g_sym, TFS[k], 0, want, r) : 0);
      if(c < want || c < 8 * InpAtrPeriod || young)
        {
         msg = "đang tải";
         return false;
        }
      if(ok && r[c - 1].time == cur)
         return false;                      // dữ liệu khung này chưa kịp cập nhật
      bool first = !ok;
      Calc(r, c);
      last = r[c - 2].time;
      cur = r[c - 1].time;
      ok = true;
      msg = "";
      rev++;
      if(first)
         PrintFormat("[SSB] %s: nạp %d nến, %d sóng, P50 %s P75 %s P90 %s, trung vị %.0f nến", TFN[k], c, ns, Px(p50), Px(p75), Px(p90), medBars);
      return true;
     }

   //--- gọi mỗi tick; true = vừa có nến mới đóng
   bool Update()
     {
      if(ok)
        {
         datetime b0 = iTime(g_sym, TFS[k], 0);
         if(b0 == 0 || b0 == cur)
            return false;
        }
      else
         if(NowMs() < retryMs)
            return false;
      return Load();
     }

   //--- số liệu đã tính tới nến đang chạy chưa
   bool Fresh() const { return (ok && (long)cur + sec > (long)TimeCurrent()); }

   //--- sóng hiện tại theo nến đang chạy: chỉ kéo dài, không đảo chiều
   void Live()
     {
      if(!ok)
         return;
      MqlRates r[];
      if(CopyRates(g_sym, TFS[k], 0, 1, r) != 1 || r[0].time != cur)
         return;
      lx = ext;
      lxT = extT;
      if((dir > 0 && r[0].high > ext) || (dir < 0 && r[0].low < ext))      // bằng nhau thì giữ mốc cũ, như chỉ báo gốc
        {
         lx = (dir > 0 ? r[0].high : r[0].low);
         lxT = cur;
        }
      lAtr = (m_sum13 + MathMax(r[0].high, m_pc) - MathMin(r[0].low, m_pc)) / InpAtrPeriod;
     }

   double Size() const  { return (npv > 0 ? MathAbs(lx - pv[npv - 1].p) : 0.0); }
   int    BarsNow() const { return (npv > 0 ? n - 1 - pv[npv - 1].i : 0); }
   double Ratio() const { double m = sd[dir > 0 ? 0 : 1][0]; return (m > 0.0 ? Size() / m : 0.0); }
   double Level(const int q) const { return (npv > 0 ? pv[npv - 1].p + dir * (q == 1 ? p50 : (q == 2 ? p75 : p90)) : 0.0); }
   //--- % số sóng nhỏ hơn sóng hiện tại
   double Longer() const
     {
      double s = Size();
      int m = 0;
      while(m < ns && szs[m] < s)
         m++;
      return (ns > 0 ? 100.0 * m / ns : 0.0);
     }
   //--- xác suất sóng hiện tại kéo tới mức x
   double Odds(const double x) const
     {
      double s = Size();
      int ge = 0, gx = 0;
      for(int i = 0; i < ns; i++)
        {
         if(szs[i] >= s)
            ge++;
         if(szs[i] >= x)
            gx++;
        }
      return (ge > 0 ? MathMin(100.0, 100.0 * gx / ge) : 100.0);
     }
  };

CSuite g_s[NTF];

//+------------------------------------------------------------------+
//| Bộ lọc sóng                                                      |
//+------------------------------------------------------------------+
string WaveName(const int d) { return (d > 0 ? "TĂNG" : (d < 0 ? "GIẢM" : "-")); }

string FilterName(const int m)
  {
   return (m == FILTER_FULL ? "CHẶT" : (m == FILTER_TF ? "3 KHUNG" : "MỌI ĐỈNH ĐÁY"));
  }

string LockName(const int m)
  {
   return (m == LOCK_WAVE ? "BÁM SÓNG" : (m == LOCK_WIDE ? "BÁM RỘNG" : "KHÓA +" + DoubleToString(InpLockStart, 1) + " GIÁ"));
  }

//--- MỌI ĐỈNH ĐÁY: mỗi khung tự vào theo con số của khung đó, không xét khung khác (Netting chỉ giữ được 1 lệnh)
bool Separate() { return (g_filter == FILTER_OFF && !g_netting); }

//--- "đỉnh 383p" / "đáy 154p" của tín hiệu
string TagName(const SSig &s) { return (s.dir < 0 ? "đỉnh " : "đáy ") + DoubleToString(s.sz / (g_unit * 0.1), 0) + "p"; }

//--- số liệu của cả 3 khung đã theo kịp giá hiện tại chưa
bool AllFresh(string &why)
  {
   for(int w = 0; w < NTF; w++)
      if(!g_s[w].Fresh())
        {
         why = "chờ dữ liệu khung " + TFN[w];
         return false;
        }
   return true;
  }

//--- 3 khung cùng chiều: +1 tăng, -1 giảm, 0 chưa
int Aligned()
  {
   int d = g_s[0].dir;
   for(int w = 0; w < NTF; w++)
      if(!g_s[w].ok || g_s[w].dir != d)
         return 0;
   return d;
  }

bool FilterOk(const SSig &s, string &why)
  {
   if(g_filter != FILTER_OFF)
      for(int w = NTF - 1; w >= 0; w--)
         if(g_s[w].dir != s.dir)
           {
            why = "sóng " + TFN[w] + " đang " + WaveName(g_s[w].dir);
            return false;
           }
   if(g_filter == FILTER_FULL && InpPullbackX > 0.0 && s.pb > InpPullbackX * s.mb)
     {
      why = StringFormat("sóng hồi dài %d nến (trung vị %.0f)", s.pb, s.mb);
      return false;
     }
   if(InpMinRetrace > 0.0 && s.retr * 100.0 < InpMinRetrace)
     {
      why = StringFormat("mới hồi %.0f%% sóng trước", s.retr * 100.0);
      return false;
     }
   return true;
  }

ulong  MagicOf(const int k)  { return InpMagic + (ulong)TFM[k]; }
int    SlotOf(const ulong m)
  {
   for(int k = 0; k < NTF; k++)
      if(MagicOf(k) == m)
         return k;
   return -1;
  }

string WhyName(const int w)
  {
   switch(w)
     {
      case WHY_SL:     return "SL ẢO";
      case WHY_LOCK:   return "KHÓA LÃI";
      case WHY_TP2:    return "TP2";
      case WHY_FLIP:   return "SÓNG NGƯỢC";
      case WHY_FRIDAY: return "THỨ SÁU";
      case WHY_DAY:    return "GIỚI HẠN NGÀY";
      case WHY_HAND:   return "NÚT ĐÓNG";
     }
   return "";
  }

//--- lý do đóng, chỉ ghi trong nhật ký của bot (không gửi lên sàn)
string WhyTag(const int w)
  {
   const string t[8] = {"", "SL", "LOCK", "TP2", "FLIP", "FRI", "DAY", "HAND"};
   return (w >= 0 && w < 8 ? t[w] : "");
  }

string GvName(const string n) { return g_gvp + n; }
double GvGet(const string n, const double def)
  {
   string s = GvName(n);
   return (GlobalVariableCheck(s) ? GlobalVariableGet(s) : def);
  }
void GvSet(const string n, const double v) { GlobalVariableSet(GvName(n), v); }
string Sk(const int k, const string n) { return TFN[k] + "_" + n; }

//--- 1 "giá" theo loại symbol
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

//+------------------------------------------------------------------+
//| Giờ server so với GMT                                            |
//+------------------------------------------------------------------+
//--- giờ mùa hè của Mỹ (giờ nghỉ của thị trường vàng/ngoại hối theo New York)
bool UsDst(const datetime utc)
  {
   MqlDateTime s;
   TimeToStruct(utc, s);
   if(s.mon < 3 || s.mon > 11)
      return false;
   if(s.mon > 3 && s.mon < 11)
      return true;
   int sun = s.day - s.day_of_week;          // ngày Chủ nhật gần nhất (<= hôm nay)
   if(s.mon == 3)
      return (sun > 14 || (sun >= 8 && (s.day_of_week > 0 || s.hour >= 7)));
   return !(sun > 7 || (sun >= 1 && (s.day_of_week > 0 || s.hour >= 6)));
  }

//--- nhận giờ server từ khoảng nghỉ cuối tuần trong lịch sử (dùng trong Strategy Tester,
//--- vì ở đó TimeGMT() luôn bằng giờ server). false = không đủ dữ liệu.
bool DetectOffset(int &off)
  {
   MqlRates r[];
   int c = CopyRates(g_sym, PERIOD_H1, 0, 1600, r);
   int vote[2] = {0, 0}, best[2] = {99, 99}, seen = 0;
   for(int i = c - 1; i > 0 && seen < 10; i--)
     {
      long gap = (long)r[i].time - (long)r[i - 1].time;
      if(gap < 40 * 3600 || gap > 60 * 3600)
         continue;
      int oc = 99, oo[2] = {99, 99};
      for(int h = -12; h <= 14; h++)
        {
         MqlDateTime a, b;
         datetime ua = (datetime)((long)r[i - 1].time - h * 3600), ub = (datetime)((long)r[i].time - h * 3600);
         TimeToStruct(ua, a);
         TimeToStruct(ub, b);
         if(a.day_of_week == 5 && a.hour == (UsDst(ua) ? 20 : 21))
            oc = h;
         for(int q = 0; q < 2; q++)          // mở cửa Chủ nhật 17h (ngoại hối) hoặc 18h (vàng) giờ New York
            if(b.day_of_week == 0 && b.hour == (UsDst(ub) ? 21 : 22) + q)
               oo[q] = h;
        }
      for(int q = 0; q < 2; q++)
        {
         if(oo[q] == 99)
            continue;
         if(best[q] == 99)
            best[q] = oo[q];
         if(oo[q] == oc)
            vote[q]++;
        }
      seen++;
     }
   int q = (vote[1] >= vote[0] ? 1 : 0);
   if(vote[q] == 0 || best[q] == 99)
      return false;
   off = best[q] * 3600;
   return true;
  }

int WantOffset()
  {
   if(InpServerGMT >= -12 && InpServerGMT <= 14)
      return InpServerGMT * 3600;
   if(g_tester)
     {
      int o = 0;
      if(DetectOffset(o))
         return o;
      return (UsDst(TimeCurrent()) ? 3 : 2) * 3600;   // đa số sàn: GMT+2, mùa hè GMT+3
     }
   return (int)(MathRound((double)((long)TimeCurrent() - (long)TimeGMT()) / 3600.0) * 3600.0);
  }

void GmtNow(MqlDateTime &s) { TimeToStruct((datetime)((long)TimeCurrent() - g_off), s); }

bool IsFridayStop()
  {
   if(!InpFridayClose || !g_offOk)         // chưa biết giờ GMT thì chưa quyết định
      return false;
   MqlDateTime s;
   GmtNow(s);
   return (s.day_of_week == 5 && s.hour >= InpFridayHourGMT);
  }

//+------------------------------------------------------------------+
//| Khối lượng / phí                                                 |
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

//--- tiền lỗ (tiền tài khoản: USD, CENT...) của 1 lot khi giá chạy ngược dist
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
//| Nhật ký / thông báo                                              |
//+------------------------------------------------------------------+
void Log(const string msg, const color c = C_DIM)
  {
   for(int i = ArraySize(g_log) - 1; i > 0; i--)
     {
      g_log[i] = g_log[i - 1];
      g_logC[i] = g_logC[i - 1];
     }
   g_log[0] = TimeToString(TimeCurrent(), TIME_MINUTES) + " " + msg;
   g_logC[0] = c;
   Print("[SSB] ", msg);
  }

void Notify(const string msg, const color c)
  {
   Log(msg, c);
   if(InpPush && !g_tester)
      SendNotification(EA_NAME + " " + g_sym + ": " + msg);
  }

void Snd(const string f)
  {
   if(InpSounds && !g_tester)
      PlaySound(f);
  }

void Csv(const int k, const string ev, const int dir, const double lots, const double price, const double sl,
         const double t1, const double t2, const double profit, const string note)
  {
   if(!InpWriteCSV || MQLInfoInteger(MQL_OPTIMIZATION) != 0)
      return;
   string s = g_sym;
   StringReplace(s, "/", "_");
   StringReplace(s, "\\", "_");
   string fn = "SwingStatsBot_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "_" + s + ".csv";
   int h = FileOpen(fn, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ, ',', CP_UTF8);
   if(h == INVALID_HANDLE)
      return;
   bool empty = (FileSize(h) == 0);
   FileSeek(h, 0, SEEK_END);
   if(empty)
      FileWrite(h, "time", "tf", "event", "type", "lots", "price", "sl_ao", "tp1", "tp2", "profit", "note");
   FileWrite(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS), TFN[k], ev, (dir > 0 ? "buy" : (dir < 0 ? "sell" : "")),
             DoubleToString(lots, VolDigits()), Px(price), Px(sl), Px(t1), Px(t2), DoubleToString(profit, 2), note);
   FileClose(h);
  }

//+------------------------------------------------------------------+
//| Gửi lệnh (tự thử FOK/IOC/RETURN)                                 |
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

//--- sàn từ chối: nghỉ một lúc rồi thử lại
ulong Backoff(const uint rc)
  {
   ulong wait = 1000;
   if(rc == TRADE_RETCODE_TOO_MANY_REQUESTS || rc == TRADE_RETCODE_CONNECTION || rc == TRADE_RETCODE_TIMEOUT || rc == TRADE_RETCODE_LOCKED)
      wait = 3000;
   if(rc == TRADE_RETCODE_SERVER_DISABLES_AT || rc == TRADE_RETCODE_CLIENT_DISABLES_AT)
      wait = 10000;
   if(rc == TRADE_RETCODE_MARKET_CLOSED || rc == TRADE_RETCODE_TRADE_DISABLED || rc == TRADE_RETCODE_NO_MONEY)
      wait = 30000;
   return NowMs() + wait;
  }

ulong SlipPoints() { return (ulong)MathMax(0.0, MathRound(InpSlippage * g_unit / g_point)); }

bool OpenMarket(const int k, const int dir, const double lots, const double sl, const double tp, long &posId, double &fill, string &err)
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
   req.magic     = MagicOf(k);
   req.comment   = "SSB " + TFN[k] + " " + DirName(dir);
   req.type_time = ORDER_TIME_GTC;
   req.sl        = sl;
   req.tp        = tp;
   bool ok = SendDeal(req, res);
   if(!ok && res.retcode == TRADE_RETCODE_INVALID_STOPS)
     {
      // sàn ECN không nhận SL/TP lúc mở: mở trước, SyncRealStops() đặt sau
      req.sl = 0.0;
      req.tp = 0.0;
      ok = SendDeal(req, res);
     }
   if(!ok)
     {
      err = StringFormat("sàn từ chối %u %s", res.retcode, res.comment);
      g_nextOpenMs = Backoff(res.retcode);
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

bool CloseVolume(const int k, const ulong ticket, const int dir, const double vol, const string why)
  {
   if(NowMs() < g_nextClose[k])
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
   req.magic     = MagicOf(k);
   req.comment   = "SSB " + TFN[k];            // không cho sàn biết lý do đóng
   if(SendDeal(req, res))
      return true;
   Log(StringFormat("%s đóng lệnh (%s) chưa được: %u %s", TFN[k], why, res.retcode, res.comment), C_RED);
   g_nextClose[k] = Backoff(res.retcode);
   return false;
  }

bool ModifyStops(const int k, const ulong ticket, const double sl, const double tp)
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
   req.magic    = MagicOf(k);
   if(OrderSend(req, res) && IsDone(res.retcode))
      return true;
   PrintFormat("[SSB] %s đặt SL/TP trên sàn thất bại: %u %s", TFN[k], res.retcode, res.comment);
   return false;
  }

//+------------------------------------------------------------------+
//| Tin tức                                                          |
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
         why = "tin mạnh USD lúc " + TimeToString(g_news[i], TIME_MINUTES);
         return true;
        }
   return false;
  }

//+------------------------------------------------------------------+
//| Lưu / khôi phục lệnh (tắt máy, đổi khung, khởi động lại)          |
//+------------------------------------------------------------------+
void SaveTrade(const int k)
  {
   GvSet(Sk(k, "tk"), (double)g_t[k].ticket);
   GvSet(Sk(k, "sg"), (double)(long)g_t[k].sig);
   GvSet(Sk(k, "sl"), g_t[k].sl);
   GvSet(Sk(k, "t1"), g_t[k].t1);
   GvSet(Sk(k, "t2"), g_t[k].t2);
   GvSet(Sk(k, "at"), g_t[k].atr);
   GvSet(Sk(k, "pk"), g_t[k].peak);
   GvSet(Sk(k, "lk"), (g_t[k].locked ? 1.0 : 0.0));
   GvSet(Sk(k, "lv"), g_t[k].lockLv);
   GvSet(Sk(k, "d1"), (g_t[k].done1 ? 1.0 : 0.0));
   GvSet(Sk(k, "rm"), (g_t[k].realMoved ? 1.0 : 0.0));
   GvSet(Sk(k, "l0"), g_t[k].lots0);
   GvSet(Sk(k, "wy"), (double)g_t[k].why);
   GvSet(Sk(k, "mv"), (double)g_t[k].mv);
   GvSet(Sk(k, "l1"), g_t[k].lv0);
  }

ulong FindOwn(const int k)
  {
   ulong mg = MagicOf(k);
   for(int p = PositionsTotal() - 1; p >= 0; p--)
     {
      ulong t = PositionGetTicket(p);
      if(t == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) == g_sym && (ulong)PositionGetInteger(POSITION_MAGIC) == mg)
         return t;
     }
   return 0;
  }

//--- tài khoản Netting chỉ giữ 1 vị thế mỗi symbol: lệnh bot sẽ bị gộp vào lệnh tay / EA khác
bool NettingBusy()
  {
   if(!g_netting)
      return false;
   for(int p = PositionsTotal() - 1; p >= 0; p--)
      if(PositionGetTicket(p) != 0 && PositionGetString(POSITION_SYMBOL) == g_sym && SlotOf((ulong)PositionGetInteger(POSITION_MAGIC)) < 0)
         return true;
   return false;
  }

int OpenCount()
  {
   int n = 0;
   for(int k = 0; k < NTF; k++)
      if(g_t[k].on)
         n++;
   return n;
  }

//--- SL ảo của tín hiệu: chân sóng, cộng đệm / ép theo tham số
double SignalSL(const SSig &s)
  {
   double sl = s.sl - s.dir * InpSLBufferATR * s.atr;
   if(InpMaxSLATR > 0.0 && s.dir * (s.close - sl) > InpMaxSLATR * s.atr)
      sl = s.close - s.dir * InpMaxSLATR * s.atr;
   if(InpMaxSLGia > 0.0 && s.dir * (s.close - sl) > InpMaxSLGia * g_unit)
      sl = s.close - s.dir * InpMaxSLGia * g_unit;
   return NormPrice(sl);
  }

//--- mục tiêu P50/P75/P90. Mức đã bị giá vượt qua thì lấy mức kế tiếp, hết mức = 0
double Target(const SSig &s, const int level, const double price)
  {
   if(level == TPL_NONE)
      return 0.0;
   for(int q = level; q <= 3; q++)
      if(s.dir * (s.lv[q] - price) > 0.1 * s.atr)
         return NormPrice(s.lv[q]);
   return 0.0;
  }

//--- gọi khi vị thế đã được chọn (FindOwn)
void AdoptPosition(const int k, const ulong tk)
  {
   int dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1);
   ZeroMemory(g_t[k]);
   g_t[k].on = true;
   g_t[k].seen = true;
   g_t[k].ticket = tk;
   g_t[k].posId = PositionGetInteger(POSITION_IDENTIFIER);
   g_t[k].dir = dir;
   g_t[k].entry = PositionGetDouble(POSITION_PRICE_OPEN);
   g_t[k].lots0 = PositionGetDouble(POSITION_VOLUME);
   g_t[k].openMs = NowMs();
   g_t[k].tOpen = (datetime)PositionGetInteger(POSITION_TIME);
   if((ulong)GvGet(Sk(k, "tk"), 0) == tk && GvGet(Sk(k, "sl"), 0) > 0.0)
     {
      g_t[k].sig = (datetime)(long)GvGet(Sk(k, "sg"), 0);
      g_t[k].sl = GvGet(Sk(k, "sl"), 0);
      g_t[k].t1 = GvGet(Sk(k, "t1"), 0);
      g_t[k].t2 = GvGet(Sk(k, "t2"), 0);
      g_t[k].atr = GvGet(Sk(k, "at"), 0);
      g_t[k].peak = GvGet(Sk(k, "pk"), 0);
      g_t[k].locked = (GvGet(Sk(k, "lk"), 0) > 0.5);
      g_t[k].lockLv = GvGet(Sk(k, "lv"), 0);
      g_t[k].done1 = (GvGet(Sk(k, "d1"), 0) > 0.5);
      g_t[k].realMoved = (GvGet(Sk(k, "rm"), 0) > 0.5);
      g_t[k].lots0 = GvGet(Sk(k, "l0"), g_t[k].lots0);
      g_t[k].why = (int)GvGet(Sk(k, "wy"), 0);
      g_t[k].mv = (int)GvGet(Sk(k, "mv"), 0);
      g_t[k].lv0 = GvGet(Sk(k, "l1"), g_t[k].lockLv);
      g_t[k].lvLog = g_t[k].lockLv;
      Log(StringFormat("%s nhận lại %s #%I64u, SL ảo %s", TFN[k], DirName(dir), tk, Px(g_t[k].sl)));
      return;
     }
   //--- mất dữ liệu lưu: lấy lại chân sóng của chỉ báo, không hợp thì tính theo ATR
   if(!g_s[k].ok || g_s[k].atr <= 0.0)
     {
      g_t[k].on = false;                    // chưa có dữ liệu: thử lại ở tick sau
      return;
     }
   double e = g_t[k].entry, a = g_s[k].atr, base = g_s[k].pv[g_s[k].npv - 1].p;
   if(g_s[k].dir != dir || dir * (e - base) < 0.5 * a)
      base = e - dir * 2.5 * a;
   g_t[k].atr = a;
   g_t[k].sl = NormPrice(base);
   double lv[4];
   lv[0] = 0.0;
   lv[1] = base + dir * g_s[k].p50;
   lv[2] = base + dir * g_s[k].p75;
   lv[3] = base + dir * g_s[k].p90;
   g_t[k].t1 = (InpTP1Level != TPL_NONE && dir * (lv[(int)InpTP1Level] - e) > 0.0 ? NormPrice(lv[(int)InpTP1Level]) : 0.0);
   g_t[k].t2 = (InpTP2Level != TPL_NONE && dir * (lv[(int)InpTP2Level] - e) > 0.0 ? NormPrice(lv[(int)InpTP2Level]) : 0.0);
   g_t[k].done1 = (g_t[k].t1 <= 0.0);
   g_t[k].lockLv = dir * (g_t[k].sl - e);
   SaveTrade(k);
   Log(StringFormat("%s không có dữ liệu lưu, tính lại SL ảo %s cho #%I64u", TFN[k], Px(g_t[k].sl), tk), C_ORANGE);
  }

void FinalizeTrade(const int k)
  {
   double net = 0.0, px = (g_t[k].dir > 0 ? g_tk.bid : g_tk.ask);
   long rs = -1;
   if(HistorySelectByPosition(g_t[k].posId))
      for(int i = 0; i < HistoryDealsTotal(); i++)
        {
         ulong d = HistoryDealGetTicket(i);
         net += HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_SWAP) +
                HistoryDealGetDouble(d, DEAL_COMMISSION) + HistoryDealGetDouble(d, DEAL_FEE);
         if(HistoryDealGetInteger(d, DEAL_ENTRY) != DEAL_ENTRY_IN)
           {
            rs = HistoryDealGetInteger(d, DEAL_REASON);
            px = HistoryDealGetDouble(d, DEAL_PRICE);
           }
        }
   string why = WhyName(g_t[k].why);
   if(rs == DEAL_REASON_SL)
      why = (g_t[k].realMoved ? "SL thật tại mức hòa vốn" : "SL CỨU HỘ trên sàn");
   else
      if(rs == DEAL_REASON_TP)
         why = "TP2 trên sàn";
      else
         if(why == "")
            why = "đóng tay / sàn đóng";
   string how = (g_t[k].why == WHY_LOCK ? StringFormat("KHÓA %s, dời %d lần", Gia(g_t[k].lockLv), g_t[k].mv) : why);
   DrawTrace(k, px, net);
   Notify(StringFormat("%s ĐÓNG %s %s: %s (đỉnh %s)", TFN[k], DirName(g_t[k].dir), Money(net), how, Gia(g_t[k].peak)),
          (net >= 0.0 ? C_GREEN : C_RED));
   Csv(k, "CLOSE", g_t[k].dir, g_t[k].lots0, (g_t[k].dir > 0 ? g_tk.bid : g_tk.ask), g_t[k].sl, g_t[k].t1, g_t[k].t2, net, why);
   Snd(net >= 0.0 ? "news.wav" : "stops.wav");
   ZeroMemory(g_t[k]);
   GvSet(Sk(k, "tk"), 0.0);
   g_statsDirty = true;
  }

//+------------------------------------------------------------------+
//| Quản lý lệnh đang mở                                             |
//+------------------------------------------------------------------+
//--- mức hòa vốn: đủ bù phí, ít nhất InpLockMin giá
double LockMinPrice()
  {
   return MathMax(InpLockMin * g_unit, CommissionPrice() + g_tick);
  }

//--- kéo SL ảo tới mức lv (tính từ entry). Không bao giờ nới ra
bool DragSL(const int k, const double lv)
  {
   int d = g_t[k].dir;
   double s = NormPrice(g_t[k].entry + d * lv);
   if(d * (s - g_t[k].sl) <= g_tick * 0.5)
      return false;
   double old = g_t[k].lockLv;
   g_t[k].sl = s;
   g_t[k].lockLv = d * (s - g_t[k].entry);
   if(g_t[k].mv == 0)
      g_t[k].lvLog = old;
   g_t[k].mv++;
   if(!g_t[k].locked && g_t[k].lockLv >= LockMinPrice() - g_tick)
     {
      g_t[k].locked = true;
      g_t[k].lv0 = g_t[k].lockLv;
      g_t[k].lvLog = g_t[k].lockLv;
      Notify(StringFormat("%s KHÓA LÃI %s: lãi %s giá, SL ảo dời tới %s (%s)", TFN[k], DirName(d), Gia(g_t[k].peak), Px(s), Gia(g_t[k].lockLv)), C_GOLD);
     }
   else
      if(g_t[k].lockLv - g_t[k].lvLog >= MathMax(0.5 * g_unit, 0.25 * (g_t[k].peak - g_t[k].lockLv)))
        {
         g_t[k].lvLog = g_t[k].lockLv;
         Log(StringFormat("%s %s SL ảo bám giá, dời tới %s (%s giá)", TFN[k], DirName(d), Px(s), Gia(g_t[k].lockLv)), (g_t[k].locked ? C_GOLD : C_TXT));
        }
   return true;
  }

//--- SL cứu hộ / TP2 thật trên sàn
//--- SL thật đang có trên sàn có phải do bot đặt (bản cũ, hoặc lúc bật SL cứu hộ)? SL bạn tự đặt tay thì không đụng tới
bool OwnRealSL(const int k, const double cur)
  {
   double e = g_t[k].entry, r = (g_t[k].lockLv < 0.0 ? -g_t[k].lockLv : 0.0);
   if(MathAbs(cur - (e + g_t[k].dir * LockMinPrice())) <= 2.0 * g_tick)
      return true;
   return (r > 0.0 && MathAbs(g_t[k].dir * (e - cur) - InpEmergencyMult * r) <= 0.1 * r);
  }

void SyncRealStops(const int k, const double cp)
  {
   if(NowMs() < g_nextMod[k] || g_t[k].why != WHY_NONE)
      return;
   int d = g_t[k].dir;
   double curSL = PositionGetDouble(POSITION_SL), curTP = PositionGetDouble(POSITION_TP);
   double wantSL = curSL, wantTP = curTP;
   if(InpEmergencySL && curSL <= 0.0)
      wantSL = NormPrice(g_t[k].entry - d * InpEmergencyMult * (g_t[k].lockLv < 0.0 ? -g_t[k].lockLv : 2.5 * g_t[k].atr));
   if(InpLockRealSL && g_t[k].locked && !g_t[k].realMoved)
      wantSL = NormPrice(g_t[k].entry + d * LockMinPrice());
   if(!InpEmergencySL && !InpLockRealSL && curSL > 0.0 && OwnRealSL(k, curSL))
      wantSL = 0.0;                         // không để sàn thấy SL: gỡ SL thật bot đã đặt trước đây
   if(!InpRealTP && curTP > 0.0 && MathAbs(curTP - g_t[k].t2) <= 2.0 * g_tick)
      wantTP = 0.0;
   if(InpRealTP && g_t[k].t2 > 0.0 && curTP <= 0.0)
      wantTP = g_t[k].t2;
   bool chSL = (MathAbs(wantSL - curSL) > g_tick * 0.5), chTP = (MathAbs(wantTP - curTP) > g_tick * 0.5);
   if(!chSL && !chTP)
      return;
   double gap = MathMax(StopsDist(), FreezeDist()) + g_tick;
   //--- SL/TP đang có nằm quá sát giá: sàn sẽ từ chối mọi lần sửa, chờ giá đi xa
   if((curTP > 0.0 && d * (curTP - cp) < gap) || (curSL > 0.0 && d * (cp - curSL) < gap))
      return;
   if(chSL && wantSL > 0.0 && d * (cp - wantSL) < gap)
     {
      wantSL = curSL;
      chSL = false;
     }
   if(chTP && wantTP > 0.0 && d * (wantTP - cp) < gap)
     {
      wantTP = curTP;
      chTP = false;
     }
   if(!chSL && !chTP)
      return;
   g_nextMod[k] = NowMs() + 1000;
   if(ModifyStops(k, g_t[k].ticket, wantSL, wantTP))
     {
      if(chSL && wantSL <= 0.0)
         Log(TFN[k] + " đã gỡ SL thật khỏi sàn, chỉ còn SL ảo", C_GOLD);
      if(chSL && g_t[k].locked)
        {
         g_t[k].realMoved = (wantSL > 0.0);
         SaveTrade(k);
        }
     }
   else
      g_nextMod[k] = NowMs() + 3000;
  }

void ManageTrade(const int k)
  {
   ulong tk = FindOwn(k);
   if(tk == 0)
     {
      if(!g_t[k].on)
         return;
      if(!g_t[k].seen && NowMs() - g_t[k].openMs < 10000)
         return;                       // vị thế chưa kịp hiện trên terminal
      FinalizeTrade(k);
      return;
     }
   if(!g_t[k].on || (g_t[k].seen && g_t[k].ticket != tk))
     {
      if(g_t[k].on)
         FinalizeTrade(k);
      if(!PositionSelectByTicket(tk))
         return;
      AdoptPosition(k, tk);
      if(!g_t[k].on)
         return;
     }
   if(!PositionSelectByTicket(tk))
      return;
   if(!g_t[k].seen)
     {
      g_t[k].seen = true;
      g_t[k].ticket = tk;
      g_t[k].posId = PositionGetInteger(POSITION_IDENTIFIER);
      g_t[k].entry = PositionGetDouble(POSITION_PRICE_OPEN);
      SaveTrade(k);
     }
   double vol = PositionGetDouble(POSITION_VOLUME);
   int    d = g_t[k].dir;
   double cp = (d > 0 ? g_tk.bid : g_tk.ask);          // giá đóng thật
   //--- giá kiểm soát: spread giãn đột ngột không được làm dính SL ảo
   double ms = InpMaxSpread * g_unit;
   double cc = (d > 0 ? MathMax(g_tk.bid, g_tk.ask - ms) : MathMin(g_tk.ask, g_tk.bid + ms));
   double prof = d * (cp - g_t[k].entry);
   bool save = false;

   if(prof > g_t[k].peak)
     {
      save = (prof - g_t[k].peak > 0.2 * g_unit);
      g_t[k].peak = prof;
     }

   //--- kéo SL ảo theo giá, bắt đầu từ InpLockStart giá
   if(g_lock != LOCK_WAVE && g_t[k].peak >= InpLockStart * g_unit)
     {
      double lv = (g_lock == LOCK_WIDE ? g_t[k].peak - InpWideATR * g_t[k].atr
                   : MathMax(LockMinPrice(), g_t[k].peak - MathMax(InpTightGia * g_unit, InpTightATR * g_t[k].atr)));
      if(DragSL(k, lv))
         save = true;
     }

   //--- điều kiện đóng
   if(g_t[k].why == WHY_NONE)
     {
      if(d * (cc - g_t[k].sl) <= 0.0)
         g_t[k].why = (g_t[k].locked ? WHY_LOCK : WHY_SL);
      else
         if(g_t[k].t2 > 0.0 && d * (cp - g_t[k].t2) >= 0.0)
            g_t[k].why = WHY_TP2;
         else
            if(IsFridayStop())
               g_t[k].why = WHY_FRIDAY;
            else
               if(g_dayStop)
                  g_t[k].why = WHY_DAY;
      if(g_t[k].why != WHY_NONE)
         save = true;
     }
   if(save)
      SaveTrade(k);
   if(g_t[k].why != WHY_NONE)
     {
      CloseVolume(k, tk, d, vol, WhyTag(g_t[k].why));
      return;
     }

   //--- TP1: chốt một phần rồi dời SL ảo về hòa vốn
   if(g_lock != LOCK_TIGHT && !g_t[k].done1 && g_t[k].t1 > 0.0 && d * (cp - g_t[k].t1) >= 0.0)
     {
      double part = FloorLots(g_t[k].lots0 * InpTP1ClosePct / 100.0);
      double vmin = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
      bool can = (InpTP1ClosePct > 0.0 && part >= vmin && vol - part >= vmin - 1e-9);
      if(can && !CloseVolume(k, tk, d, part, "TP1"))
         return;                       // sàn chưa cho chốt: thử lại ở tick sau
      g_t[k].done1 = true;
      if(can)
        {
         g_statsDirty = true;
         Notify(StringFormat("%s TP1 %s: chốt %s lot tại %s", TFN[k], DirName(d), DoubleToString(part, VolDigits()), Px(cp)), C_GREEN);
         Csv(k, "TP1", d, part, cp, g_t[k].sl, g_t[k].t1, g_t[k].t2, 0.0, "chốt một phần");
         Snd("news.wav");
        }
      else
         Log(TFN[k] + (InpTP1ClosePct > 0.0 ? " chạm TP1, lot quá nhỏ để chia: chỉ dời SL" : " chạm TP1: dời SL"), C_GREEN);
      DragSL(k, LockMinPrice());
      SaveTrade(k);
      return;
     }
   SyncRealStops(k, cp);
  }

//+------------------------------------------------------------------+
//| Vào lệnh                                                         |
//+------------------------------------------------------------------+
//--- xử lý xong một tín hiệu: ghi lý do vào nhật ký trên bảng
void SigDone(const int k, const string msg, const color c = C_DIM)
  {
   g_pendOn[k] = false;
   g_wait[k] = "";
   g_sigDone[k] = g_pend[k].bar;
   GvSet(Sk(k, "sd"), (double)(long)g_pend[k].bar);
   if(msg != "")
      Log(StringFormat("%s %s: %s", TFN[k], TagName(g_pend[k]), msg), c);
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
      why = "không tính được giá trị lot";
      return 0.0;
     }
   double lots = FloorLots(base * InpRiskPct / 100.0 / per);
   if(lots >= vmin)
      return lots;
   double pct = 100.0 * vmin * per / base;
   if(!InpAllowMinLot)
     {
      why = StringFormat("BỎ, vốn không đủ lot tối thiểu (1 SL = %.1f%% vốn)", pct);
      return 0.0;
     }
   if(InpMaxMinLotRiskPct > 0.0 && pct > InpMaxMinLotRiskPct)
     {
      why = StringFormat("BỎ, VỐN NHỎ: 1 SL = %.1f%% vốn > %.1f%%", pct, InpMaxMinLotRiskPct);
      return 0.0;
     }
   return vmin;
  }

//--- tổng tiền có thể mất của các lệnh đang mở (lệnh đã khóa lãi tính bằng 0)
double OpenRisk()
  {
   double r = 0.0;
   for(int k = 0; k < NTF; k++)
      if(g_t[k].on && !g_t[k].locked)
         r += LossPerLot(g_t[k].dir, g_t[k].entry, g_t[k].dir * (g_t[k].entry - g_t[k].sl)) * g_t[k].lots0;
   return r;
  }

//--- nến mới vừa đóng ở khung k: có sóng mới thì đưa vào hàng chờ
void CheckSignal(const int k)
  {
   if(!g_s[k].hasSig || g_s[k].sig.bar <= g_sigDone[k])
      return;
   g_pend[k] = g_s[k].sig;
   g_pendOn[k] = true;
   g_judged[k] = false;
   g_wait[k] = "";
   g_pendTo[k] = (datetime)((long)g_s[k].cur + MathMin((long)InpMaxEntryDelayMin * 60, (long)g_s[k].sec * 2 / 5));
  }

//--- xét bộ lọc khi số liệu cả 3 khung đã khớp giờ. Sóng ngược hợp lệ: đánh dấu đóng lệnh đang giữ
void JudgeSignal(const int k)
  {
   if(!g_pendOn[k] || g_judged[k])
      return;
   if(!g_tf[k])
     {
      SigDone(k, "bỏ, khung này đang TẮT");
      return;
     }
   string why = "";
   if(g_filter != FILTER_OFF && !AllFresh(why))
     {
      g_wait[k] = why;
      if((long)TimeCurrent() > (long)g_s[k].cur + g_s[k].sec)
         SigDone(k, "bỏ, " + why, C_ORANGE);
      return;
     }
   if(!FilterOk(g_pend[k], why))
     {
      SigDone(k, "bỏ, " + why);
      return;
     }
   g_judged[k] = true;
   g_wait[k] = "";
   if(!InpCloseOnOpposite)
      return;
   for(int w = 0; w < NTF; w++)
      if(g_t[w].on && g_t[w].dir != g_pend[k].dir && g_t[w].why == WHY_NONE && (w == k || (!Separate() && (g_filter != FILTER_OFF || w < k))))
        {
         g_t[w].why = WHY_FLIP;
         SaveTrade(w);
         ManageTrade(w);
        }
  }

void TryEntry(const int k)
  {
   if(!g_pendOn[k] || !g_judged[k])
      return;
   int dir = g_pend[k].dir;
   if(TimeCurrent() > g_pendTo[k])
     {
      SigDone(k, "bỏ, hết giờ vào lệnh" + (g_wait[k] == "" ? "" : " (" + g_wait[k] + ")"), C_ORANGE);
      return;
     }
   if(g_paused)
     {
      SigDone(k, "bỏ, bot đang TẠM DỪNG", C_ORANGE);
      return;
     }
   if((dir > 0 && !g_buy) || (dir < 0 && !g_sell))
     {
      SigDone(k, "bỏ, chiều " + DirName(dir) + " đang TẮT");
      return;
     }
   if(g_dayStop)
     {
      SigDone(k, "bỏ, đã chạm lỗ tối đa trong ngày", C_ORANGE);
      return;
     }
   if(g_statsDirty)
     {
      g_statsMs = 0;
      UpdateStats();
     }
   if(InpMaxLossTradesDay > 0 && g_todayLoss >= InpMaxLossTradesDay)
     {
      SigDone(k, StringFormat("bỏ, đã thua %d lệnh hôm nay", g_todayLoss), C_ORANGE);
      return;
     }
   if(IsFridayStop())
     {
      SigDone(k, "bỏ, tối thứ Sáu");
      return;
     }
   for(int w = 0; w < NTF; w++)
     {
      if(!g_t[w].on)
         continue;
      if(g_t[w].dir == dir)
        {
         if(w == k)
           {
            SigDone(k, "đã có lệnh cùng chiều ở khung này");
            return;
           }
         continue;
        }
      if(w != k && Separate())
         continue;                          // khung khác đang giữ chiều kia: không liên quan
      if(g_t[w].why == WHY_NONE)            // không ôm hai chiều cùng lúc
        {
         SigDone(k, "bỏ, đang giữ lệnh " + TFN[w] + " ngược chiều");
         return;
        }
      g_wait[k] = "đóng lệnh " + TFN[w] + " ngược chiều";
      return;                               // tick sau sẽ mở khi lệnh cũ đã đóng
     }
   if(NettingBusy())
     {
      SigDone(k, "bỏ, tài khoản Netting đang có lệnh khác cùng symbol", C_ORANGE);
      return;
     }
   int cnt = OpenCount();
   if(cnt >= (g_netting ? 1 : MathMax(1, InpMaxTrades)))
     {
      SigDone(k, StringFormat("bỏ, đang mở đủ %d lệnh", cnt));
      return;
     }

   double close = g_pend[k].close, atr = g_pend[k].atr;
   double price = (dir > 0 ? g_tk.ask : g_tk.bid), sl = SignalSL(g_pend[k]);
   double dist = dir * (price - sl);
   if(dist < MathMax(3.0 * Spread(), StopsDist() + g_tick))
     {
      SigDone(k, "bỏ, giá đã sát SL");
      return;
     }
   //--- điều kiện tạm thời: chờ trong thời gian cho phép
   if(Spread() > InpMaxSpread * g_unit)
     {
      g_wait[k] = StringFormat("spread %.2f giá quá rộng", Spread() / g_unit);
      return;
     }
   if(InpMaxSpreadSL > 0.0 && Spread() > dist * InpMaxSpreadSL / 100.0)
     {
      g_wait[k] = StringFormat("spread bằng %.0f%% khoảng SL", 100.0 * Spread() / dist);
      return;
     }
   string why = "";
   if(NewsBlocked(why))
     {
      g_wait[k] = why;
      return;
     }
   if(InpMaxRunATR > 0.0 && dir * (price - close) > InpMaxRunATR * atr + Spread())
     {
      g_wait[k] = "giá đã chạy xa, chờ lùi về";
      return;
     }
   double t1 = Target(g_pend[k], (int)InpTP1Level, price), t2 = Target(g_pend[k], (int)InpTP2Level, price);
   if(t1 > 0.0 && t2 > 0.0 && dir * (t2 - t1) <= 0.0)
      t1 = 0.0;
   double lots = CalcLots(dir, price, dist, why);
   if(lots <= 0.0)
     {
      SigDone(k, why, C_ORANGE);
      return;
     }
   double risk = LossPerLot(dir, price, dist) * lots, eq = AccountInfoDouble(ACCOUNT_EQUITY);
   if(InpMaxTotalRiskPct > 0.0 && cnt > 0 && OpenRisk() + risk > eq * InpMaxTotalRiskPct / 100.0)
     {
      SigDone(k, StringFormat("bỏ, tổng rủi ro sẽ vượt %.1f%% vốn", InpMaxTotalRiskPct), C_ORANGE);
      return;
     }
   if(NowMs() < g_nextOpenMs)
      return;
   double rsl = (InpEmergencySL ? NormPrice(price - dir * dist * InpEmergencyMult) : 0.0);
   double rtp = (InpRealTP ? t2 : 0.0);
   long   posId = 0;
   double fill = 0.0;
   if(!OpenMarket(k, dir, lots, rsl, rtp, posId, fill, why))
     {
      if(g_wait[k] != why)
         Log(TFN[k] + " mở lệnh chưa được: " + why, C_RED);
      g_wait[k] = why;
      return;
     }
   ZeroMemory(g_t[k]);
   g_t[k].on = true;
   g_t[k].ticket = (ulong)posId;
   g_t[k].posId = posId;
   g_t[k].dir = dir;
   g_t[k].entry = fill;
   g_t[k].sig = g_pend[k].bar;
   g_t[k].sl = sl;
   g_t[k].lockLv = dir * (sl - fill);
   g_t[k].t1 = t1;
   g_t[k].t2 = t2;
   g_t[k].atr = atr;
   g_t[k].lots0 = lots;
   g_t[k].tOpen = TimeCurrent();
   g_t[k].openMs = NowMs();
   g_t[k].done1 = (t1 <= 0.0);
   SaveTrade(k);
   SigDone(k, "");
   string tp = (g_lock == LOCK_TIGHT ? (t2 > 0.0 ? ", TP2 " + Px(t2) : "") + ", khóa từ +" + DoubleToString(InpLockStart, 1) + " giá"
                : (t1 > 0.0 ? ", TP1 " + Px(t1) : "") + (t2 > 0.0 ? ", TP2 " + Px(t2) : ", giữ tới sóng ngược"));
   Notify(StringFormat("%s %s: %s %s lot tại %s, SL ảo %s%s", TFN[k], TagName(g_pend[k]), DirName(dir), DoubleToString(lots, VolDigits()), Px(fill), Px(sl), tp),
          (dir > 0 ? C_GREEN : C_RED));
   Csv(k, "OPEN", dir, lots, fill, sl, t1, t2, 0.0, StringFormat("song moi %.0f%% trung vi, hoi %.0f%%, song hoi %d nen, ATR %.2f, SL cuu ho %s, rui ro %.2f",
       g_pend[k].ratio * 100.0, g_pend[k].retr * 100.0, g_pend[k].pb, atr, Px(rsl), risk));
   Snd("ok.wav");
   g_statsDirty = true;
  }

//+------------------------------------------------------------------+
//| Ngày mới, giới hạn lỗ, thống kê hôm nay                          |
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
   Notify(StringFormat("Lỗ trong ngày chạm %.1f%%: đóng hết lệnh, nghỉ đến mai", InpMaxDailyLossPct), C_RED);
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
      if(d == 0 || HistoryDealGetString(d, DEAL_SYMBOL) != g_sym || SlotOf((ulong)HistoryDealGetInteger(d, DEAL_MAGIC)) < 0)
         continue;
      double net = HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_SWAP) +
                   HistoryDealGetDouble(d, DEAL_COMMISSION) + HistoryDealGetDouble(d, DEAL_FEE);
      g_todayPL += net;
      long id = HistoryDealGetInteger(d, DEAL_POSITION_ID);
      int q = -1;
      for(int j = ArraySize(ids) - 1; j >= 0; j--)
         if(ids[j] == id)
           {
            q = j;
            break;
           }
      if(q < 0)
        {
         q = ArraySize(ids);
         ArrayResize(ids, q + 1);
         ArrayResize(pl, q + 1);
         ids[q] = id;
         pl[q] = 0.0;
        }
      pl[q] += net;
     }
   for(int j = 0; j < ArraySize(ids); j++)
     {
      bool live = false;
      for(int k = 0; k < NTF; k++)
         if(g_t[k].on && ids[j] == g_t[k].posId)
            live = true;
      if(live)
         continue;
      if(pl[j] >= 0.0)
         g_todayWin++;
      else
         g_todayLoss++;
     }
  }

//+------------------------------------------------------------------+
//| Tự kiểm tra: vì sao bot chưa thể vào lệnh?                       |
//+------------------------------------------------------------------+
bool MarketOpen()
  {
   datetime now = TimeTradeServer();
   MqlDateTime s;
   TimeToStruct(now, s);
   long sec = (long)now % 86400;
   datetime a, b;
   bool any = false;
   for(uint i = 0; i < 10 && SymbolInfoSessionTrade(g_sym, (ENUM_DAY_OF_WEEK)s.day_of_week, i, a, b); i++)
     {
      any = true;
      if(sec >= (long)a && sec < (long)b)
         return true;
     }
   return (!any && s.day_of_week >= 1 && s.day_of_week <= 5 && (long)TimeTradeServer() - (long)TimeCurrent() < 600);
  }

void SelfCheck()
  {
   if(g_stateMs != 0 && NowMs() - g_stateMs < 1000)
      return;
   g_stateMs = NowMs();
   g_stateOk = false;
   g_stateC = C_RED;
   if(!g_tester)
     {
      if(TerminalInfoInteger(TERMINAL_CONNECTED) == 0)
        {
         g_state = "MẤT KẾT NỐI SÀN";
         return;
        }
      if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) == 0)
        {
         g_state = "CHƯA BẬT NÚT ALGO TRADING";
         return;
        }
      if(MQLInfoInteger(MQL_TRADE_ALLOWED) == 0)
        {
         g_state = "BẬT 'ALLOW ALGO TRADING' CHO BOT (F7)";
         return;
        }
      if(AccountInfoInteger(ACCOUNT_TRADE_ALLOWED) == 0)
        {
         g_state = "TÀI KHOẢN CHỈ XEM (MẬT KHẨU ĐỌC)";
         return;
        }
      if(AccountInfoInteger(ACCOUNT_TRADE_EXPERT) == 0)
        {
         g_state = "SÀN CẤM EA TRÊN TÀI KHOẢN NÀY";
         return;
        }
      long tm = SymbolInfoInteger(g_sym, SYMBOL_TRADE_MODE);
      if(tm == SYMBOL_TRADE_MODE_DISABLED || tm == SYMBOL_TRADE_MODE_CLOSEONLY)
        {
         g_state = g_sym + " KHÔNG CHO MỞ LỆNH";
         return;
        }
      if(!MarketOpen())
        {
         g_state = "THỊ TRƯỜNG ĐÓNG CỬA";
         g_stateC = C_ORANGE;
         return;
        }
     }
   if(g_dayStop || (InpMaxLossTradesDay > 0 && g_todayLoss >= InpMaxLossTradesDay))
     {
      g_state = "ĐỦ LỖ HÔM NAY, NGHỈ ĐẾN MAI";
      return;
     }
   g_stateC = C_ORANGE;
   if(g_paused)
     {
      g_state = "ĐANG TẠM DỪNG";
      return;
     }
   if(!g_buy && !g_sell)
     {
      g_state = "ĐANG TẮT CẢ BUY VÀ SELL";
      return;
     }
   int on = 0, rd = 0;
   for(int k = 0; k < NTF; k++)
      if(g_tf[k])
        {
         on++;
         if(g_s[k].ok)
            rd++;
        }
   if(on == 0)
     {
      g_state = "ĐANG TẮT CẢ 3 KHUNG";
      return;
     }
   if(!g_offOk)
     {
      g_state = "CHỜ GIÁ ĐẦU TIÊN";
      return;
     }
   if(rd < on)
     {
      g_state = StringFormat("ĐANG TẢI DỮ LIỆU (%d/%d KHUNG)", rd, on);
      return;
     }
   g_stateOk = true;
   g_stateC = C_GREEN;
   g_state = "SẴN SÀNG, CHỜ SỐ MỚI";
  }

//--- vốn có đủ cho lot tối thiểu của khung k không (SL tại chân sóng thường khoảng 2.4 x ATR)
bool SmallCapital(const int k, double &need)
  {
   need = 0.0;
   if(InpRiskPct <= 0.0 || !g_s[k].ok || g_tk.bid <= 0.0 || AccountInfoDouble(ACCOUNT_BALANCE) <= 0.0)
      return false;
   double dist = (InpMaxSLATR > 0.0 ? MathMin(InpMaxSLATR, 2.4) : 2.4) * g_s[k].atr;
   double per = (LossPerLot(1, g_tk.ask, dist) + g_comm) * SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
   double pct = (InpAllowMinLot && InpMaxMinLotRiskPct > 0.0 ? InpMaxMinLotRiskPct : (InpAllowMinLot ? 100.0 : InpRiskPct));
   need = per * 100.0 / pct;
   return (MathMin(AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY)) < need);
  }

//+------------------------------------------------------------------+
//| Hiển thị                                                         |
//+------------------------------------------------------------------+
//--- Chỉ dùng lệnh vẽ KHÔNG CHỜ (không ObjectFind / ChartGet trong lúc chạy): giao diện MT5 bận
//--- cũng không được làm chậm việc canh SL ảo và mức khóa.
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
   ObjectsDeleteAll(0, PFX + "L_");
   g_suiteRev = -1;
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

void HideFrom(const string group, const int from, const int to)
  {
   for(int i = from; i < to; i++)
      Lbl(group + IntegerToString(i), 0, 0, "", C_DIM, 8);
  }

string Cut(const string s, const int n) { return (StringLen(s) <= n ? s : StringSubstr(s, 0, n - 2) + ".."); }
string Hm(const datetime t) { return TimeToString(t, TIME_MINUTES); }

string SigWhen(const datetime t)
  {
   MqlDateTime a, b;
   TimeToStruct(t, a);
   TimeToStruct(TimeCurrent(), b);
   return (a.day_of_year == b.day_of_year && a.year == b.year ? Hm(t) : StringFormat("%02d/%02d", a.day, a.mon));
  }

//--- khung đang hiện chỉ báo: khung của chart, không thuộc 3 khung thì dùng H1
int ViewTf()
  {
   for(int k = 0; k < NTF; k++)
      if(TFS[k] == _Period)
         return k;
   return NTF - 1;
  }

string Pip(const double v) { return DoubleToString(v / (g_unit * 0.1), 0) + "p"; }
string Pc(const double v)  { return DoubleToString(v, 0) + "%"; }
string Stage(const double r) { return (r < 0.9 ? "SỚM" : (r < 1.5 ? "CHÍN" : "KÉO DÀI")); }
color  WaveColor(const int d) { return (d > 0 ? C_GREEN : C_RED); }

//--- dòng ghi SL ảo của lệnh đang mở: đang ở đâu, khi nào sẽ dời
string StopNote(const int k)
  {
   string s = "SL ảo " + Px(g_t[k].sl), t2 = (g_t[k].t2 > 0.0 ? "  TP2 " + Px(g_t[k].t2) : "");
   if(g_t[k].locked)
      return s + (g_lock == LOCK_WAVE ? " (khóa " + Gia(g_t[k].lockLv) + "), giữ tới sóng ngược" : StringFormat(" đang bám giá, đã dời %d lần", g_t[k].mv)) + t2;
   if(g_lock == LOCK_TIGHT)
      return s + StringFormat("  khóa khi lãi %s (đỉnh %s)", Gia(InpLockStart * g_unit), Gia(MathMax(0.0, g_t[k].peak))) + t2;
   if(g_lock == LOCK_WIDE)
      return s + StringFormat("  bám sau đỉnh %s ATR", DoubleToString(InpWideATR, 1)) + (g_t[k].mv > 0 ? StringFormat(", dời %d lần", g_t[k].mv) : "") + t2;
   return s + (g_t[k].t1 > 0.0 ? "  đứng yên tới TP1 " + Px(g_t[k].t1) : "  đứng yên tới sóng ngược") + t2;
  }

string LockHelp()
  {
   if(g_lock == LOCK_TIGHT)
      return StringFormat("LÃI: từ %s giá SL ảo bám cách đỉnh %s giá", Gia(InpLockStart * g_unit), DoubleToString(InpTightGia, 1));
   if(g_lock == LOCK_WIDE)
      return StringFormat("LÃI: SL ảo bám cách đỉnh lãi %s ATR", DoubleToString(InpWideATR, 1));
   return "LÃI: SL ảo ĐỨNG YÊN tới TP1, không khóa sớm";
  }

//--- bảng điều khiển của bot (bên phải)
void DrawPanel()
  {
   int x = MathMax(4, g_width - PW - 12), y = 26, L = x + 10, Rr = x + PW - 10;
   int nOpen = OpenCount();
   int H = 30 + 22 + NTF * 22 + 20 + 76 + 6 + (nOpen > 0 ? nOpen * 34 + 6 : 24) + 6 + 66 + 120;
   Box("bg", x, y, PW, H, C_BG, C_LINE);
   Box("hd", x, y, PW, 28, C_BG2, C_LINE);
   Lbl("t1", L, y + 6, EA_NAME, C_GOLD, 10, "Segoe UI Semibold");
   Lbl("t2", Rr, y + 7, g_sym + "  v" + EA_VERSION, C_DIM, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
   int yy = y + 34;
   Lbl("h0", L, yy, "KHUNG", C_DIM, 8);
   Lbl("h1", x + 62, yy, "SÓNG HIỆN TẠI", C_DIM, 8);
   Lbl("h2", x + 166, yy, "SO TRUNG VỊ", C_DIM, 8);
   Lbl("h3", Rr, yy, "LỆNH", C_DIM, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
   yy += 16;
   for(int k = 0; k < NTF; k++)
     {
      string q = IntegerToString(k);
      Btn("bT" + q, x + 8, yy, 44, 19, TFN[k], (g_tf[k] ? C_GREEN : C_BG2), (g_tf[k] ? C_BG : C_DIM));
      string tr = "đang tải", sg = "", st = "chờ số";
      color  tc = C_DIM, sc = C_DIM, oc = C_DIM;
      if(g_s[k].ok && g_s[k].npv > 0)
        {
         double r = g_s[k].Ratio();
         tr = WaveName(g_s[k].dir) + " " + Pip(g_s[k].Size());
         tc = WaveColor(g_s[k].dir);
         sg = Pc(r * 100.0) + "  " + Stage(r);
         sc = (r < 0.9 ? C_GREEN : (r < 1.5 ? C_GOLD : C_RED));
        }
      double need = 0.0;
      if(g_t[k].on)
        {
         double pr = g_t[k].dir * ((g_t[k].dir > 0 ? g_tk.bid : g_tk.ask) - g_t[k].entry);
         st = Gia(pr) + " giá";
         oc = (pr >= 0.0 ? C_GREEN : C_RED);
        }
      else
         if(!g_tf[k])
            st = "TẮT";
         else
            if(g_pendOn[k])
              {
               st = "chờ khớp";
               oc = C_GOLD;
              }
            else
               if(SmallCapital(k, need))
                 {
                  st = "VỐN NHỎ";
                  oc = C_ORANGE;
                 }
      Lbl("a" + q, x + 62, yy + 3, tr, tc, 8, "Segoe UI Semibold");
      Lbl("b" + q, x + 166, yy + 3, sg, sc, 8, "Segoe UI Semibold");
      Lbl("c" + q, Rr, yy + 3, st, oc, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
      yy += 22;
     }
   int al = Aligned();
   if(g_filter == FILTER_OFF)
      Lbl("al", L, yy, "Số XANH ở đỉnh: SELL.  Số ĐỎ ở đáy: BUY", C_GOLD, 8, "Segoe UI Semibold");
   else
      Lbl("al", L, yy, (al == 0 ? "3 khung CHƯA cùng chiều: chưa vào lệnh mới"
                     : "3 khung CÙNG " + WaveName(al) + ": chờ sóng mới để " + DirName(al)), (al == 0 ? C_ORANGE : WaveColor(al)), 8, "Segoe UI Semibold");
   yy += 16;
   //--- nhật ký: vì sao vào / không vào lệnh
   Box("p1", x + 8, yy, PW - 16, 76, C_BG2, C_LINE);
   for(int i = 0; i < 5; i++)
      Lbl("g" + IntegerToString(i), L + 2, yy + 3 + i * 14, Cut(g_log[i], 60), (i == 0 && g_logC[i] == C_DIM ? C_TXT : g_logC[i]), 8);
   yy += 82;
   //--- lệnh đang mở
   int hb = (nOpen > 0 ? nOpen * 34 + 6 : 24);
   Box("p2", x + 8, yy, PW - 16, hb, C_BG2, C_LINE);
   int row = 0;
   for(int k = NTF - 1; k >= 0; k--)
     {
      if(!g_t[k].on)
         continue;
      double cp = (g_t[k].dir > 0 ? g_tk.bid : g_tk.ask), pr = g_t[k].dir * (cp - g_t[k].entry);
      int oy = yy + 4 + row * 34;
      Lbl("o" + IntegerToString(row * 3), L + 2, oy, TFN[k] + " " + DirName(g_t[k].dir) + " " + DoubleToString(g_t[k].lots0, VolDigits()) + " @ " + Px(g_t[k].entry),
          (g_t[k].dir > 0 ? C_GREEN : C_RED), 8, "Segoe UI Semibold");
      Lbl("o" + IntegerToString(row * 3 + 1), Rr - 2, oy, (g_t[k].locked ? "KHÓA " + Gia(g_t[k].lockLv) + "   " : "") + Gia(pr) + " giá",
          (g_t[k].locked ? C_GOLD : (pr >= 0.0 ? C_GREEN : C_RED)), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
      Lbl("o" + IntegerToString(row * 3 + 2), L + 2, oy + 16, StopNote(k), (g_t[k].locked ? C_GOLD : C_DIM), 8);
      row++;
     }
   if(row == 0)
     {
      Lbl("o0", L + 2, yy + 4, "Chưa có lệnh mở", C_DIM, 8);
      HideFrom("o", 1, NTF * 3);
     }
   else
      HideFrom("o", row * 3, NTF * 3);
   yy += hb + 6;

   SelfCheck();
   Lbl("d5", L, yy, "Trạng thái", C_DIM, 8);
   Lbl("d6", Rr, yy, g_state, g_stateC, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 16;
   Lbl("d1", L, yy, "Hôm nay", C_DIM, 8);
   Lbl("d2", Rr, yy, Money(g_todayPL) + "   thắng " + IntegerToString(g_todayWin) + " / thua " + IntegerToString(g_todayLoss),
       (g_todayPL >= 0.0 ? C_GREEN : C_RED), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 16;
   Lbl("d3", L, yy, "Spread", C_DIM, 8);
   Lbl("d4", Rr, yy, DoubleToString(Spread() / g_unit, 2) + " / " + DoubleToString(InpMaxSpread, 2) + " giá",
       (Spread() <= InpMaxSpread * g_unit ? C_TXT : C_ORANGE), 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
   yy += 16;
   Lbl("d7", L, yy, "Giờ UTC / server", C_DIM, 8);
   Lbl("d8", Rr, yy, (g_off == 0 && !g_offOk ? "..." : Hm((datetime)((long)TimeCurrent() - g_off)) + " / GMT" + StringFormat("%+d", g_off / 3600)), C_TXT, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
   yy += 20;

   int bw = (PW - 24) / 2, x2 = x + 16 + bw;
   Btn("bBuy", x + 8, yy, bw, 24, (g_buy ? "BUY: BẬT" : "BUY: TẮT"), (g_buy ? C_GREEN : C_BG2), (g_buy ? C_BG : C_DIM));
   Btn("bSell", x2, yy, bw, 24, (g_sell ? "SELL: BẬT" : "SELL: TẮT"), (g_sell ? C_RED : C_BG2), (g_sell ? C_BG : C_DIM));
   yy += 28;
   Btn("bFilter", x + 8, yy, bw, 24, "VÀO: " + FilterName(g_filter), C_BG2, C_TXT);
   Btn("bLock", x2, yy, bw, 24, "LÃI: " + LockName(g_lock), C_BG2, C_TXT);
   yy += 28;
   Btn("bPause", x + 8, yy, bw, 24, (g_paused ? "CHẠY TIẾP" : "TẠM DỪNG"), (g_paused ? C_ORANGE : C_BG2), (g_paused ? C_BG : C_TXT));
   Btn("bInfo", x2, yy, bw, 24, (g_info ? "ẨN BẢNG CHỈ BÁO" : "HIỆN BẢNG CHỈ BÁO"), C_BG2, C_TXT);
   yy += 28;
   bool cf = (g_handMs > GetTickCount64());
   Btn("bClose", x + 8, yy, PW - 16, 24, (cf ? "BẤM LẦN NỮA ĐỂ ĐÓNG" : "ĐÓNG HẾT LỆNH"), (cf ? C_RED : C_BG2), C_TXT);
  }

//--- đẩy nến sang trái để bảng không che nến mới nhất; trả lại như cũ khi gỡ bot
void ShiftChart(const bool on)
  {
   if(!g_draw || !InpPanel)
      return;
   if(!on)
     {
      if(g_shiftOld >= 0)
        {
         ChartSetDouble(0, CHART_SHIFT_SIZE, g_shiftSize);
         ChartSetInteger(0, CHART_SHIFT, g_shiftOld != 0);
        }
      g_shiftOld = -1;
      return;
     }
   if(g_shiftOld < 0)
     {
      g_shiftOld = (int)ChartGetInteger(0, CHART_SHIFT);
      g_shiftSize = ChartGetDouble(0, CHART_SHIFT_SIZE);
     }
   if(g_width < PW + 200)
      return;
   ChartSetInteger(0, CHART_SHIFT, true);
   ChartSetDouble(0, CHART_SHIFT_SIZE, MathMin(50.0, MathMax(10.0, 100.0 * (PW + 24) / g_width)));
  }

//--- thanh ngang: nền + phần đầy theo tỷ lệ f (0..1)
void Bar(const string n, const int x, const int y, const int w, const int h, const double f, const color c)
  {
   Box(n + "a", x, y, w, h, C_LINE, C_LINE);
   int v = (int)MathMax(1.0, MathRound(w * MathMin(1.0, MathMax(0.0, f))));
   Box(n + "b", x, y, v, h, c, c);
  }

//--- bảng thống kê của chỉ báo (bên trái), cùng thứ tự mục với chỉ báo gốc
void DrawInfo()
  {
   int k = ViewTf();
   if(!g_s[k].ok || g_s[k].npv < 2 || g_s[k].ns < 2)
      return;
   int x = 8, y = 26, L = x + 10, Rr = x + IW - 10;
   int dir = g_s[k].dir;
   color wc = WaveColor(dir);
   double size = g_s[k].Size(), rat = g_s[k].Ratio(), pr = g_s[k].prior;
   Box("I_bg", x, y, IW, 434, C_BG, C_LINE);
   Box("I_hd", x, y, IW, 24, C_BG2, wc);
   Lbl("I_t", L, y + 5, "SWING STATISTICS", C_TXT, 8, "Segoe UI Semibold");
   Lbl("I_t2", Rr, y + 5, g_sym + "  " + TFN[k], wc, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   int yy = y + 28, hw = (IW - 14) / 2;
   //--- sóng hiện tại / so với trung vị
   Box("I_p1", x + 5, yy, hw, 46, C_BG2, wc);
   Lbl("I_a1", L, yy + 3, "SÓNG HIỆN TẠI", C_DIM, 7);
   Lbl("I_a2", L, yy + 14, "SÓNG " + WaveName(dir), wc, 9, "Segoe UI Semibold");
   Lbl("I_a3", L, yy + 30, Pip(size) + "   " + IntegerToString(g_s[k].BarsNow()) + " nến", C_TXT, 8, "Segoe UI Semibold");
   int x2 = x + 9 + hw;
   color rc = (rat < 0.9 ? C_GREEN : (rat < 1.5 ? C_GOLD : C_RED));
   Box("I_p2", x2, yy, hw, 46, C_BG2, C_LINE);
   Lbl("I_a4", x2 + 5, yy + 3, "SO VỚI TRUNG VỊ", C_DIM, 7);
   Lbl("I_a5", x2 + 5, yy + 14, Pc(rat * 100.0), rc, 9, "Segoe UI Semibold");
   Lbl("I_a6", x2 + hw - 5, yy + 15, Stage(rat), rc, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   Bar("I_a7", x2 + 5, yy + 36, hw - 10, 4, rat / 2.0, rc);
   yy += 50;
   //--- ba ô nhỏ
   int tw = (IW - 18) / 3;
   double re = (pr > 0.0 ? size / pr : 0.0);
   Box("I_q1", x + 5, yy, tw, 32, C_BG2, C_LINE);
   Lbl("I_b1", x + 9, yy + 2, "TRUNG VỊ", C_DIM, 7);
   Lbl("I_b2", x + 9, yy + 14, Pip(g_s[k].p50) + "  " + DoubleToString(g_s[k].medAtr, 1) + " ATR", C_BLUE, 7, "Segoe UI Semibold");
   Box("I_q2", x + 9 + tw, yy, tw, 32, C_BG2, C_LINE);
   Lbl("I_b3", x + 13 + tw, yy + 2, "SỐ NẾN TV", C_DIM, 7);
   Lbl("I_b4", x + 13 + tw, yy + 14, DoubleToString(g_s[k].medBars, 0) + " nến", C_VIOLET, 8, "Segoe UI Semibold");
   Box("I_q3", x + 13 + 2 * tw, yy, tw, 32, C_BG2, C_LINE);
   Lbl("I_b5", x + 17 + 2 * tw, yy + 2, "ĐỘ HỒI", C_DIM, 7);
   Lbl("I_b6", x + 17 + 2 * tw, yy + 14, Pc(re * 100.0), (re < 0.618 ? C_GREEN : (re < 1.0 ? C_GOLD : C_RED)), 8, "Segoe UI Semibold");
   yy += 36;
   //--- phân bố cỡ sóng
   Box("I_p3", x + 5, yy, IW - 10, 80, C_BG2, C_LINE);
   Lbl("I_c0", L, yy + 3, "PHÂN BỐ CỠ SÓNG (theo ATR)", C_BLUE, 8, "Segoe UI Semibold");
   int mx = 1, bw = (IW - 24) / 9, here = (g_s[k].lAtr > 0.0 ? (int)MathMin(8.0, MathFloor(size / g_s[k].lAtr)) : 0);
   for(int q = 0; q < 9; q++)
      mx = MathMax(mx, g_s[k].hist[q]);
   for(int q = 0; q < 9; q++)
     {
      string z = IntegerToString(q);
      int bh = (int)MathMax(1.0, MathRound(38.0 * g_s[k].hist[q] / mx));
      color bc = (q == here ? C_GOLD : C_BLUE);
      Box("I_d" + z, x + 12 + q * bw, yy + 58 - bh, bw - 1, bh, bc, bc);
      Lbl("I_e" + z, x + 12 + q * bw + bw / 2, yy + 60, (q < 8 ? z + "-" + IntegerToString(q + 1) : "8+"), (q == here ? C_GOLD : C_DIM), 7, "Segoe UI", ANCHOR_UPPER);
     }
   yy += 84;
   //--- bảng sóng
   Box("I_p4", x + 5, yy, IW - 10, 66, C_BG2, C_LINE);
   Lbl("I_f0", L, yy + 3, StringFormat("BẢNG SÓNG (%d sóng)", g_s[k].ns), C_GOLD, 8, "Segoe UI Semibold");
   const string hd[4] = {"P50", "P75", "P90", "NẾN"};
   for(int q = 0; q < 4; q++)
     {
      int cx = x + 108 + q * 42;
      string z = IntegerToString(q);
      Lbl("I_g" + z, cx, yy + 3, (q == 0 ? "" : ""), C_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER);
      Lbl("I_h" + z, cx, yy + 16, hd[q], C_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER);
      Lbl("I_i" + z, cx, yy + 27, (q < 3 ? Pip(g_s[k].sd[0][q]) : DoubleToString(g_s[k].sd[0][q], 0)), C_TXT, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
      Lbl("I_j" + z, cx, yy + 39, (q < 3 ? Pip(g_s[k].sd[1][q]) : DoubleToString(g_s[k].sd[1][q], 0)), C_TXT, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
     }
   Lbl("I_k1", L, yy + 27, "Tăng", C_GREEN, 8, "Segoe UI Semibold");
   Lbl("I_k2", L, yy + 39, "Giảm", C_RED, 8, "Segoe UI Semibold");
   Lbl("I_k3", L, yy + 51, "Sóng hiện tại dài hơn", C_DIM, 8);
   Lbl("I_k4", Rr, yy + 51, Pc(g_s[k].Longer()) + " số sóng", C_TXT, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 70;
   //--- độ hồi
   Box("I_p5", x + 5, yy, IW - 10, 100, C_BG2, C_LINE);
   Lbl("I_l0", L, yy + 3, "ĐỘ HỒI (sóng / sóng trước)", C_VIOLET, 8, "Segoe UI Semibold");
   const string rn[7] = {"< 38.2%", "38.2 - 50%", "50 - 61.8%", "61.8 - 78.6%", "78.6 - 100%", "100 - 161.8%", "> 161.8%"};
   int rm = 1;
   for(int q = 0; q < 7; q++)
      rm = MathMax(rm, g_s[k].rb[q]);
   for(int q = 0; q < 7; q++)
     {
      string z = IntegerToString(q);
      double v = (g_s[k].rn > 0 ? 100.0 * g_s[k].rb[q] / g_s[k].rn : 0.0);
      Lbl("I_m" + z, L, yy + 15 + q * 12, rn[q], C_DIM, 7);
      Bar("I_n" + z, x + 88, yy + 20 + q * 12, 104, 4, 0.9 * g_s[k].rb[q] / rm, (q < 5 ? C_VIOLET : C_GOLD));
      Lbl("I_o" + z, Rr, yy + 15 + q * 12, Pc(v), (q < 5 ? C_VIOLET : C_GOLD), 7, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
     }
   yy += 104;
   //--- xác suất từ đây
   Box("I_p6", x + 5, yy, IW - 10, 56, C_BG2, C_LINE);
   Lbl("I_r0", L, yy + 3, "XÁC SUẤT TỪ ĐÂY", C_GREEN, 8, "Segoe UI Semibold");
   Lbl("I_r1", L, yy + 16, "Sóng kéo tới P75", C_DIM, 8);
   Lbl("I_r2", Rr, yy + 16, Pc(g_s[k].Odds(g_s[k].p75)), C_TXT, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   Lbl("I_r3", L, yy + 28, "Sóng kéo tới P90", C_DIM, 8);
   Lbl("I_r4", Rr, yy + 28, Pc(g_s[k].Odds(g_s[k].p90)), C_TXT, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   Lbl("I_r5", L, yy + 40, "Đảo chiều cần", C_DIM, 8);
   Lbl("I_r6", Rr, yy + 40, Pip(InpZigAtr * g_s[k].lAtr), C_TXT, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
  }

void HideInfo()
  {
   for(int i = ArraySize(g_objN) - 1; i >= 0; i--)
      if(StringFind(g_objN[i], PFX + "I_") == 0)
        {
         ObjectDelete(0, g_objN[i]);
         ArrayRemove(g_objN, i, 1);
         ArrayRemove(g_objK, i, 1);
         g_drawn = true;
        }
  }

//--- vẽ zigzag của chỉ báo: đoạn sóng, nhãn cỡ sóng, dấu nến xác nhận sóng mới
void Seg(const string n, const datetime t1, const double p1, const datetime t2, const double p2, const color c, const int style, const int w)
  {
   ObjectCreate(0, n, OBJ_TREND, 0, t1, p1, t2, p2);
   ObjectMove(0, n, 0, t1, p1);
   ObjectMove(0, n, 1, t2, p2);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, style);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
  }

void Txt(const string n, const datetime t, const double p, const string s, const color c, const int size, const ENUM_ANCHOR_POINT an)
  {
   ObjectCreate(0, n, OBJ_TEXT, 0, t, p);
   ObjectMove(0, n, 0, t, p);
   ObjectSetString(0, n, OBJPROP_TEXT, s);
   ObjectSetString(0, n, OBJPROP_FONT, "Segoe UI Semibold");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, an);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
  }

void DrawSuite()
  {
   if(!InpShowIndicator || g_orig)
      return;
   int k = ViewTf();
   if(!g_s[k].ok || g_s[k].npv < 2)
      return;
   int np = g_s[k].npv, dir = g_s[k].dir;
   if(g_suiteRev != g_s[k].rev)
     {
      g_suiteRev = g_s[k].rev;
      ObjectsDeleteAll(0, PFX + "S_");
      for(int j = MathMax(1, np - InpDrawSwings); j < np; j++)
        {
         int s = g_s[k].pv[j].s;
         color c = WaveColor(s);
         string id = IntegerToString(np - j);
         Seg(PFX + "S_Z" + id, g_s[k].pv[j - 1].t, g_s[k].pv[j - 1].p, g_s[k].pv[j].t, g_s[k].pv[j].p, c, STYLE_SOLID, 2);
         Txt(PFX + "S_T" + id, g_s[k].pv[j].t, g_s[k].pv[j].p, Pip(MathAbs(g_s[k].pv[j].p - g_s[k].pv[j - 1].p)), c, 8, (s > 0 ? ANCHOR_LOWER : ANCHOR_UPPER));
         //--- nến xác nhận: lúc con số hiện ra, cũng là lúc bot xét vào lệnh
         int sh = iBarShift(g_sym, TFS[k], g_s[k].pv[j].cft, true);
         if(sh >= 0)
            Txt(PFX + "S_A" + id, g_s[k].pv[j].cft, (s > 0 ? iHigh(g_sym, TFS[k], sh) : iLow(g_sym, TFS[k], sh)), (s > 0 ? "SELL" : "BUY"),
                (s > 0 ? C_ORANGE : C_BLUE), 7, (s > 0 ? ANCHOR_LOWER : ANCHOR_UPPER));
        }
      g_drawn = true;
     }
   //--- sóng hiện tại và mục tiêu P50/P75/P90
   bool nw = false;
   datetime t0 = g_s[k].pv[np - 1].t, t1 = g_s[k].cur, t2 = (datetime)((long)g_s[k].cur + 6 * g_s[k].sec);
   double p0 = g_s[k].pv[np - 1].p;
   if(ObjDirty(PFX + "V_CUR", Px(g_s[k].lx) + "|" + IntegerToString((long)g_s[k].lxT) + "|" + IntegerToString((long)t0), nw))
     {
      Seg(PFX + "V_CUR", t0, p0, g_s[k].lxT, g_s[k].lx, C_GOLD, STYLE_DASH, 1);
      Txt(PFX + "V_CURT", g_s[k].lxT, g_s[k].lx, Pip(g_s[k].Size()), C_GOLD, 8, (dir > 0 ? ANCHOR_LOWER : ANCHOR_UPPER));
     }
   const string pn[4] = {"", "P50", "P75", "P90"};
   const color  pc[4] = {C_DIM, C_BLUE, C_GOLD, C_VIOLET};
   for(int q = 1; q <= 3; q++)
     {
      double lv = g_s[k].Level(q);
      if(!ObjDirty(PFX + "V_" + pn[q], Px(lv) + "|" + IntegerToString((long)t1), nw))
         continue;
      Seg(PFX + "V_" + pn[q], t0, lv, t2, lv, pc[q], STYLE_DOT, 1);
      Txt(PFX + "V_" + pn[q] + "T", t1, lv, pn[q] + " " + Px(lv), pc[q], 8, (dir > 0 ? ANCHOR_RIGHT_LOWER : ANCHOR_RIGHT_UPPER));
     }
  }

//--- vết của 10 lệnh vừa đóng: nét chấm vào -> ra, đoạn vàng = quãng SL ảo đã dời để khóa lãi, chữ = số giá ăn được
int g_trace = 0;
void DrawTrace(const int k, const double px, const double net)
  {
   if(!g_draw || !InpPanel)
      return;
   string id = IntegerToString(g_trace++ % 10);
   ObjectsDeleteAll(0, PFX + "H_" + id);
   int d = g_t[k].dir;
   double got = d * (px - g_t[k].entry);
   datetime t = TimeCurrent();
   color c = (got >= 0.0 ? C_GREEN : C_RED);
   Seg(PFX + "H_" + id + "E", g_t[k].tOpen, g_t[k].entry, t, px, c, STYLE_DOT, 1);
   if(g_t[k].locked)
      Seg(PFX + "H_" + id + "L", t, g_t[k].entry + d * g_t[k].lv0, t, g_t[k].sl, C_GOLD, STYLE_SOLID, 4);
   string n = PFX + "H_" + id + "T";
   int b = iBarShift(g_sym, _Period, t);                 // chữ nằm ngoài thân nến cho dễ đọc
   double at = (d > 0 ? MathMax(px, iHigh(g_sym, _Period, b)) : MathMin(px, iLow(g_sym, _Period, b)));
   Txt(n, t, (at > 0.0 ? at : px), TFN[k] + " " + Gia(got), c, 8, (d > 0 ? ANCHOR_LOWER : ANCHOR_UPPER));
   ObjectSetString(0, n, OBJPROP_TOOLTIP, StringFormat("%s %s vào %s ra %s, SL ảo %s%s", TFN[k], DirName(d), Px(g_t[k].entry), Px(px),
                   Px(g_t[k].sl), (g_t[k].locked ? StringFormat(" (đã dời %d lần, khóa từ %s)", g_t[k].mv, Px(g_t[k].entry + d * g_t[k].lv0)) : "")));
   g_drawn = true;
  }

//--- đường SL ảo / mức khóa lãi / TP của từng lệnh: chỉ vẽ trên chart này, sàn không nhìn thấy
void DrawLines()
  {
   datetime t0 = iTime(g_sym, _Period, 0), t1 = iTime(g_sym, _Period, (int)MathCeil(85.0 / g_barPx));   // chữ KHÓA LÃI lùi sang trái, tránh chữ P50/P75
   for(int k = 0; k < NTF; k++)
     {
      bool on = g_t[k].on, lk = (on && g_t[k].locked), tp = (g_lock != LOCK_TIGHT);
      string who = TFN[k] + " " + DirName(g_t[k].dir) + " ";
      HLine(TFN[k] + "SL", (on && !lk ? g_t[k].sl : 0.0), C_RED, STYLE_SOLID, TFN[k] + " SL ẢO");
      HLine(TFN[k] + "LK", (lk ? g_t[k].sl : 0.0), C_GOLD, STYLE_SOLID, TFN[k] + " KHÓA LÃI");
      HLine(TFN[k] + "T1", (on && tp && !g_t[k].done1 ? g_t[k].t1 : 0.0), C_GREEN, STYLE_DOT, TFN[k] + " TP1");
      HLine(TFN[k] + "T2", (on ? g_t[k].t2 : 0.0), C_GREEN, STYLE_DASH, TFN[k] + " TP2");
      LineTag(TFN[k], (on ? g_t[k].sl : 0.0), (lk ? t1 : t0), (lk ? "KHÓA LÃI " : "SL ẢO ") + who + Px(g_t[k].sl) + (lk ? " (" + Gia(g_t[k].lockLv) + ")" : ""), (lk ? C_GOLD : C_RED), g_t[k].dir);
     }
  }

//--- chữ ghi ở phía trong đường SL ảo, để không đè lên con số của đỉnh/đáy
void LineTag(const string id, const double p, const datetime t, const string s, const color c, const int dir)
  {
   string n = PFX + "L_T" + id;
   bool nw = false;
   if(p <= 0.0 || t == 0)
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
   if(ObjDirty(n, s + "|" + IntegerToString((long)t), nw))
      Txt(n, t, p, s, c, 8, (dir > 0 ? ANCHOR_RIGHT_LOWER : ANCHOR_RIGHT_UPPER));
  }

void Refresh(const bool force)
  {
   if(!g_draw)
      return;
   ulong now = GetTickCount64();
   if(!force && now - g_visMs < 300)
      return;
   g_visMs = now;
   g_drawn = false;
   for(int k = 0; k < NTF; k++)
      g_s[k].Live();
   DrawSuite();
   if(InpShowIndicator && g_info && !g_orig && (!InpPanel || g_width >= IW + PW + 40))   // chart hẹp: nhường chỗ cho bảng bot
      DrawInfo();
   else
      HideInfo();
   if(InpPanel)
     {
      DrawPanel();
      DrawLines();
     }
   if(g_drawn)
      ChartRedraw(0);
  }

//+------------------------------------------------------------------+
//| Nút bật/tắt: nhớ lại sau khi khởi động; đổi tham số thì theo tham số |
//+------------------------------------------------------------------+
double InputSnap()
  {
   return (InpAllowBuy ? 1 : 0) + (InpAllowSell ? 2 : 0) + (InpM15 ? 4 : 0) + (InpM30 ? 8 : 0) + (InpH1 ? 16 : 0) + 32 * (int)InpFilter + 128 * (int)InpLockMode;
  }

void SaveToggles()
  {
   GvSet("bB", (g_buy ? 1.0 : 0.0));
   GvSet("bS", (g_sell ? 1.0 : 0.0));
   GvSet("bP", (g_paused ? 1.0 : 0.0));
   GvSet("bI", (g_info ? 1.0 : 0.0));
   GvSet("bF", (double)g_filter);
   GvSet("bL", (double)g_lock);
   for(int k = 0; k < NTF; k++)
      GvSet("bT" + TFN[k], (g_tf[k] ? 1.0 : 0.0));
  }

void LoadToggles()
  {
   g_buy = InpAllowBuy;
   g_sell = InpAllowSell;
   g_tf[0] = InpM15;
   g_tf[1] = InpM30;
   g_tf[2] = InpH1;
   g_filter = (int)InpFilter;
   g_lock = (int)InpLockMode;
   g_paused = false;
   if(!g_tester && GvGet("in", -1) == InputSnap())
     {
      g_buy = (GvGet("bB", g_buy ? 1 : 0) > 0.5);
      g_sell = (GvGet("bS", g_sell ? 1 : 0) > 0.5);
      g_paused = (GvGet("bP", 0) > 0.5);
      g_info = (GvGet("bI", 1) > 0.5);
      g_filter = (int)MathMin(2.0, MathMax(0.0, GvGet("bF", g_filter)));
      g_lock = (int)MathMin(2.0, MathMax(0.0, GvGet("bL", g_lock)));
      for(int k = 0; k < NTF; k++)
         g_tf[k] = (GvGet("bT" + TFN[k], g_tf[k] ? 1 : 0) > 0.5);
     }
   GvSet("in", InputSnap());
   SaveToggles();
  }

//+------------------------------------------------------------------+
//| Cập nhật giờ GMT và bộ chỉ báo                                   |
//+------------------------------------------------------------------+
//--- giờ GMT chỉ dùng cho việc đóng lệnh tối thứ Sáu và hiển thị
void CheckOffset()
  {
   if(!g_offOk)
     {
      g_off = WantOffset();
      g_offOk = true;
      return;
     }
   datetime b0 = iTime(g_sym, (g_tester ? PERIOD_H1 : PERIOD_M5), 0);
   if(b0 == 0 || b0 == g_offBar)
      return;
   g_offBar = b0;
   int o = WantOffset();
   if(o == g_off)
     {
      g_offBad = 0;
      return;
     }
   g_offBad++;
   if(g_offBad >= 2)                       // sàn đổi giờ mùa hè/mùa đông: xác nhận 2 nến liên tiếp
     {
      Log(StringFormat("Giờ server đổi GMT%+d -> GMT%+d", g_off / 3600, o / 3600), C_ORANGE);
      g_off = o;
      g_offBad = 0;
     }
  }

void UpdateSuites()
  {
   for(int k = 0; k < NTF; k++)
      if(g_s[k].Update())
         CheckSignal(k);
  }

//--- chart đã có sẵn chỉ báo gốc thì không vẽ chồng lên
void CheckOriginal()
  {
   g_orig = false;
   if(!g_draw || !InpShowIndicator)
      return;
   for(int i = 0; i < ChartIndicatorsTotal(0, 0); i++)
     {
      string nm = ChartIndicatorName(0, 0, i);
      StringToUpper(nm);
      StringReplace(nm, " ", "");
      if(StringFind(nm, "SWINGSTAT") >= 0)
         g_orig = true;
     }
   for(int i = ObjectsTotal(0) - 1; i >= 0 && !g_orig; i--)
      if(StringFind(ObjectName(0, i), "FSSWS") == 0)
         g_orig = true;
  }

//--- cảnh báo một lần sau khi có dữ liệu: các lý do khiến bot sẽ không vào lệnh
void StartReport()
  {
   if(g_stateMs == 0)
      SelfCheck();
   string s = "";
   for(int k = 0; k < NTF; k++)
     {
      double need = 0.0;
      if(g_tf[k] && SmallCapital(k, need))
         s += (s == "" ? "" : ", ") + StringFormat("%s cần %.0f", TFN[k], need);
     }
   if(s != "")
     {
      Log("VỐN NHỎ, sẽ bỏ lệnh khung có 1 SL quá lớn:", C_ORANGE);
      Log(s + " " + AccountInfoString(ACCOUNT_CURRENCY), C_ORANGE);
      if(!g_tester)
         Alert("SWING BOT: vốn nhỏ so với lot tối thiểu, bot sẽ bỏ lệnh ở khung: " + s + " " + AccountInfoString(ACCOUNT_CURRENCY) +
               ". Dùng tài khoản CENT, nạp thêm, hoặc tự chấp nhận rủi ro bằng cách tăng 'bỏ lệnh nếu 1 SL > % vốn'.");
     }
   if(!InpEmergencySL)
      Log("SL chỉ là ảo: phải để MT5 chạy liên tục", C_ORANGE);
   if(g_filter == FILTER_OFF)
      Log("MỌI ĐỈNH ĐÁY: thử trên tick thật là LỖ, hãy chạy demo", C_ORANGE);
   Log(LockHelp(), C_GOLD);
   int al = Aligned();
   Log(g_filter == FILTER_OFF ? "Bot đã chạy. Chờ số mới ở đỉnh / đáy" : (al == 0 ? "Bot đã chạy. 3 khung chưa cùng chiều, chờ sóng mới" : "Bot đã chạy. 3 khung cùng " + WaveName(al) + ", chờ sóng mới"), C_TXT);
   int o = 0;
   if(!g_tester && InpServerGMT == 99 && DetectOffset(o) && o != g_off)
      Log(StringFormat("Kiểm tra giờ máy tính: máy tính ra GMT%+d, lịch sử ra GMT%+d", g_off / 3600, o / 3600), C_ORANGE);
  }

//+------------------------------------------------------------------+
//| Sự kiện                                                          |
//+------------------------------------------------------------------+
bool g_reported = false;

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
   g_gvp = "SSB_" + IntegerToString((long)InpMagic) + "_" + g_sym + "_";

   if(InpLockStart <= 0.0 || InpLockMin < 0.0 || InpLockMin >= InpLockStart || InpWideATR <= 0.0 || InpTightATR < 0.0 || InpTightGia <= 0.0)
     {
      Print("[SSB] Khóa lãi: mức bắt đầu > 0, khoảng bám > 0, mức hòa vốn phải nhỏ hơn mức bắt đầu");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpTP1ClosePct < 0.0 || InpTP1ClosePct > 100.0 || InpRiskPct < 0.0 || InpMaxSLATR < 0.0 || InpMaxSLGia < 0.0 || InpEmergencyMult < 1.0 ||
      InpSLBufferATR < 0.0 || InpMaxEntryDelayMin < 1 || InpMaxSpread <= 0.0)
     {
      Print("[SSB] Tham số không hợp lệ: TP1 % 0-100, rủi ro >= 0, SL cứu hộ >= 1, spread tối đa > 0");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpAtrPeriod < 2 || InpZigAtr <= 0.0 || InpSwings < MIN_SWINGS || InpMaxBarsCalc < 500)
     {
      Print("[SSB] Tham số chỉ báo: chu kỳ ATR >= 2, ZigZag > 0, số sóng >= 30, số nến >= 500");
      return INIT_PARAMETERS_INCORRECT;
     }

   for(int k = 0; k < NTF; k++)
     {
      ZeroMemory(g_t[k]);
      ZeroMemory(g_pend[k]);
      g_pendOn[k] = false;
      g_judged[k] = false;
      g_pendTo[k] = 0;
      g_wait[k] = "";
      g_nextClose[k] = 0;
      g_nextMod[k] = 0;
      g_s[k].Reset(k);
     }
   for(int i = 0; i < ArraySize(g_log); i++)
     {
      g_log[i] = "";
      g_logC[i] = C_DIM;
     }
   ZeroMemory(g_tk);
   g_off = 0;
   g_offOk = false;
   g_offBad = 0;
   g_offBar = 0;
   g_dayKey = -1;
   g_stateMs = 0;
   g_suiteRev = -1;
   g_reported = false;
   g_nextOpenMs = 0;
   if(g_tester)
      GlobalVariablesDeleteAll(g_gvp);
   for(int k = 0; k < NTF; k++)
      g_sigDone[k] = (datetime)(long)GvGet(Sk(k, "sd"), 0);
   LoadToggles();
   if(!g_tester)
      EventSetTimer(1);
   PrintFormat("[SSB] %s v%s | %s | 1 giá = %s | %s | vào %s | lãi %s | BUY %s SELL %s", EA_NAME, EA_VERSION, g_sym,
               DoubleToString(g_unit, g_digits), (g_netting ? "NETTING" : "HEDGING"), FilterName(g_filter), LockName(g_lock),
               (g_buy ? "bật" : "tắt"), (g_sell ? "bật" : "tắt"));
   ResetDraw();
   if(g_draw)
     {
      g_width = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
      g_barPx = MathPow(2.0, (double)ChartGetInteger(0, CHART_SCALE));
      ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
      ShiftChart(true);
      CheckOriginal();
     }
   if(!g_tester && TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) == 0)
      Alert("SWING BOT: chưa bật nút Algo Trading trên thanh công cụ, bot không thể vào lệnh.");
   g_ready = true;
   Refresh(true);
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   for(int k = 0; k < NTF; k++)
      if(g_t[k].on)
         SaveTrade(k);
   ObjectsDeleteAll(0, PFX);
   ShiftChart(false);
   ChartRedraw(0);
  }

void OnTick()
  {
   if(!g_ready || !SymbolInfoTick(g_sym, g_tk) || g_tk.bid <= 0.0 || g_tk.ask <= 0.0)
      return;
   //--- canh lệnh trước, tính chỉ báo và vẽ sau
   CheckOffset();
   CheckNewDay();
   CheckDailyLoss();
   for(int k = 0; k < NTF; k++)
      ManageTrade(k);
   UpdateSuites();
   UpdateStats();
   for(int k = NTF - 1; k >= 0; k--)      // khung lớn trước
      JudgeSignal(k);
   for(int k = NTF - 1; k >= 0; k--)
      TryEntry(k);
   if(!g_reported && g_s[0].ok && g_s[1].ok && g_s[2].ok)
     {
      g_reported = true;
      StartReport();
     }
   Refresh(false);
  }

void OnTimer()
  {
   if(!g_ready || g_tester)
      return;
   //--- đang chờ đóng lệnh (nút bấm / sàn từ chối lần trước): thử lại mà không cần chờ tick
   for(int k = 0; k < NTF; k++)
      if(g_t[k].on && g_t[k].why != WHY_NONE && SymbolInfoTick(g_sym, g_tk) && g_tk.bid > 0.0 && g_tk.ask > 0.0)
         ManageTrade(k);
   //--- gắn bot lúc thị trường đóng cửa: vẫn tính và vẽ chỉ báo để xem, sóng vừa xác nhận vẫn được xét khi có giá
   for(int k = 0; k < NTF; k++)
      if(!g_s[k].ok && NowMs() >= g_s[k].retryMs && g_s[k].Load())
         CheckSignal(k);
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
      g_barPx = MathPow(2.0, (double)ChartGetInteger(0, CHART_SCALE));
      if(w != g_width)
        {
         g_width = w;
         ShiftChart(true);
         Refresh(true);
        }
      return;
     }
   if(id == CHARTEVENT_OBJECT_DELETE)
     {
      //--- ai đó xóa object của bảng: vẽ lại từ đầu
      if(StringFind(sparam, PFX) == 0 && StringFind(sparam, PFX + "L_") != 0 && StringFind(sparam, PFX + "S_") != 0 && StringFind(sparam, PFX + "I_") != 0 && StringFind(sparam, PFX + "H_") != 0)
         ResetDraw();
      return;
     }
   if(id != CHARTEVENT_OBJECT_CLICK || StringFind(sparam, PFX) != 0)
      return;
   string n = StringSubstr(sparam, StringLen(PFX));
   if(n == "bBuy")
      g_buy = !g_buy;
   else
      if(n == "bSell")
         g_sell = !g_sell;
      else
         if(n == "bPause")
            g_paused = !g_paused;
         else
            if(n == "bInfo")
               g_info = !g_info;
            else
               if(n == "bFilter")
                  g_filter = (g_filter + 1) % 3;
               else
                  if(n == "bLock")
                    {
                     g_lock = (g_lock + 1) % 3;
                     Log(LockHelp(), C_GOLD);
                    }
                  else
                     if(StringLen(n) == 3 && StringSubstr(n, 0, 2) == "bT")
                       {
                        int k = (int)StringToInteger(StringSubstr(n, 2));
                        if(k < 0 || k >= NTF)
                           return;
                        g_tf[k] = !g_tf[k];
                       }
                     else
                        if(n == "bClose")
                          {
                           if(g_handMs > GetTickCount64())
                             {
                              g_handMs = 0;
                              for(int k = 0; k < NTF; k++)
                                 if(g_t[k].on && g_t[k].why == WHY_NONE)
                                   {
                                    g_t[k].why = WHY_HAND;
                                    SaveTrade(k);
                                   }
                             }
                           else
                              g_handMs = GetTickCount64() + 4000;
                          }
                        else
                           return;
   SaveToggles();
   g_stateMs = 0;
   ResetDraw();
   Refresh(true);
  }
//+------------------------------------------------------------------+
