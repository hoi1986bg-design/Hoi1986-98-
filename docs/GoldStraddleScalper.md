# Gold Straddle Scalper – EA MT5 (MQL5) cho XAUUSD

EA được dựng lại từ video TikTok quay màn hình MT5 trên điện thoại (giao diện tiếng Đức, symbol `XAUUSD+`, chart M15, câu chữ "robots will never stop").

- Mã nguồn: [`MQL5/Experts/GoldStraddleScalper.mq5`](../MQL5/Experts/GoldStraddleScalper.mq5)
- File chạy (preset) cho XAUUSD: [`MQL5/Presets/GoldStraddleScalper_XAUUSD.set`](../MQL5/Presets/GoldStraddleScalper_XAUUSD.set)

> Tham số mặc định chính là thông số đọc được từ video:
> - **Vào lệnh:** Buy Stop = Ask + 1.00 và Sell Stop = Bid − 1.00. Hai lệnh chờ bám theo giá một chiều. Một lệnh khớp thì xóa lệnh kia (OCO), nên mỗi lúc chỉ có 1 lệnh.
> - **SL và TP:** SL 1.00 tính từ giá khớp thật. **Không có TP.**
> - **Chốt lời:** bằng trailing. Khi lãi ≥ 0.20 thì SL được dời đến cách giá 0.20.
> - **Khối lượng:** 0.01 lot cho mỗi 10 000 USD số dư.
>
> Phần nào đọc trực tiếp từ video, phần nào là ước lượng: xem mục 2 và mục 9.

---

## 1. Vì sao chạy XAUUSD không thấy TP và SL?

Có ba khả năng. Hãy xem bạn rơi vào trường hợp nào.

1. **Gắn nhầm EA BTC (`SwingBreakoutBTC`) vào XAUUSD.**
   - SL 500 / TP 1000 của EA đó tính theo **đơn vị giá BTC**.
   - Trên vàng (giá khoảng 3 700), SL và TP vì vậy nằm cách giá 500–1 000 USD, ngoài màn hình. Trông như lệnh không có SL/TP.
   - Lot cũng sai, vì rủi ro 5% được tính theo SL 500.
   - Đã sửa: từ nay `SwingBreakoutBTC` **từ chối chạy** trên XAUUSD và báo dùng EA này. EA BTC từ chối mọi symbol mà SL (tính theo đơn vị giá) ≥ 5% giá.
2. **Dùng `MomentumStopScalper`.** EA đó cố ý không đặt TP (giống video @yaser100x) và SL chỉ 0.30, rất sát giá.
3. **Bản thân video bot vàng.**
   - Trong tab Handel (Trade) của MT5 trên điện thoại, dòng lệnh thu gọn chỉ hiện giá vào → giá hiện tại và lãi/lỗ, **không hiện SL/TP**. Phải chạm vào dòng lệnh mới thấy.
   - Lịch sử thì cho thấy rõ:
     - Mỗi lệnh lỗ đều đóng đúng −1.00. Vậy luôn có SL 1.00 nằm trên máy chủ.
     - Không lệnh nào đóng ở một mức lãi cố định. Vậy **không có TP**.
     - Lãi được chốt bằng **trailing stop**: SL được dời theo giá, nên lệnh lãi cũng là lệnh "đóng ở SL", chỉ là SL đã nằm phía có lãi.

Với EA này:
- **SL** được gửi kèm ngay khi đặt lệnh chờ, nên nằm trên máy chủ sàn từ lúc khớp. Trên chart có đường SL, nhưng **không có đường TP** (đúng như video).
- **Muốn có TP:** đặt `InpTakeProfit` > 0. Ví dụ 0.50 thì lệnh chốt cứng khi lãi 0.50, trailing vẫn chạy song song.

## 2. Video cho thấy gì

| Quan sát (đọc trực tiếp từ video) | Số liệu |
|---|---|
| Số lệnh trong lịch sử đọc được | 149 lệnh (70 Buy, 79 Sell), từ 21:04:14 đến 22:52:24 giờ máy chủ (khoảng 108 phút, 1.38 lệnh/phút) |
| Số lệnh mở cùng lúc | Luôn chỉ 1. Ngay sau khi Sell khớp, lệnh Buy Stop còn lại bị xóa |
| Khoảng cách cặp lệnh chờ | Ví dụ: Sell khớp 3697.13, Buy Stop chờ ở 3699.24 (cách 2.11 = 2 × 1.00 + spread ~0.11) |
| Lệnh lỗ | 33/33 lệnh lỗ đúng **−1.00** (theo giá: giá đóng − giá vào), kể cả lệnh khớp bị trượt giá |
| Lệnh lãi | 114 lệnh. Lãi theo giá: trung vị 0.27, trung bình 0.496, lớn nhất 2.87. 27.6% số lệnh lãi dưới 0.10 |
| Lệnh hòa vốn | 2 lệnh đúng 0.00 (SL đã dời về đúng giá vào) |
| Khối lượng | 0.07 lot khi số dư dưới 80 000, 0.08 lot khi số dư từ 80 000 trở lên. **149/149 lệnh** khớp quy tắc 0.01 lot / 10 000 số dư, làm tròn xuống |
| Tài khoản | Ký quỹ 295.77 cho 0.08 lot ở giá ~3 697 → đòn bẩy 1:100. Có commission (tài khoản ECN) |
| Tổng kết lịch sử tài khoản | Profit 200 982.35, Kommission −75 725.34, Swap −8.55 → **commission ≈ 38% lợi nhuận gộp** |

## 3. Quy tắc suy ra: cách vào lệnh và chốt lời

1. **Không có lệnh mở:** đặt cặp lệnh chờ ngay lập tức. Đặt lại ngay sau khi lệnh trước đóng.
   - Buy Stop = Ask + 1.00
   - Sell Stop = Bid − 1.00
2. **Bám giá một chiều.** Khi giá đi xa, lệnh chờ kéo theo:
   - Buy Stop chỉ được dời **xuống**: giá mới = min(giá cũ, Ask + 1.00).
   - Sell Stop chỉ được dời **lên**: giá mới = max(giá cũ, Bid − 1.00).

   Vì vậy lệnh luôn khớp khi giá **đảo chiều đủ 1.00** so với đỉnh/đáy gần nhất. Đây là lý do nhiều lệnh vào cách giá đóng lệnh trước chưa tới 1.00.
3. **OCO:** một lệnh khớp thì xóa lệnh còn lại. Mỗi lúc chỉ có 1 lệnh mở.
4. **SL** = giá khớp **thật** ∓ 1.00. Nếu lệnh chờ khớp bị trượt giá, SL được kéo lại theo giá khớp, nên lỗ luôn đúng −1.00 như video. **Không có TP.**
5. **Chốt lời bằng trailing.**
   - Khi lãi ≥ 0.20, SL = giá hiện tại ∓ 0.20, và dời theo từng tick theo hướng có lời.
   - Mức SL đầu tiên của trailing nằm đúng giá vào lệnh (lãi 0.20 − khoảng cách 0.20 = 0). Điều này khớp với 2 lệnh hòa vốn 0.00 trong video.
6. **Lot** = 0.01 cho mỗi 10 000 số dư, làm tròn xuống. Với hợp đồng 100 oz, như vậy mỗi lệnh chạm SL 1.00 mất đúng **0.01% số dư**.
   - EA tính lot theo rủi ro 0.01% bằng hàm tính lãi/lỗ của sàn. Vì thế kết quả đúng cả với tài khoản Cent và sàn có hợp đồng khác 100 oz.

## 4. Cách EA hoạt động

Mỗi tick, và ngay khi có giao dịch mới (khớp lệnh, chạm SL), EA làm lần lượt:

1. **Quản lý lệnh đang mở:**
   - Đặt hoặc canh lại SL theo giá khớp thật.
   - Dời trailing.
   - Nếu giá đã vượt quá mức SL (khớp trượt quá xa), đóng lệnh ngay.
2. **Có lệnh mở:** xóa mọi lệnh chờ (OCO) rồi dừng.
3. **Kiểm tra bộ lọc:**
   - Spread > `InpMaxSpread`, hoặc ngoài khung giờ (nếu bật): xóa lệnh chờ và chờ điều kiện tốt lại.
   - Hai bộ lọc này là phần bổ sung an toàn, không có trong video.
4. **Không có lệnh mở:**
   - Đặt lệnh chờ còn thiếu.
   - Bám giá một chiều với bước tối thiểu `InpFollowStep`, để không gửi quá nhiều lệnh sửa lên sàn.

Trên chart có bảng thông tin:
- Tài khoản, spread hiện tại.
- Cách vào lệnh, SL/TP/trailing.
- Lot của lệnh kế tiếp và số tiền rủi ro.
- Lệnh đang mở, lệnh chờ.
- Thống kê trong ngày: số lệnh, lãi/lỗ/hòa vốn, lợi nhuận ròng gồm phí.

## 5. Tham số

| Tham số | Mặc định | Ý nghĩa |
|---|---|---|
| `InpDistUnit` | Đơn vị giá | Đơn vị của mọi khoảng cách. Đơn vị giá: 1.00 = 1 USD/oz, dùng được cho vàng 2 hay 3 số lẻ. Chọn Point nếu muốn nhập theo point |
| `InpEntryDistance` | 1.00 | Lệnh chờ cách giá: Buy Stop = Ask + X, Sell Stop = Bid − X |
| `InpFollowPrice` | true | Lệnh chờ bám giá một chiều |
| `InpFollowStep` | 0.05 | Bước tối thiểu mỗi lần dời lệnh chờ (0 = dời mọi tick) |
| `InpTradeBuy` / `InpTradeSell` | true / true | Cho phép Buy Stop / Sell Stop |
| `InpStopLoss` | 1.00 | SL tính từ giá khớp |
| `InpAlignSLToFill` | true | Canh lại SL theo giá khớp thật (bù trượt giá) |
| `InpTakeProfit` | 0 | TP (0 = không đặt, như video) |
| `InpUseTrailing` | true | Bật trailing, tức cách chốt lời trong video |
| `InpTrailTrigger` | 0.20 | Trailing bắt đầu khi lãi ≥ X |
| `InpTrailDistance` | 0.20 | SL cách giá X |
| `InpTrailStep` | 0.01 | Bước dời SL tối thiểu |
| `InpLotMode` | Rủi ro % | Rủi ro % số dư / lot cố định / X lot cho mỗi Y số dư |
| `InpRiskPercent` | 0.01 | Rủi ro mỗi lệnh, tính bằng % số dư. 0.01% tương đương 0.01 lot / 10 000 USD |
| `InpRiskBase` | Balance | Cơ sở tính rủi ro: Balance (như video), Equity, hoặc Free margin |
| `InpLotRounding` | Xuống | Làm tròn lot xuống (như video) hoặc làm tròn gần nhất |
| `InpFixedLot` | 0.01 | Lot cho chế độ lot cố định |
| `InpLotPerStep` / `InpBalanceStep` | 0.01 / 10 000 | Cho chế độ X lot mỗi Y số dư |
| `InpMinLotIfSmall` | true | Tài khoản nhỏ có lot tính ra < lot tối thiểu thì dùng lot tối thiểu, và in cảnh báo rủi ro thật |
| `InpMaxLot` | 0 | Lot tối đa mỗi lệnh (0 = theo sàn) |
| `InpFitToMargin` | true | Không đủ ký quỹ thì tự giảm lot |
| `InpMaxSpread` | 0.60 | Spread lớn hơn mức này thì không đặt lệnh chờ (0 = tắt) |
| `InpUseTimeFilter` | false | Chỉ giao dịch trong khung giờ (giờ máy chủ) |
| `InpStartHour:Minute` / `InpEndHour:Minute` | 01:00 / 23:00 | Khung giờ. Hỗ trợ khung giờ qua nửa đêm |
| `InpDeletePendingOnFilter` | true | Spread rộng hoặc ngoài giờ thì xóa lệnh chờ |
| `InpMagic` | 2612130 | Magic number. Mỗi chart dùng một số khác nhau |
| `InpComment` | GoldStraddle | Ghi chú lệnh |
| `InpMaxSlippage` | 0.50 | Trượt giá tối đa khi EA phải đóng lệnh bằng lệnh thị trường |
| `InpDeleteOnRemove` | true | Gỡ EA khỏi chart thì xóa lệnh chờ của EA |
| `InpShowPanel` | true | Hiện bảng thông tin |

## 6. Chạy mọi sàn, mọi loại tài khoản (USD, Cent, ECN)

- **Tên symbol:** EA chạy trên symbol của chart, nên mọi hậu tố đều được (`XAUUSD`, `XAUUSD+`, `XAUUSDm`, `XAUUSD.r`, `XAUUSDc`, `GOLD`…).
- **Vàng 2 hoặc 3 số lẻ:** khoảng cách tính theo đơn vị giá nên không phải đổi gì. Mọi giá được làm tròn theo tick size của sàn.
- **Tài khoản Cent (USC):** lot tính theo số tiền mất thật khi chạm SL, tính bằng tiền tệ tài khoản. Vì thế rủi ro vẫn là 0.01%. Ví dụ: số dư 7 997 728 USC (tương đương 79 977 USD) cho đúng 0.07 lot như tài khoản USD.
- **Contract size khác 100 oz:** lot tự điều chỉnh để rủi ro vẫn đúng 0.01%. Chỉ con số lot khác video.
- **ECN / Raw (như video):**
  - Commission không nằm trong 0.01%. Lỗ thật khi chạm SL = 1.00 + commission hai chiều.
  - Kiểu khớp lệnh: EA tự thử FOK → IOC → RETURN theo những gì sàn khai báo, và nhớ kiểu dùng được.
- **Kiểu hết hạn lệnh chờ:** ưu tiên GTC, rồi SPECIFIED, SPECIFIED_DAY, cuối cùng là DAY. Nếu sàn xóa lệnh cuối ngày, EA đặt lại ngay.
- **Stops level / freeze level:** EA tự nới khoảng cách cho hợp lệ, và in cảnh báo vì khi đó kết quả sẽ khác video. Ví dụ stops level 0.50: trailing phải cách giá ít nhất 0.51.
- **Hedging và Netting:** đều chạy được, vì mỗi lúc chỉ có 1 lệnh.
  - Với Netting, đừng giao dịch tay hoặc chạy EA khác trên cùng symbol. Nếu thấy lệnh lạ trên symbol, EA tạm dừng.
- **Giới hạn của sàn:** EA tôn trọng các giới hạn sau:
  - Lot min/max/step.
  - Tổng khối lượng một chiều.
  - Số lệnh chờ tối đa của tài khoản.
  - Ký quỹ.
- **Tài khoản nhỏ:** lot tính ra nhỏ hơn 0.01 thì EA dùng 0.01 và in cảnh báo một lần, ghi rõ rủi ro thật. Ví dụ tài khoản 1 000 USD rủi ro 0.1% mỗi lệnh, cao gấp 10 lần video.
- **Symbol không phải vàng:** nếu khoảng cách 1.00 ≥ 5% giá (ví dụ EURUSD), EA từ chối chạy. Với symbol khác, đổi `InpDistUnit` sang Point và chỉnh lại các khoảng cách.

## 7. Cài đặt, biên dịch ra .ex5, nạp file preset

1. Trong MT5: **File → Open Data Folder**.
   - Chép `GoldStraddleScalper.mq5` vào `MQL5/Experts/`.
   - Chép `GoldStraddleScalper_XAUUSD.set` vào `MQL5/Presets/`.
2. Mở MetaEditor (F4), mở file `.mq5` và bấm **Compile (F7)**. File `GoldStraddleScalper.ex5` sẽ nằm cùng thư mục.
3. Mở chart XAUUSD của sàn bạn. Khung nào cũng được, vì EA chạy theo tick; video dùng M15. Kéo EA vào chart.
4. Tab **Inputs → Load**, chọn `GoldStraddleScalper_XAUUSD.set`. Tab **Common**: tick **Allow Algo Trading**. Trên thanh công cụ: bật nút **Algo Trading**.
5. Mỗi symbol chỉ gắn **một** EA. Muốn chạy thêm một bản khác thì đổi `InpMagic`.
6. Trailing và việc đặt lại lệnh do EA làm, nên terminal phải chạy liên tục (nên dùng VPS gần máy chủ sàn). SL nằm trên máy chủ sàn.

**Backtest:**
- Dùng Strategy Tester với **"Every tick based on real ticks"**.
- Các chế độ "1 minute OHLC" hay "Open prices only" cho kết quả sai hoàn toàn, vì chiến lược sống nhờ từng tick.
- Nên thử trên **tài khoản demo** của chính sàn bạn trước.

## 8. Kiểm chứng đã làm

Trong môi trường viết mã **không có MetaEditor**, nên file chưa được biên dịch bằng trình biên dịch MQL5 thật. Bạn cần tự bấm F7 (mục 7). Nếu có lỗi, gửi lại thông báo lỗi để sửa.

Thay vào đó, mã đã được kiểm tra như sau:
- Dịch tự động sang C++, chạy với một lớp giả lập API MQL5 và một mô phỏng thị trường vàng.
  - Mô phỏng: giá ngẫu nhiên có quán tính và biến động theo cụm, 4 tick/giây, spread ECN 0.07 ± 0.03, commission 3 USD/lot/chiều.
  - Số dư ban đầu 79 977.28, giống video.
- Lớp giả lập kiểm tra như máy chủ sàn:
  - Kiểu khớp lệnh, kiểu hết hạn, lot step, lưới giá theo tick.
  - Phía của SL/TP, stops level, freeze level.
  - Giới hạn số lệnh, gộp lệnh khi tài khoản Netting.
- Biên dịch `g++ -Wall -Wextra`: 0 lỗi. Cảnh báo duy nhất là tham số `request`/`result` của `OnTradeTransaction` không được dùng (đây là chữ ký bắt buộc của MQL5).

Kết quả mỗi kịch bản (12 giờ mô phỏng):

| Kịch bản | Kết quả |
|---|---|
| Như video (ECN, USD) | 909 lệnh (1.26 lệnh/phút; video 1.38). 0 lệnh bị từ chối. Không lúc nào có 2 lệnh mở. Lệnh chờ luôn đúng Ask + 1.00 / Bid − 1.00 khi đặt. 213/213 lệnh lỗ đúng −1.00. 0 lệnh trailing bị âm. Lot luôn đúng 0.01 / 10 000, ví dụ 0.08 khi số dư 80 006 |
| Vàng 3 số lẻ (tick 0.001) | 0 lệnh bị từ chối, 0 sai lot. Lệnh lỗ đều đúng −1.00 |
| Tài khoản Cent (USC, spread 0.20) | Lot giống tài khoản USD. 0 lệnh bị từ chối |
| Tài khoản Standard (spread 0.30, không commission) | EA chạy đúng, nhưng tỉ lệ dính SL tăng lên 43% (video 22%) |
| Netting | Chạy đúng, mỗi lúc 1 lệnh |
| Stops level 0.50, freeze level 0.20 | 0 lệnh bị từ chối. Trailing bị nới lên 0.51, nên một phần lệnh đóng lỗ nhỏ (trung vị −0.31) thay vì hòa vốn. Kết quả khác video |
| Sàn từ chối FOK, chỉ có SPECIFIED + DAY | Đúng 1 lần bị từ chối kiểu khớp, sau đó EA tự chuyển kiểu |
| Chỉ IOC / chỉ RETURN / chỉ DAY | 0 lệnh bị từ chối |
| Spread giãn qua đêm (1.50) và lúc có tin (0.90) | EA xóa lệnh chờ khi spread > 0.60 và đặt lại khi spread hạ. 7 lệnh vẫn khớp đúng tick spread vừa giãn (EA chưa kịp xóa) |
| Trượt giá khi khớp SL | Lỗ trung vị −1.03, tệ nhất −2.28: sàn khớp SL bị trượt, EA không kiểm soát được. Trong video, SL khớp đúng giá |
| Tài khoản 1 000 USD | Dùng 0.01 lot (rủi ro 0.1%) và cảnh báo một lần |
| Contract size 1 oz | Lot tự tăng lên 7.99 để rủi ro vẫn 0.01% |
| Khởi động lại EA khi đang có lệnh mở / gỡ EA khỏi chart | Không đặt trùng lệnh. Khi gỡ EA, cả 2 lệnh chờ bị xóa |
| Lọc giờ 02:00–22:00, lot X/Y số dư, chỉ Buy, đơn vị Point, tắt bám giá | Đều chạy đúng. 0 lệnh đặt ngoài giờ |
| Sàn chỉ cho 1 lệnh chờ | EA giữ 1 lệnh (Buy Stop) và lệnh đó vẫn bám giá đúng |
| EURUSD / BTC (spread 15) | EURUSD: EA từ chối chạy. BTC: EA không đặt lệnh vì spread > 0.60. Cả hai đúng thiết kế |
| 5 seed khác nhau × 7 kịch bản × 8 giờ | 0 lệnh bị từ chối ngoài dự kiến. 0 vi phạm OCO, bám giá, lot, SL |

So với thống kê của video:

| | Video | Mô phỏng (như video) |
|---|---|---|
| Tỉ lệ dính SL | 22.1% | 23.4% |
| Lãi theo giá của lệnh trailing: trung vị | 0.27 | 0.26 |
| Tỉ lệ lệnh trailing lãi dưới 0.10 | 27.6% | 23.0% |

**Lãi/lỗ trong mô phỏng không có ý nghĩa**, vì giá là ngẫu nhiên, không phải dữ liệu vàng thật.

## 9. Phần chưa xác minh được

- **Trailing 0.20 / 0.20 là ước lượng.** Từ video chỉ biết chắc kích hoạt = khoảng cách (vì lệnh lãi thấp nhất đúng 0.00). Giá trị khớp thống kê nằm trong khoảng 0.20–0.25.
- **Những thông số video không cho biết:**
  - Bước dời lệnh chờ (`InpFollowStep` = 0.05).
  - Bộ lọc spread (0.60).
  - Bộ lọc giờ.

  Đây là lựa chọn của EA để chạy an toàn trên mọi sàn.
- **Commission mỗi lot không đọc được trực tiếp.** Video chỉ cho tổng Kommission của cả lịch sử. Mô phỏng giả định 3 USD/lot/chiều.
- Kết quả thật sẽ khác video vì spread, trượt giá, tốc độ khớp lệnh và giờ máy chủ của từng sàn. Video có thể là tài khoản demo, nơi SL luôn khớp đúng giá.

## 10. Cảnh báo rủi ro

- **Lợi thế mỗi lệnh rất mỏng.** Lệnh lãi trung vị chỉ khoảng 0.27 theo giá, trong khi mỗi lệnh lỗ mất 1.00.
  - Trong video, commission đã chiếm khoảng 38% lợi nhuận gộp.
  - Spread rộng hơn hoặc trượt giá vài cent là đủ biến lãi thành lỗ. Mô phỏng tài khoản Standard spread 0.30 cho kết quả lỗ.
- **Nên dùng tài khoản ECN/Raw spread thấp** (khoảng 0.05–0.15) và VPS gần máy chủ sàn.
- **Giờ qua đêm (rollover) và tin tức:** spread vàng có thể giãn lên 1–3 USD. Nên bật `InpUseTimeFilter` để nghỉ quanh giờ rollover của sàn bạn.
- **Rủi ro mỗi lệnh thấp (0.01%), nhưng số lệnh rất nhiều** (khoảng 80 lệnh/giờ). Phí và trượt giá cộng dồn rất nhanh.
- Hãy chạy **tài khoản demo** trước, rồi mới dùng tiền thật.
