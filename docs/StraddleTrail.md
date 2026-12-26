# StraddleTrail: EA dựng lại từ video 4 và 5

Mã nguồn: [`MQL5/Experts/StraddleTrail.mq5`](../MQL5/Experts/StraddleTrail.mq5) · Preset: [`MQL5/Presets/STR_Video4_5_XAUUSD.set`](../MQL5/Presets/STR_Video4_5_XAUUSD.set)

Thông số mặc định của EA đã đúng như video. Gắn EA vào biểu đồ là chạy, không cần nạp preset (preset chỉ để khôi phục mặc định).

---

## 1. Chiến lược tóm tắt

1. **Không có lệnh**: đặt cùng lúc Buy Stop = Ask + 1.04 và Sell Stop = Bid − 1.04. Mỗi lệnh chờ có SL cách giá lệnh **1.30** và TP cách **15.00**.
2. **Kéo lệnh chờ theo giá**: giá giảm thì Buy Stop dời xuống, giá tăng thì Sell Stop dời lên, luôn giữ cách giá 1.04. Mỗi lần dời khi lệch từ 0.10 trở lên; SL và TP dời theo. Lệnh chờ không bao giờ bị đẩy ra xa giá.
3. **Một bên khớp**: xoá ngay lệnh chờ bên kia (OCO).
4. **Đang có lệnh**: **giữ nguyên SL ban đầu** (cách giá vào 1.30) cho tới khi lãi đạt **0.65**. Từ đó SL bám giá cách **0.35** (Buy: Bid − 0.35, Sell: Ask + 0.35). Lần đầu dời, SL nhảy qua điểm hoà vốn ít nhất +0.30, nên lệnh không còn lỗ.
5. **Lệnh đóng** (chạm SL hoặc trailing): **không đảo chiều**. Khoảng 1 giây sau, EA đặt lại cặp lệnh chờ mới.

Đơn vị ở đây là giá vàng ($). EA tính 1 pip = 0.01$, nên 1.04$ = 104 pip, 1.30$ = 130 pip, 0.35$ = 35 pip.

---

## 2. Phân tích video 4 (MT5 điện thoại, XAUUSD.e M5, lot 2, 79 giây)

Video quay lúc 22:26:42 giờ điện thoại, tức 17:26:42 giờ sàn. Lãi/lỗ hiện trên biểu đồ đã trừ phí hoa hồng 8$ cho 2 lot, nên đây là tài khoản ECN. Spread khoảng 0.06.

| Thời điểm | Quan sát | Kết luận |
|---|---|---|
| 0:00 | Buy Stop 2 @ 3773.61 (TP 3788.61), Sell Stop 2 @ 3771.97 (SL 3773.27, TP 3756.97). Bid 3773.00 | TP = giá lệnh ± 15.00, SL = giá lệnh ± 1.30 |
| 0:06 – 0:11 | Giá giảm 3772.36 → 3772.06. Buy Stop dời xuống 3773.61 → 3773.45 → 3773.39 → 3773.29 → 3773.24, luôn ≈ Bid + 1.10 (= Ask + 1.04). Sell Stop đứng yên | Lệnh chờ bị giá bỏ xa thì được kéo theo. Lệnh chờ gần giá thì giữ nguyên |
| 0:11.5 | Sell Stop khớp → **SELL 2 @ 3771.97**. Buy Stop biến mất cùng lúc | OCO |
| 0:12 – 0:27 | SL **đứng yên 3773.27**, dù lệnh lúc lỗ −132$, lúc lãi +58$ (lãi 0.29) | Chưa đủ lãi thì không trailing |
| 0:27.5 | Lãi ≈ 0.69 → SL nhảy thẳng xuống **3771.63** (dưới giá vào 0.34) | Bắt đầu trailing khi lãi ≥ 0.65 |
| 0:28 – 0:40 | SL 3771.50 → 3770.94 → 3770.75 → 3770.62 → 3770.56 → 3770.51 → 3770.40 → 3770.31 → 3769.83 → 3769.69 → 3769.64 | SL = Ask thấp nhất + 0.35 |
| 0:41 | Giá hồi, chạm SL → **đóng +466$** (lịch sử: 3771.97 → 3769.64) | |
| 0:42 | **Không đảo chiều.** Cặp lệnh chờ mới: Buy Stop 3770.96 (SL 3769.66, TP 3785.96), Sell Stop 3768.85 (SL 3770.15, TP 3753.85). Bid 3769.89 | Đặt lại sau khoảng 1 giây. 3768.85 = 3769.89 − 1.04 |
| 0:44 – 0:47 | Giá tăng → Sell Stop dời lên 3768.85 → 3769.21 → 3769.53 → 3769.59, TP dời theo 3753.85 → 3754.21 → 3754.53 → 3754.59. Buy Stop đứng yên | 3769.21 = Bid 3770.25 − 1.04 |
| 0:47.5 | Buy Stop khớp → **BUY 2 @ 3770.96**, xoá Sell Stop | OCO |
| 0:48 – 1:11 | SL **đứng yên 3769.66**, dù lỗ tới −142$ và lãi tới +114$ (lãi 0.61) | Chưa đủ 0.65 thì không trailing |
| 1:12 – 1:17 | Lãi ≥ 0.65 → SL nhảy lên ≈ 3771.40, rồi bám Bid − 0.35 tới **3771.74** | |
| 1:17.5 | Giá giảm chạm SL → **đóng +156$** (lịch sử: 3770.96 → 3771.74) | |
| 1:18.5 | Cặp lệnh chờ mới: Buy Stop 3772.47 (Bid 3771.40) | Lại không đảo chiều |

## 3. Phân tích video 5 (lot 1, 25 giây, có màn hình lịch sử)

| Thời điểm | Quan sát |
|---|---|
| 0:00 | Buy Stop 1 @ 3769.54 (TP 3784.54), Sell Stop 1 @ 3767.85 (SL 3769.15, TP 3752.85). Bid 3768.61 |
| 0:01.5 | Giá giảm → Buy Stop dời 3769.54 → 3769.42 |
| 0:03 | Sell Stop khớp → **SELL 1 @ 3767.85**, xoá Buy Stop |
| 0:03 – 0:09.5 | SL đứng yên 3769.15 khi lãi còn ≤ 0.50 |
| 0:10 | Lãi 0.71 → SL nhảy qua hoà vốn, rồi bám Ask + 0.35: 3767.25 → 3767.15 |
| 0:12.5 | Chạm SL → **đóng +70$** (lịch sử: 3767.85 → 3767.15) |
| 0:13.5 | Cặp lệnh chờ mới: Buy Stop 3768.01 = Ask 3766.97 + 1.04 |
| 0:15 – hết | Màn hình **Lịch sử**: 34 lệnh liên tục từ 17:21:50 tới 17:42:05 |

### Lịch sử 34 lệnh (giờ đóng lệnh, giờ sàn)

| # | Giờ | Lệnh | Vào → Ra | Lãi ($) |
|---|---|---|---|---|
| 1 | 17:21:50 | buy 2 | 3772.68 → 3771.38 | −260 |
| 2 | 17:22:30 | sell 2 | 3771.34 → 3772.64 | −260 |
| 3 | 17:23:27 | sell 2 | 3771.54 → 3769.93 | +322 |
| 4 | 17:23:57 | sell 2 | 3769.59 → 3770.89 | −260 |
| 5 | 17:24:35 | buy 2 | 3771.74 → 3772.16 | +84 |
| 6 | 17:25:25 | buy 2 | 3773.28 → 3773.58 | +60 |
| 7 | 17:25:56 | sell 2 | 3772.60 → 3772.29 | +62 |
| 8 | 17:26:35 | sell 2 | 3771.80 → 3773.10 | −260 |
| 9 | 17:27:23 | sell 2 | 3771.97 → 3769.64 | +466 (video 4) |
| 10 | 17:27:59 | buy 2 | 3770.96 → 3771.74 | +156 (video 4) |
| 11 | 17:28:11 | buy 2 | 3772.47 → 3772.84 | +74 |
| 12 | 17:29:10 | sell 2 | 3772.12 → 3770.88 | +248 |
| 13 | 17:30:03 | buy 2 | 3771.66 → 3770.36 | −260 |
| 14 | 17:30:18 | buy 2 | 3771.95 → 3772.47 | +104 |
| 15 | 17:30:47 | sell 2 | 3771.66 → 3770.30 | +272 |
| 16 | 17:31:20 | buy 2 | 3771.43 → 3772.22 | +158 |
| 17 | 17:31:45 | sell 2 | 3771.52 → 3772.82 | −260 |
| 18 | 17:32:04 | sell 2 | 3771.62 → 3772.92 | −260 |
| 19 | 17:32:27 | buy 2 | 3774.12 → 3774.83 | +142 |
| 20 | 17:32:44 | sell 2 | 3773.80 → 3773.35 | +90 |
| 21 | 17:33:46 | buy 2 | 3774.75 → 3776.05 | +260 |
| 22 | 17:34:02 | buy 2 | 3777.08 → 3777.58 | +100 |
| 23 | 17:34:57 | sell 2 | 3776.31 → 3774.87 | +288 |
| 24 | 17:35:03 | sell 2 | 3774.81 → 3774.48 | +66 |
| 25 | 17:35:29 | buy 2 | 3775.47 → 3775.87 | +80 |
| 26 | 17:36:00 | sell 2 | 3775.02 → 3774.43 | +118 |
| 27 | 17:37:47 | sell 2 | 3772.95 → 3774.25 | −260 |
| 28 | 17:38:14 | sell 2 | 3772.85 → 3770.70 | +430 |
| 29 | 17:39:04 | buy 2 | 3771.43 → 3770.13 | −260 |
| 30 | 17:40:15 | sell 2 | 3769.61 → 3768.24 | +274 |
| 31 | 17:40:54 | sell 2 | 3768.05 → 3766.42 | +326 |
| 32 | 17:41:15 | buy 2 | 3766.81 → 3767.25 | +88 |
| 33 | 17:41:47 | buy 1 | 3768.26 → 3768.56 | +30 |
| 34 | 17:42:05 | sell 1 | 3767.85 → 3767.15 | +70 (video 5) |

Tổng kết tài khoản trên màn hình: nạp 180,000; rút −189,000; lợi nhuận 48,471.06; hoa hồng −2,835.38; **số dư 36,635.68**.

Rút ra từ lịch sử:

- **9 lệnh thua, lệnh nào cũng đúng −1.30** (−260$ với 2 lot). SL ban đầu cố định 1.30, không bị kéo trước khi có lãi.
- **25 lệnh thắng**, nhỏ nhất **+0.30** (lệnh 6 và 33) = 0.65 − 0.35. Lớn nhất +2.33 (lệnh 9). Không lệnh nào chạm TP 15.00.
- Thua xong thì lệnh sau **không** phải lệnh ngược chiều theo giá thị trường. Ví dụ: lệnh 8 SELL thua ở 3773.10, lệnh 9 lại là SELL 3771.97, khớp từ cặp lệnh chờ mới.
- Trong 20 phút: lãi gộp +4,368$, lỗ −2,340$, ròng **≈ +2,028$** trước phí hoa hồng.

---

## 4. Kiểm chứng bằng mô phỏng

Tôi chạy đúng luật của EA (1.04 / bước kéo 0.10 / SL 1.30 / giữ SL tới lãi 0.65 / trailing 0.35, spread 0.06) trên chuỗi Bid đọc từ từng khung hình 0.5 giây của video 4:

| Sự kiện | Video / lịch sử | Mô phỏng EA |
|---|---|---|
| SELL khớp | 3771.97 lúc 0:11.5 | 3771.97 lúc 0:11.5 |
| SL bắt đầu dời | 0:27.5 | 0:27.5 |
| SELL đóng | 3769.64 | 3769.63 |
| Cặp lệnh chờ mới | 3770.96 / 3768.85 | 3770.99 / 3768.85 |
| Sell Stop dời lên | 3769.21 → 3769.53 → 3769.59 | 3769.21 → 3769.51 → 3769.63 |
| BUY đóng | 3771.74 | 3771.74 |

Phần lệch vài cent là do video chỉ cho thấy giá mỗi 0.5 giây và spread thay đổi từng tick.

---

## 5. Tham số mặc định

| Tham số | Giá trị | Ý nghĩa |
|---|---|---|
| `InpEntryPips` | 104 | Buy Stop = Ask + 1.04, Sell Stop = Bid − 1.04 |
| `InpPendingFollowPips` | 10 | Kéo lệnh chờ theo giá mỗi khi lệch ≥ 0.10 |
| `InpFlatWaitSec` | 1 | Chờ 1 giây sau khi đóng lệnh rồi đặt cặp lệnh chờ mới |
| `InpStopLossPips` | 130 | SL ban đầu 1.30 |
| `InpTakeProfitPips` | 1500 | TP 15.00 |
| `InpTrailStartPips` | 65 | Bắt đầu trailing khi lãi ≥ 0.65 |
| `InpHoldSLUntilStart` | true | Trước đó giữ nguyên SL ban đầu |
| `InpTrailingPips` | 35 | SL bám giá cách 0.35 |
| `InpTrailingStepPips` | 1 | Bước dời SL 0.01 (tối đa 4 lần/giây) |
| `InpReverseOnSL` | false | Không đảo chiều |
| `InpLotMode` / `InpBalanceStep` | Theo số dư / 366 | 0.01 lot cho mỗi 366 số dư: 36,635 → 1 lot, khoảng 73,000 → 2 lot |
| `InpMagic` | 20261207 | Khác StopReverseTrail, nên chạy song song trên 2 biểu đồ được |

Các tham số còn lại (bộ lọc spread, giờ giao dịch, giới hạn lỗ ngày, panel…) giống StopReverseTrail, xem [tài liệu StopReverseTrail](StopReverseTrail.md#3-tham-số).

---

## 6. Cài đặt, sàn và loại tài khoản

- Cài đặt giống [StopReverseTrail mục 4](StopReverseTrail.md#4-cài-đặt-và-biên-dịch-ra-ex5), chỉ khác tên file: chép `StraddleTrail.mq5` vào `MQL5/Experts/`, mở MetaEditor, bấm **F7** để ra `StraddleTrail.ex5`.
- Gắn vào biểu đồ **XAUUSD** (mọi hậu tố: `XAUUSD.e`, `XAUUSDm`, `XAUUSD+`…). Khung thời gian không ảnh hưởng: EA chạy theo từng tick, video dùng M5.
- Chạy trên **GTC, Vantage, KVB, Exness** và mọi sàn MT5 khác, tài khoản **USD, ECN, CENT**, Hedging hoặc Netting. EA tự thích ứng số lẻ, kiểu khớp lệnh, stops/freeze level, lot step… (bảng ở [StopReverseTrail mục 5](StopReverseTrail.md#5-chạy-trên-nhiều-sàn-và-nhiều-loại-tài-khoản)).
- Tài khoản **CENT**: lot theo số dư tự quy đổi. Ví dụ số dư 36,635 USC (= 366$) cho 1.00 lot cent, tương đương 0.01 lot chuẩn, đúng tỉ lệ rủi ro như video. Nếu muốn rủi ro mỗi lệnh theo % thì đặt `InpLotMode = 2` và `InpRiskPercent` (ví dụ 0.35%).
- Sàn có **stops level lớn hơn 0.35** với vàng: EA tự nới trailing cho đủ khoảng cách tối thiểu. Kết quả khi đó sẽ khác video một chút.
- **Bot không vào lệnh?** Đọc dòng `TRANG THAI` trên bảng của EA và làm theo bảng ở [StopReverseTrail: Bot không vào lệnh?](StopReverseTrail.md#bot-không-vào-lệnh). Từ v1.01, EA ghi rõ lý do, hiện mã lỗi gần nhất của sàn kèm cách sửa, và bật cửa sổ cảnh báo khi người dùng cần xử lý (Algo Trading tắt, mật khẩu investor, sai symbol, thiếu ký quỹ…).

---

## 7. Những điểm chưa chắc chắn

1. **Khoảng cách 1.04**: đo từ nhiều lần đặt và kéo lệnh. Sell Stop = Bid − 1.04 khớp chính xác ở 2 lần thấy rõ giá (3768.85 và 3769.21), gần đúng ở các lần khác. Buy Stop = Bid + 1.07…1.10, tức Ask + 1.04 với spread 0.03–0.06. Có thể cài đặt gốc là "1.00 + bù phí/spread". Nếu muốn, chỉnh `InpEntryPips`.
2. **Bước kéo lệnh chờ 0.10**: suy từ dải dao động 1.10–1.20 giữa giá và Buy Stop. Ứng dụng điện thoại cập nhật trễ khoảng 0.5–1 giây, nên giá trị đúng có thể nằm trong khoảng 0.05–0.10.
3. **Ngưỡng bắt đầu trailing 0.65**: lịch sử cho thấy nó nằm trong khoảng 0.61 – 0.71. Chọn 0.65 vì lệnh thắng nhỏ nhất đúng +0.30 = 0.65 − 0.35.
4. **Lot**: lot 2 từ 17:21 tới 17:41:15, rồi lot 1 từ 17:41:47. Giả thuyết là lot tính theo số dư và giữa hai lệnh có rút tiền, khiến số dư còn 36,635. Có thể người dùng tự đổi lot. Muốn giống hệt, chọn `InpLotMode = 0` và đặt `InpFixedLot`.
5. **Thời gian chờ 1 giây** sau khi đóng lệnh: ước lượng từ video (0.5–1.5 giây, có trễ hiển thị).
6. **Chưa chạy thử trên MT5.** Mã đã biên dịch bằng MetaEditor: 0 lỗi, 0 cảnh báo. EA mới dùng chung bộ máy với StopReverseTrail, chỉ khác giá trị mặc định và thêm tuỳ chọn giữ SL. Chưa backtest trong Strategy Tester và chưa chạy trên tài khoản của sàn.

---

## 8. Rủi ro

- Mỗi lệnh thua mất **1.30 × lot × 100$** cộng phí. Lệnh thắng trung bình trong lịch sử chỉ khoảng 0.90, nên cần **tỉ lệ thắng trên khoảng 60%** mới có lãi sau phí. 20 phút trong video đạt 73.5%, nhưng thị trường giật hai chiều có thể kéo tỉ lệ này xuống thấp hơn nhiều.
- Lệnh chờ và SL rất gần giá: trượt giá khi có tin mạnh hoặc spread giãn sẽ làm kết quả xấu hơn. Nên bật bộ lọc spread (`InpMaxSpreadPips`) và cân nhắc bộ lọc giờ.
- EA sửa lệnh chờ và SL rất thường xuyên. Một số sàn giới hạn số lần sửa lệnh, hoặc không cho scalping dưới vài phút. Hãy đọc kỹ điều khoản và chạy **demo** trước.
- Video chỉ cho thấy một khoảng 20 phút giao dịch, không phải kết quả dài hạn.
