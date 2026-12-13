# Swing Breakout BTC – EA MT5 (MQL5)

EA được dựng lại từ 3 video TikTok quay màn hình MT5 trên điện thoại (tài khoản `BTCUSD#`, video "POV: You have the best btc bot" và "automation will never stop").
Mã nguồn: [`MQL5/Experts/SwingBreakoutBTC.mq5`](MQL5/Experts/SwingBreakoutBTC.mq5)

> Tham số mặc định chính là thông số đọc được từ video: **Buy Stop / Sell Stop đặt đúng tại đỉnh / đáy swing chưa bị phá, SL 500, TP 1000 (giá BTC), rủi ro 5% số dư mỗi lệnh, trailing 68 / 100, hai slot M15 + M30, lệnh chờ hết hạn sau 200 nến.**
> Phần nào đọc trực tiếp từ video, phần nào là ước lượng: xem mục 2 và mục 8.

EA khác trong repo:
- **Gold Straddle Scalper (XAUUSD):** EA vàng dựng lại từ video bot vàng "robots will never stop". Cặp Buy Stop / Sell Stop cách giá 1.00, SL 1.00, không TP, chốt lời bằng trailing. Có kèm file chạy [`MQL5/Presets/GoldStraddleScalper_XAUUSD.set`](MQL5/Presets/GoldStraddleScalper_XAUUSD.set). Xem [`docs/GoldStraddleScalper.md`](docs/GoldStraddleScalper.md).
- **Momentum Stop Scalper (XAUUSD):** xem [`docs/MomentumStopScalper.md`](docs/MomentumStopScalper.md).

> **Chạy XAUUSD mà không thấy TP/SL?** EA BTC này tính SL 500 / TP 1000 theo đơn vị giá BTC. Gắn vào vàng thì SL/TP nằm cách giá 500–1 000 USD, ngoài màn hình. Từ bản này, EA BTC từ chối chạy trên XAUUSD. Với vàng, hãy dùng Gold Straddle Scalper. Giải thích đầy đủ ở mục 1 của [`docs/GoldStraddleScalper.md`](docs/GoldStraddleScalper.md).

---

## 1. Video cho thấy gì

**Video 1** (biểu đồ M15, ngày 21/11/2026), tab Handel:
- Kontostand (balance) = Equity = Freie Margin = **2 005.64**, không có lệnh đang mở.
- 10 lệnh chờ, theo thứ tự trong danh sách:

| # | Lệnh | Lot | Giá |
|---|------|-----|-----|
| 1 | Buy Stop | 0.20 | 64 952.75 |
| 2 | Buy Stop | 0.20 | 65 259.25 |
| 3 | Buy Stop | 0.21 | 64 079.85 |
| 4 | Buy Stop | 0.21 | 64 079.85 |
| 5 | Buy Stop | 0.21 | 62 628.55 |
| 6 | Buy Stop | 0.21 | 62 337.65 |
| 7 | Buy Stop | 0.20 | 62 337.65 |
| 8 | Buy Stop | 0.20 | 62 177.75 |
| 9 | Buy Stop | 0.20 | 59 391.25 |
| 10 | Sell Stop | 0.20 | 55 174.15 |

- Đường SL/TP trên biểu đồ: Buy Stop 64 952.75 có TP 65 952.75 và SL 64 452.75; Sell Stop 55 174.15 có SL 55 674.15 và TP 54 174.15.
- Lịch sử "Letzter Monat": Profit 862.00, Swap 0, Kommission 0. Đọc được 137 lệnh đã đóng, từ 23/10 đến 20/11/2026.

**Video 2 và 3** (cùng một bản quay, biểu đồ M30, ngày 8/12/2026):
- Lot 0.02. Lệnh chờ: Sell Stop 42 536.25, 43 383.45, 45 555.65 ×2, 46 057.00 ×2, 46 193.85; Buy Stop 48 756.00 ×2, 48 268.95, 48 160.75 ×2.
- SL 500 / TP 1000 vẫn như cũ.
- Ngày 29/11 chủ tài khoản chuyển tiền ra. Sau đó lot giảm từ 0.21–0.23 xuống 0.03, rồi 0.02, phù hợp với việc lot tính theo số dư.

## 2. Quy tắc suy ra từ số liệu

| Quy tắc | Bằng chứng trong video | Độ chắc chắn |
|---|---|---|
| **Vào lệnh:** Buy Stop đúng tại giá đỉnh swing, Sell Stop đúng tại giá đáy swing. Không cộng khoảng cách. | Các đường lệnh trên biểu đồ nằm đúng tại đỉnh/đáy. Sell Stop 55 174.15 nằm đúng râu nến thấp nhất. Buy Stop nằm tại các đỉnh thấp dần của xu hướng giảm. | Chắc chắn |
| **Chỉ đỉnh/đáy chưa bị phá** mới có lệnh. Mỗi đỉnh/đáy một lệnh, lệnh cũ giữ lại nên thành "bậc thang". | 9 Buy Stop ở 7 mức giá khác nhau cùng lúc, mức nào cũng nằm trên giá hiện tại và chưa bị giá vượt qua. | Chắc chắn |
| **SL = 500, TP = 1000** (đơn vị giá BTC) | 64 952.75 → SL 64 452.75 / TP 65 952.75; 55 174.15 → SL 55 674.15 / TP 54 174.15; video 2 cũng vậy. | Chắc chắn |
| **Lot = 5% balance tại lúc đặt lệnh chờ**, làm tròn đến 0.01 gần nhất (với BTC 1 lot = 1 coin: 0.01 lot cho mỗi 100 USD). | Lot tăng dần 0.11 → 0.21 theo số dư. Lệnh 0.21 khớp ngày 19/11 khi số dư chưa từng vượt khoảng 2 088 (làm tròn xuống sẽ chỉ được 0.20). Cặp lệnh 62 337.65 có lot 0.21 và 0.20: giữa hai lần đặt, số dư rơi từ trên 2 050 xuống dưới 2 050 do lệnh −112.11 lúc 20/11 14:53. Số dư 2 005.64 cho ra 0.20, khớp các lệnh mới nhất. | Chắc chắn |
| **Hai "slot" độc lập** (mặc định M15 và M30), mỗi slot có magic riêng, nên một mức có thể có 2 lệnh cùng giá. | Nhiều cặp lệnh cùng giá. Trong lịch sử video 1 có 35 nhóm lệnh cùng giá vào, đóng cùng giây. Video 1 dùng biểu đồ M15, video 2 dùng M30. | Cặp lệnh: chắc chắn. Khung M15/M30: suy luận |
| **Trailing:** khi lãi > T thì SL = giá − D (lệnh Sell đối xứng), dời theo từng tick, chỉ dời khi SL mới tốt hơn. **D − T = 32**, chọn T = 68, D = 100. | Ngày 11/11 10:18:42: 2 lệnh Buy 74 052.30 và 1 lệnh Buy 74 030.50 cùng đóng ở 74 020.45, kết quả −31.85. Ở video 2 có lệnh ra −32.00 và −32.18. Lỗ lớn nhất của một lệnh đã kích hoạt trailing chính là D − T. Phân bố kết quả (trung vị +51.9, q90 +149.6) cho thấy D khoảng 70–100. | D − T: chắc chắn. D = 100: ước lượng |
| **Không lệnh nào chạm TP 1000.** Lệnh thoát bằng trailing hoặc SL ban đầu. | 137 lệnh: 0 chạm TP, 6 dính SL ban đầu (4.4%), 131 thoát bằng trailing. | Chắc chắn |
| **Lệnh chờ hết hạn sau khoảng 200 nến** của khung slot (M15 khoảng 50 giờ, M30 khoảng 100 giờ). | Bậc thang ở video 1 chỉ còn các mức khoảng 4 ngày gần nhất. Đỉnh ngày 16/11 (khoảng 65 600, chưa bị phá, hơn 4.5 ngày tuổi) không còn lệnh. Các mức cũ hơn khoảng 2 ngày đều chỉ còn 1 lệnh (lệnh M15 đã hết hạn), còn các cặp lệnh đều ở mức mới. Video 2 cũng vậy: 42 536.25 (khoảng 2.5 ngày tuổi) chỉ còn 1 lệnh. | Ước lượng: với M30 là khoảng 3.5–4.7 ngày; 200 nến M30 = 4.2 ngày |
| **Định nghĩa swing:** nến i cao nhất (thấp nhất) trong N = 5 nến mỗi bên, quét 200 nến. | Không đo được trực tiếp từ video. Đây là cách tìm swing kinh điển (`findHigh` / `findLow`). | Ước lượng |

## 3. Cách EA hoạt động

```
Mỗi tick
  └─ Trailing mọi lệnh đang mở của EA: lãi > 68 → SL = giá − 100 (Sell: giá + 100)

Mỗi khi slot có nến mới (slot 1: M15, slot 2: M30)
  1. Quét 200 nến gần nhất, tìm mọi đỉnh / đáy swing CHƯA BỊ PHÁ:
       đỉnh = nến cao nhất trong 5 nến mỗi bên VÀ cao hơn mọi nến sau nó (kể cả nến đang chạy)
       đáy  = đối xứng
  2. Xóa lệnh chờ đã quá hạn (khi sàn không tự cho hết hạn)
  3. Với từng swing, từ mới nhất đến cũ nhất: nếu slot chưa có lệnh cho swing đó thì đặt
       Buy Stop tại giá đỉnh / Sell Stop tại giá đáy
       SL = giá ∓ 500, TP = giá ± 1000
       Lot = 5% balance ÷ số tiền mất khi chạm SL (tính bằng OrderCalcProfit)
       Hết hạn = 200 nến sau khi swing được xác nhận
```

Một số chi tiết:
- **Mỗi swing chỉ đặt một lệnh cho mỗi slot.** Lệnh đã khớp, đã hết hạn hoặc bị bạn xóa tay thì EA không đặt lại. EA kiểm tra cả lịch sử lệnh, nên khởi động lại EA hay terminal không làm trùng lệnh.
- Chỉ đặt lại khi sàn từ chối lệnh, hoặc sàn ép hết hạn sớm (sàn chỉ cho kiểu hết hạn trong ngày). Khi đó EA đặt lại đến đúng hạn 200 nến.
- Các lệnh cùng chiều nhận cùng một mức SL trailing, nên đóng cùng giá, đúng như lịch sử trong video.
- Bảng thông tin trên chart hiện: balance, spread, lot sẽ đặt, số đỉnh/đáy đang theo dõi, số lệnh chờ / lệnh mở của từng slot, trạng thái giao dịch.

## 4. Tham số

| Nhóm | Tham số | Mặc định | Ý nghĩa |
|---|---|---|---|
| Slot 1 | `InpSlot1Enabled` / `InpSlot1TF` / `InpSlot1BarsN` | true / M15 / 5 | Bật slot, khung thời gian, số nến mỗi bên để xác nhận swing |
| Slot 2 | `InpSlot2Enabled` / `InpSlot2TF` / `InpSlot2BarsN` | true / M30 / 5 | Như slot 1 |
| Quét | `InpLookbackBars` | 200 | Số nến quét mỗi slot |
| | `InpAllUnbroken` | true | true: mọi đỉnh/đáy chưa phá (bậc thang như video); false: chỉ đỉnh/đáy gần nhất |
| | `InpTradeBuy` / `InpTradeSell` | true / true | Cho phép từng chiều |
| Lệnh | `InpDistUnit` | Đơn vị giá | Đơn vị của SL/TP/trailing/offset: đơn vị giá, point hoặc % giá |
| | `InpStopLoss` / `InpTakeProfit` | 500 / 1000 | SL, TP (0 = không đặt) |
| | `InpEntryOffset` | 0 | Cộng thêm vào giá swing (0 = đúng giá swing như video) |
| | `InpMinDistance` | 0 | Bỏ qua mức quá sát giá (0 = chỉ theo stops level của sàn) |
| Trailing | `InpUseTrailing` / `InpTrailTrigger` / `InpTrailDistance` / `InpTrailStep` | true / 68 / 100 / 0 | Bật trailing; lãi > 68 thì SL cách giá 100; bước dời tối thiểu (0 = mỗi tick) |
| Hết hạn | `InpExpirationBars` | 200 | Lệnh chờ hết hạn sau X nến của khung slot (0 = không hết hạn) |
| Khối lượng | `InpLotMode` | Rủi ro % | Rủi ro % / Lot cố định / X lot cho mỗi Y số dư |
| | `InpRiskPercent` / `InpRiskBase` / `InpLotRounding` | 5 / Balance / Gần nhất | Như video |
| | `InpFixedLot`, `InpLotPerStep`, `InpBalanceStep` | 0.01, 0.01, 100 | Cho hai chế độ còn lại |
| | `InpMinLotIfSmall` | true | Lot tính ra nhỏ hơn lot tối thiểu thì dùng lot tối thiểu (rủi ro thực có thể > 5%) |
| | `InpMaxLot` / `InpFitToMargin` | 0 / true | Lot tối đa (0 = theo sàn); tự giảm lot khi thiếu ký quỹ |
| Chung | `InpMagic` | 2611200 | Slot 1 dùng magic +1, slot 2 dùng +2 |
| | `InpComment` | SwingBO | Ghi chú lệnh (thêm tên khung, ví dụ "SwingBO M15") |
| | `InpMaxPendingPerSide` | 0 | Tối đa lệnh chờ mỗi chiều mỗi slot (0 = không giới hạn) |
| | `InpAllowNetting` | false | Cho chạy trên tài khoản netting (không khuyến nghị) |
| | `InpShowPanel` | true | Bảng thông tin trên chart |

## 5. Chạy mọi sàn, mọi loại tài khoản (USD, Cent, ECN)

- **Tên symbol:** EA chạy trên symbol của chart, nên mọi hậu tố đều được (`BTCUSD`, `BTCUSD#`, `BTCUSDm`, `BTCUSD.r`, `BTCUSDc`…).
- **Số lẻ, tick size:** mọi giá được làm tròn theo tick size của sàn. SL trailing của lệnh Buy làm tròn xuống, của lệnh Sell làm tròn lên.
- **Tài khoản Cent (USC):** lot tính bằng `OrderCalcProfit` theo tiền tệ tài khoản, nên rủi ro vẫn đúng 5%. Trong mô phỏng (mục 7), tài khoản 114 364 USC cho đúng lot như tài khoản 1 143.64 USD.
- **Contract size khác nhau:** rủi ro luôn đúng 5% vì tính theo số tiền mất thật khi chạm SL. Chỉ con số lot khác video nếu 1 lot ở sàn bạn không phải 1 BTC.
- **ECN / Raw:**
  - Kiểu khớp lệnh: EA tự thử FOK → IOC → RETURN theo những kiểu sàn khai báo, và nhớ kiểu dùng được.
  - Tôn trọng stops level và freeze level, cả khi đặt lệnh lẫn khi dời trailing.
  - Commission không được tính vào 5%, nên lỗ thực khi chạm SL = 5% + commission.
- **Kiểu hết hạn lệnh:** EA ưu tiên SPECIFIED, rồi SPECIFIED_DAY, rồi GTC (EA tự xóa lệnh đúng hạn), cuối cùng DAY (EA đặt lại mỗi ngày cho tới hạn).
- **Giới hạn của sàn:**
  - Lot min/max/step.
  - Tổng khối lượng một chiều (`SYMBOL_VOLUME_LIMIT`).
  - Số lệnh chờ tối đa của tài khoản (`ACCOUNT_LIMIT_ORDERS`).
  - Thiếu ký quỹ thì tự giảm lot, nếu vẫn không đủ thì bỏ qua lệnh.
- **Chế độ tài khoản:** cần tài khoản **Hedging** (nhiều lệnh Buy/Sell độc lập). Tài khoản Netting thì EA từ chối chạy, trừ khi bật `InpAllowNetting`.
- **Symbol khác BTC:** SL 500 tính theo đơn vị giá chỉ hợp với BTC. Nếu SL ≥ 5% giá của symbol (XAUUSD, EURUSD…), EA báo lỗi và không chạy. Với vàng, dùng Gold Straddle Scalper. Muốn chạy symbol khác, đổi `InpDistUnit` sang % (500 / 60 000 ≈ 0.83%) hoặc Point.

## 6. Cài đặt và biên dịch ra .ex5

1. Trong MT5: **File → Open Data Folder**, chép `SwingBreakoutBTC.mq5` vào `MQL5/Experts/`.
2. Mở MetaEditor (F4), mở file và bấm **Compile (F7)**. File `SwingBreakoutBTC.ex5` sẽ nằm cùng thư mục.
3. Trong MT5, mở chart BTCUSD (khung nào cũng được, vì mỗi slot dùng khung riêng) và kéo EA vào chart.
4. Tab Common: tick **Allow Algo Trading**. Trên thanh công cụ: bật nút **Algo Trading**.
5. Chỉ gắn **một** EA cho mỗi symbol, vì cả hai slot đã nằm trong một EA. Nếu muốn chạy thêm một bản khác trên cùng symbol, đổi `InpMagic`.
6. Trailing do EA thực hiện, nên terminal phải chạy liên tục (nên dùng VPS). SL và TP nằm trên máy chủ sàn.

**Backtest:** dùng Strategy Tester với "Every tick based on real ticks", symbol BTC của sàn bạn, nạp tiền khoảng 1 000 USD. Trailing dời theo từng tick, nên chế độ "1 minute OHLC" sẽ cho kết quả sai.

## 7. Kiểm chứng đã làm

Trong môi trường viết mã **không có MetaEditor**, nên file chưa được biên dịch bằng trình biên dịch MQL5 thật. Bước bạn cần làm là bấm F7 (mục 6). Nếu có lỗi, gửi lại thông báo lỗi để sửa.

Thay vào đó, mã đã được kiểm tra như sau:
- Dịch tự động sang C++, chạy với một lớp giả lập API MQL5 và một mô phỏng thị trường BTC (giá ngẫu nhiên, bước 5 giây, spread 15).
- Lớp giả lập kiểm tra như máy chủ sàn: kiểu khớp lệnh, kiểu hết hạn, lot step, lưới giá theo tick, phía của SL/TP, stops/freeze level, giới hạn số lệnh.
- Biên dịch `g++ -Wall -Wextra`: 0 lỗi. Cảnh báo duy nhất là tham số `reason` của `OnDeinit` không được dùng (đây là chữ ký bắt buộc của MQL5). Thêm một kiểm tra rằng EA không bao giờ gán giá trị vào input.

| Kịch bản (30 ngày mô phỏng) | Kết quả |
|---|---|
| Mặc định (USD, sàn có FOK/IOC, GTC/SPECIFIED) | 498 lệnh, 0 lệnh bị từ chối; lệnh chờ trung bình 13.9, tối đa 26 (video: 10–12); không lệnh nào sống quá 200 nến |
| Tài khoản Cent (USC, số dư ×100) | Lot và giao dịch giống hệt tài khoản USD |
| Sàn từ chối FOK, lot step 0.001, chỉ có SPECIFIED + DAY | Đúng 1 lần bị từ chối kiểu khớp, EA tự chuyển sang kiểu khác |
| Chỉ IOC / chỉ RETURN | 0 lệnh bị từ chối |
| Stops level 200 USD, freeze level 10 USD | 0 lệnh bị từ chối |
| Tối đa 8 lệnh chờ, tối đa 1 lot một chiều | Không vượt giới hạn, 0 lệnh bị từ chối |
| Sàn chỉ GTC / chỉ SPECIFIED_DAY / chỉ DAY | EA tự xóa đúng hạn / xóa trước cuối ngày / đặt lại mỗi ngày cho tới hạn |
| Tick size 0.05 | 0 lệnh bị từ chối |
| Khởi động lại EA giữa chừng | Không đặt trùng lệnh nào |
| Tài khoản Netting / symbol EURUSD / symbol XAUUSD (giá 3 700) | EA từ chối chạy và báo lý do (đúng thiết kế) |
| 5 seed khác nhau × 60 ngày | 0 lệnh bị từ chối, 0 lệnh trùng, 0 sai lệch lot hay SL/TP |

Mọi kịch bản đều kiểm tra: lot = round(balance × 5% / 500, 0.01); SL/TP cách giá vào đúng 500/1000; không có hai lệnh chờ cùng slot, cùng giá. **Lãi/lỗ trong mô phỏng không có ý nghĩa** vì giá là ngẫu nhiên, không phải dữ liệu BTC thật.

## 8. Phần chưa xác minh được

- Từ video chỉ đo được **D − T = 32**. Cặp T = 68 / D = 100 là ước lượng từ phân bố kết quả.
- **N = 5**, quét **200 nến**, khung **M15 + M30**, hết hạn **200 nến** đều là ước lượng khớp với video, không đọc được trực tiếp.
- Tổng lãi của 137 lệnh đọc được là 879.30, video ghi 862.00. Lệch 17.30, có lẽ do đọc sai hoặc thiếu một dòng. Không ảnh hưởng đến quy tắc.
- Kết quả thật sẽ khác video vì spread, trượt giá và giờ máy chủ của từng sàn.
- Nếu có dữ liệu nến BTC M15/M30 của sàn trong khoảng 23/10–8/12/2026, có thể khớp chính xác N, T, D và thời hạn lệnh.

## 9. Cảnh báo rủi ro

- Mỗi lệnh rủi ro **5% số dư**. Hai slot đặt cùng mức thì thành 10%. Khi giá chạy mạnh, nhiều bậc của bậc thang khớp liên tiếp. Trong mô phỏng có lúc 6–7 lệnh cùng chiều mở cùng lúc: nếu tất cả chạm SL ban đầu thì mất 30–35% số dư. Tổng lệnh chờ + lệnh mở cùng chiều có lúc lên 17–23 lệnh.
- Lịch sử trong video không phải toàn thắng. Ví dụ ngày 20/11 có lệnh −112.11 (dính SL, trượt giá 34). Ở video 2, kỳ được tổng kết có Profit +2 547.27 nhưng tiền rút ra là −2 728.15, và lot sau đó chỉ còn 0.02.
- BTC có thể giật mạnh hoặc nhảy giá cuối tuần, và có phí qua đêm (swap) với lệnh giữ lâu.
- Hãy chạy **tài khoản demo** trước, rồi mới dùng tiền thật với mức rủi ro bạn chấp nhận được (có thể giảm `InpRiskPercent`).
