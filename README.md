# Hoi1986 — EA MetaTrader 5

| EA | Mô tả | Tài liệu |
|---|---|---|
| **StraddleTrail** (mới nhất) | Video 4–5: cặp Buy Stop / Sell Stop kéo theo giá (±1.04), SL 1.30, TP 15, giữ SL tới khi lãi 0.65 rồi trailing 0.35, không đảo chiều | [docs/StraddleTrail.md](docs/StraddleTrail.md) |
| **StopReverseTrail** | Video 1–3: cặp Buy Stop / Sell Stop, trailing stop bám giá, chạm SL thì đảo chiều ngay | Tài liệu này |
| MomentumStopScalper (cũ) | EA scalping theo động lượng | [docs/MomentumStopScalper.md](docs/MomentumStopScalper.md) |

Mã nguồn: [`MQL5/Experts/StraddleTrail.mq5`](MQL5/Experts/StraddleTrail.mq5) · [`MQL5/Experts/StopReverseTrail.mq5`](MQL5/Experts/StopReverseTrail.mq5) · Preset: [`MQL5/Presets/`](MQL5/Presets/)

Phần dưới đây mô tả **StopReverseTrail** (video 1–3). Hai EA dùng chung một bộ máy, nên mục 4 (cài đặt), 5 (nhiều sàn, USD/ECN/CENT), 6 (kiểm thử) và 8 (rủi ro) áp dụng cho cả hai.

---

## 1. Phân tích video

Cả 3 video đều là MT5, **XAUUSD khung M1**, luôn chỉ có **1 lệnh** tại một thời điểm, không bao giờ đặt TP. Đơn vị dưới đây là giá vàng ($). Với vàng, EA tính **1 pip = 0.01$**, nên **100 pip = 1.00$**.

### Video 1 (ngày 4/12, tốc độ thật, spread 0.06, lot 1, số dư 13,922.60)

| Thời điểm | Quan sát trên biểu đồ | Kết luận |
|---|---|---|
| 0:00 – 0:17 | Lệnh SELL 3722.210, SL kéo dần xuống 3723.105 → 3722.952 → 3722.590 → 3722.483 → 3722.317 → 3721.934 → 3721.624 → 3720.924 → 3720.910 | Trailing bám giá: SL = **Ask thấp nhất + 1.00** (3719.910 + 1.000 = 3720.910). Bước nhỏ, chỉ dời theo hướng có lời |
| 0:17 | SELL chạm SL 3720.910 → mở ngay **BUY 3720.994** | **Stop & Reverse**: chạm SL là vào lệnh ngược chiều theo giá thị trường |
| 0:33 | BUY 3720.994 bị đóng quanh 3723.8 (lãi ≈ 2.8$) → **không** đảo chiều | Ngoại lệ duy nhất: lệnh vừa đóng lãi lớn thì không đảo chiều, quay về đặt cặp lệnh chờ |
| 0:37 | Bid/Ask = 3724.709 / 3724.769. Đặt **Buy Stop 3725.769** (SL 3724.769) và **Sell Stop 3723.709** (SL 3724.709) | Không có lệnh thì đặt cặp lệnh chờ: Buy Stop = Ask + 1.00, Sell Stop = Bid − 1.00, SL cách giá lệnh 1.00. Đặt sau khi đóng lệnh khoảng **3 giây** |
| 0:40 – 0:41 | Buy Stop khớp ở 3726.300 (trượt giá), Sell Stop bị xoá | **OCO**: một bên khớp thì xoá bên kia |
| 0:41 – 1:00 | BUY 3726.300, SL 3724.769 → 3725.386 → 3725.714 → 3726.237 | Trailing: SL = **Bid cao nhất − 1.00**. Trailing chạy ngay cả khi SL còn ở vùng lỗ |
| 1:00 | SELL 3725.942 chạm SL 3724.862 → **BUY 3724.894**, SL 3723.894 | Đảo chiều: SL lệnh mới = giá vào − 1.00 |
| 1:05 | BUY chạm SL → **SELL 3725.115**, SL 3726.115 | Đảo chiều: SL lệnh mới = giá vào + 1.00 |

### Video 2 (ngày 27/11, tua nhanh ~5x)

| Quan sát | Kết luận |
|---|---|
| Khoảng cách lệnh chờ, SL và trailing đều là **0.50** | Cùng logic với video 1, chỉ khác thông số (50 pip) |
| SL dời 3634.288 → 3634.184 khi Ask thấp nhất là 3633.684 | Trailing = Ask + 0.50 |
| SELL 3632.320 có SL ban đầu 3632.880 (= Ask lúc vào lệnh + 0.50, không phải giá vào + 0.50) | SL ban đầu tính từ **giá đóng lệnh** (Ask với lệnh Sell, Bid với lệnh Buy) → `InpSLFromClosePrice = true` |

### Video 3 (ngày 20/8, tua nhanh ~3.5x, lot 1.5, spread 0.09)

| Quan sát | Kết luận |
|---|---|
| SELL 4521.246: SL 4521.599 → 4521.382 → 4521.150, rồi **đứng yên khoảng 100 giây** dù giá đã đi có lợi | SL dừng ngay sau giá vào (hoà vốn + một chút) |
| Sau đó SL nhảy 4518.608 → 4517.878 → 4516.720 | Trailing chỉ bám giá trở lại khi lãi đủ lớn (ước lượng ~3.5$), khoảng cách ~0.70 |

Video 3 là biến thể "có ngưỡng kích hoạt trailing". EA làm lại bằng `InpTrailStartPips` + `InpBELockPips` (xem mục 3).

---

## 2. Logic EA (StopReverseTrail)

```
              ┌──────────── KHÔNG CÓ LỆNH ────────────┐
              │ chờ InpFlatWaitSec giây sau lần đóng   │
              │ Buy Stop  = Ask + X   SL = giá − SL    │
              │ Sell Stop = Bid − X   SL = giá + SL    │
              └───────────────────┬────────────────────┘
                                  │ 1 bên khớp → xoá bên kia (OCO)
                                  ▼
              ┌──────────── ĐANG CÓ 1 LỆNH ───────────┐
              │ Buy : SL = max(SL, Bid − T)            │
              │ Sell: SL = min(SL, Ask + T)            │
              │ (bước ≥ InpTrailingStepPips, ≥ 250 ms) │
              └───────────────────┬────────────────────┘
                                  │ lệnh đóng bởi SL
                 ┌────────────────┴─────────────────┐
     lãi < InpReverseMaxProfitPips        lãi ≥ InpReverseMaxProfitPips
                 │                                   │
                 ▼                                   ▼
   mở NGAY lệnh ngược chiều             quay lại "KHÔNG CÓ LỆNH"
   (giá thị trường, SL = giá ∓ SL)
```

Chi tiết kỹ thuật:

- **Nhận biết lệnh đóng bởi SL**: dùng `OnTradeTransaction`, đọc `DEAL_REASON_SL` của deal đóng lệnh. Nếu sàn không ghi lý do này thì so giá khớp với SL cuối cùng EA đã đặt. Khi giá nhảy qua SL trước khi sàn kịp dời SL (gap), EA tự đóng lệnh, và lần đóng đó cũng được coi là "chạm SL".
- **Phản ứng nhanh**: ngoài `OnTick`, EA còn chạy timer 100 ms ngay sau khi đóng lệnh, để lệnh đảo chiều được mở ngay cả khi không có tick mới.
- **Chống spam sàn**: 2 lần sửa SL cách nhau ít nhất `InpModifyIntervalMs` (mặc định 250 ms). Khi lỗi, EA chờ lùi dần (backoff).
- **1 lệnh tại một thời điểm**, chạy được cả tài khoản **Hedging** lẫn **Netting**.

---

## 3. Tham số

| Nhóm | Tham số | Mặc định | Ý nghĩa |
|---|---|---|---|
| Lệnh chờ | `InpEntryPips` | 100 | Khoảng cách Buy Stop / Sell Stop so với Ask / Bid (pip) |
| | `InpFlatWaitSec` | 3 | Số giây chờ sau khi đóng lệnh mới đặt cặp lệnh chờ |
| | `InpPendingFollowPips` | 0 | Kéo cặp lệnh chờ theo giá khi giá đi xa thêm X pip (0 = giữ nguyên, như video) |
| Đảo chiều | `InpReverseOnSL` | true | Chạm SL thì mở ngay lệnh ngược chiều |
| | `InpReverseMaxProfitPips` | 200 | Không đảo chiều nếu lệnh vừa đóng lãi ≥ X pip (0 = luôn đảo) |
| | `InpReverseWindowSec` | 10 | Chỉ đảo chiều trong X giây sau khi SL khớp |
| Khối lượng | `InpLotMode` | Theo số dư | `Lot cố định` / `Lot theo số dư` / `Lot theo % rủi ro` |
| | `InpFixedLot` | 0.01 | Lot khi chọn chế độ lot cố định |
| | `InpLotPerStep`, `InpBalanceStep` | 0.01 / 139 | 0.01 lot cho mỗi 139 số dư, đúng tỉ lệ video 1 (1 lot / 13,922) |
| | `InpRiskPercent` | 0.7 | % số dư chấp nhận mất nếu chạm SL ban đầu (chế độ rủi ro) |
| | `InpMaxLot` | 0 | Lot tối đa (0 = theo giới hạn của sàn) |
| SL / Trailing | `InpStopLossPips` | 100 | SL ban đầu (pip) |
| | `InpSLFromClosePrice` | false | SL tính từ giá đóng lệnh (Bid/Ask) thay vì giá vào (video 2 = true) |
| | `InpTrailingPips` | 100 | Trailing: SL cách giá đóng lệnh X pip (0 = tắt) |
| | `InpTrailingStepPips` | 1 | Bước dời SL tối thiểu |
| | `InpTrailStartPips` | 0 | Lãi tối thiểu để SL được vượt qua điểm hoà vốn (0 = trailing ngay, như video 1 và 2) |
| | `InpBELockPips` | 10 | Khi chưa đủ lãi tối thiểu, SL dừng ở giá vào ± X pip (video 3) |
| | `InpHoldSLUntilStart` | false | `true`: khi chưa đủ lãi tối thiểu thì giữ nguyên SL ban đầu, không kéo (cách chạy của video 4–5) |
| | `InpTakeProfitPips` | 0 | TP (0 = không đặt, như cả 3 video) |
| Bộ lọc | `InpMaxSpreadPips` | 50 | Spread tối đa để vào lệnh (0 = tắt) |
| | `InpDeletePendingOnFilter` | true | Xoá cặp lệnh chờ khi bộ lọc chặn |
| | `InpUseTimeFilter` + giờ/phút | tắt, 1:05 – 23:50 | Giờ giao dịch theo giờ máy chủ |
| Bảo vệ | `InpMaxDailyLossPct` | 0 | Lỗ tối đa trong ngày, % số dư đầu ngày (0 = tắt) |
| | `InpDailyTargetPct` | 0 | Mục tiêu lãi trong ngày (0 = tắt) |
| Khác | `InpMagic` | 20261204 | Magic number (mỗi biểu đồ nên dùng một số riêng) |
| | `InpSlippagePips` | 10 | Trượt giá tối đa cho lệnh thị trường |
| | `InpModifyIntervalMs` | 250 | Khoảng cách tối thiểu giữa 2 lần sửa SL |
| | `InpDeletePendingOnExit` | true | Xoá lệnh chờ khi gỡ EA khỏi biểu đồ |
| | `InpShowPanel` | true | Hiện bảng thông tin trên biểu đồ |

### Preset theo từng video (`MQL5/Presets/`)

| File | Lệnh chờ | SL | SL từ giá đóng | Trailing | Ngưỡng trailing | Giữ hoà vốn | Không đảo khi lãi ≥ | Chờ |
|---|---|---|---|---|---|---|---|---|
| `SRT_Video1_XAUUSD.set` | 100 | 100 | không | 100 | 0 | – | 200 | 3 s |
| `SRT_Video2_XAUUSD.set` | 50 | 50 | có | 50 | 0 | – | 200 | 0 s |
| `SRT_Video3_XAUUSD.set` *(ước lượng)* | 100 | 100 | không | 70 | 350 | 10 | 0 (luôn đảo) | 3 s |

Cả 3 preset đều dùng lot theo số dư (0.01 lot / 139), không TP, spread tối đa 50 pip.

---

## 4. Cài đặt và biên dịch ra `.ex5`

1. MT5 → **File → Open Data Folder**.
2. Chép `StopReverseTrail.mq5` và `StraddleTrail.mq5` vào `MQL5/Experts/`, và các file `.set` vào `MQL5/Presets/`.
3. Mở **MetaEditor** (F4), mở từng file `.mq5`, bấm **F7 (Compile)**. Các file `StopReverseTrail.ex5` và `StraddleTrail.ex5` được tạo cùng thư mục.
4. Trong MT5: Navigator → Expert Advisors → Refresh → kéo EA vào biểu đồ **XAUUSD** (hoặc tên có hậu tố của sàn, ví dụ `XAUUSDm`, `XAUUSD.e`, `XAUUSD.r`, `XAUUSD+`). Video 1–3 dùng M1, video 4–5 dùng M5; EA chạy theo tick nên khung thời gian không ảnh hưởng.
5. StopReverseTrail: tab **Inputs → Load** để nạp preset của video 1, 2 hoặc 3. StraddleTrail đã có sẵn thông số video 4–5, không cần nạp. Bật nút **Algo Trading**.

### Bot không vào lệnh?

1. **EA chỉ chạy trên MT5 máy tính (Windows/Mac) hoặc VPS.** App MT5 trên điện thoại không chạy được EA, chỉ dùng để xem lệnh mà EA đặt. Máy tính hoặc VPS phải mở MT5 liên tục.
2. **Góc trên bên phải biểu đồ** phải có tên EA kèm biểu tượng mũ màu xanh. Mũ xám nghĩa là EA chưa được phép giao dịch.
3. **Dòng `TRANG THAI`** (dòng thứ 2 của bảng EA ở góc trên bên trái) ghi lý do. Từ StraddleTrail v1.01 / StopReverseTrail v1.11, EA còn hiện cửa sổ cảnh báo (Alert) khi gặp lỗi cần người dùng sửa.

| `TRANG THAI` bắt đầu bằng | Cách xử lý |
|---|---|
| `Nut 'Algo Trading' ... dang TAT` | Bấm nút **Algo Trading** trên thanh công cụ cho chuyển màu xanh |
| `EA chua duoc phep giao dich` | Bấm F7 trên biểu đồ → tab **Common** → tích **Allow Algo Trading** → OK |
| `Tai khoan khong duoc giao dich` | Đang đăng nhập bằng mật khẩu **investor** (chỉ xem). Đăng nhập lại bằng mật khẩu chính |
| `San khong cho phep giao dich bang EA` | Sàn tắt giao dịch tự động cho tài khoản này: hỏi sàn hoặc dùng tài khoản khác |
| `San khong cho mo lenh moi tren ma ...` | Sai symbol. Mở biểu đồ vàng có trong Market Watch của đúng tài khoản (tên có thể có hậu tố như `XAUUSDm`, `XAUUSDc`, `XAUUSD.e`) |
| `Spread cao ... > toi da ...` | Spread vàng lớn hơn 0.50$ (`InpMaxSpreadPips = 50`). Chờ spread giảm, hoặc tăng `InpMaxSpreadPips` |
| `Khong du ky quy ...` | Nạp thêm tiền hoặc giảm lot |
| `Dat lenh cho THAT BAI` hoặc `San vua tu choi lenh` | Đọc dòng **`Loi gan nhat`** trên bảng (mã lỗi của sàn kèm cách sửa), hoặc tab **Experts** |
| `Chua nhan duoc gia` | Thị trường đóng cửa hoặc chưa kết nối |
| `Cho gia cham lenh cho` | **EA đang chạy bình thường.** Đã đặt Buy Stop và Sell Stop cách giá ±1.04 (StraddleTrail) hoặc ±1.00 (StopReverseTrail). Lệnh chỉ khớp khi giá chạm mức lệnh chờ. StraddleTrail còn kéo lệnh chờ theo giá, nên giá phải chạy một mạch đủ 1.04 theo một chiều. Lệnh chờ nằm ở tab **Trade** (điện thoại: mục lệnh chờ) |
| `Dang giu lenh, trailing SL` | Đang có lệnh mở |

4. Vẫn chưa rõ thì chụp màn hình biểu đồ (thấy bảng EA) và tab **Experts**, **Journal** rồi gửi lại.

---

## 5. Chạy trên nhiều sàn và nhiều loại tài khoản

EA tự đọc thông số của symbol, nên không cần sửa mã cho từng sàn (Vantage, GTC, KVB, Exness…):

| Khác biệt giữa các sàn | EA xử lý |
|---|---|
| Vàng 2 hoặc 3 số lẻ | 1 pip luôn là 0.01$ |
| Hậu tố symbol (`XAUUSDm`, `.r`, `+`, …) | Dùng symbol của biểu đồ đang gắn |
| Kiểu khớp lệnh FOK / IOC / RETURN | Tự chọn kiểu sàn cho phép. Sàn báo sai kiểu thì thử kiểu khác |
| Kiểu hết hạn lệnh chờ (GTC / DAY / SPECIFIED) | Tự chọn |
| Stops level, freeze level | Khoảng cách lệnh chờ / SL tự nới ra cho đủ. Không sửa SL khi giá nằm trong freeze level |
| Lot min / max / step | Tự làm tròn. Kiểm tra ký quỹ trước khi đặt lệnh |
| Sàn ECN không nhận SL trong lệnh thị trường | Mở lệnh không SL, rồi đặt SL ngay sau đó |
| Symbol chỉ cho Buy hoặc chỉ cho Sell | Chỉ đặt chiều được phép |
| Hedging / Netting | Đều chạy được (EA chỉ giữ 1 lệnh) |

**Tài khoản CENT**: số dư tính bằng cent (100$ nạp = 10,000 USC). Chế độ lot theo số dư tự cho ra lot tương ứng, vì tỉ lệ lot/số dư không đổi. Nếu sàn để contract size của vàng cent khác thường, nên dùng **lot theo % rủi ro** (`InpLotMode = 2`): chế độ này tính theo giá trị tick thật của sàn.

**Tài khoản USD / ECN**: dùng mặc định. Với tài khoản ECN có phí hoa hồng, nhớ cộng phí vào chi phí mỗi lệnh (xem mục 7).

**Số dư nhỏ**: dưới 139$ (hoặc 139 USC), lot theo số dư vẫn làm tròn lên lot tối thiểu 0.01, nên rủi ro thực tế cao hơn tỉ lệ trong video.

---

## 6. Kiểm thử (Strategy Tester)

- Model: **Every tick based on real ticks**. Các model khác cho kết quả sai, vì chiến lược sống nhờ từng tick và SL rất gần.
- Symbol XAUUSD, khung M1. Nên test trên dữ liệu của chính sàn sẽ chạy thật.
- Trong tester, EA dùng thời gian của tick (`time_msc`) thay cho đồng hồ máy, nên các khoảng chờ 3 giây và 250 ms vẫn đúng.
- Nên chạy **tài khoản demo** ít nhất vài ngày trước khi chạy tiền thật.

---

## 7. Những điểm chưa chắc chắn

Các điểm dưới đây được suy ra từ video, không phải đọc được trực tiếp:

1. **Ngoại lệ không đảo chiều (video 1, 0:33)** chỉ xuất hiện **1 lần**. Ngưỡng `InpReverseMaxProfitPips = 200` (2.00$) là suy luận từ lần đó. Lý do thật có thể khác, ví dụ lệnh được đóng tay. Đặt `0` nếu muốn lúc nào cũng đảo chiều.
2. **Thông số video 3** (ngưỡng ~3.5$, trailing ~0.70) chỉ là ước lượng từ video tua nhanh.
3. **Độ trễ dời SL** trên video (1–3 giây) được coi là trễ hiển thị hoặc xử lý. EA dời SL theo từng tick (tối đa 4 lần/giây).
4. **Lệnh đầu tiên** trước khi video 1 bắt đầu không thấy được. EA luôn khởi động bằng cặp lệnh chờ.
5. **Chưa biên dịch được** trong môi trường viết mã này (không có MetaEditor). Mã đã được rà soát thủ công. Nếu F7 báo lỗi, gửi lại nội dung lỗi để sửa.

---

## 8. Cảnh báo rủi ro

- Khi thị trường đi ngang và giật hai chiều, mỗi lần đảo chiều mất khoảng **1.00$ × lot + spread (+ phí)**. Chuỗi thua liên tiếp có thể dài.
- Video chỉ cho thấy những đoạn chạy đẹp, không phải kết quả dài hạn.
- Một số sàn hạn chế scalping, giữ lệnh dưới vài phút, hoặc sửa lệnh quá dày. Đọc kỹ điều khoản sàn trước khi chạy.
- Trượt giá khi tin mạnh có thể làm lệnh đóng xa SL. Nên bật bộ lọc spread, bộ lọc giờ và giới hạn lỗ ngày.
- Đây là công cụ hỗ trợ, không bảo đảm lợi nhuận. Chỉ giao dịch bằng số tiền có thể chấp nhận mất.
