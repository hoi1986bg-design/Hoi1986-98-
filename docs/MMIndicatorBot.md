# MM H1 BOT – bot MT5 vào lệnh theo chỉ báo MarketMaker Full Suite

Mã nguồn: [`MQL5/Experts/MMIndicatorBot.mq5`](../MQL5/Experts/MMIndicatorBot.mq5) · File chạy: [`MMIndicatorBot.ex5`](../MQL5/Experts/MMIndicatorBot.ex5)

Bot đọc trực tiếp mũi tên và các đường EMA của chỉ báo `EAFree_MarketMaker_FullSuite_v1.01` trên khung **H1**, vào lệnh khi xu hướng rõ, giữ **SL ảo**, và từ **+2,5 giá** thì khoá lãi rồi kéo mức khoá bám theo giá. Với vàng, 1 giá = 1$.

> **Đọc trước khi chạy tiền thật**
> - Chưa backtest trên dữ liệu vàng thật. Kết quả mô phỏng ở mục 6 chỉ quanh **hoà vốn**, không phải bằng chứng bot có lãi. Hãy chạy demo trước.
> - Chỉ báo **bắt buộc bật "Allow DLL imports"**. Đây là file đóng của bên thứ ba, không có mã nguồn. Xem mục 5.

---

## 1. Cài đặt

1. MT5 → **File → Open Data Folder** → mở thư mục `MQL5`.
2. Chép `EAFree_MarketMaker_FullSuite_v1.01.ex5` (file chỉ báo của bạn) vào **`MQL5\Indicators`**. Giữ đúng tên này. Nếu tên khác, sửa tham số `InpIndName`.
3. Chép `MMIndicatorBot.ex5` vào **`MQL5\Experts`**.
4. **Tools → Options → Expert Advisors**: tick **Allow algorithmic trading** và **Allow DLL imports** → OK.
5. Bấm **Refresh** trong Navigator (hoặc khởi động lại MT5), mở chart vàng khung **H1**, kéo `MMIndicatorBot` vào. Trong cửa sổ hiện ra, tick **Allow Algo Trading** và **Allow DLL imports** (nếu có).
6. Bật nút **Algo Trading** trên thanh công cụ.

Panel hiện dòng **Chi bao: DANG CHAY** màu xanh là xong. Không cần tự gắn chỉ báo lên chart, bot tự hiện. Bot cần có tick mới để nạp chỉ báo, nên cuối tuần panel sẽ báo "Cho tick dau tien".

Bot canh SL ảo nên MT5 phải chạy liên tục. Nên dùng VPS.

---

## 2. Khi nào bot vào lệnh

Xét **một lần** khi nến H1 vừa đóng, và phải đủ tất cả:

| Điều kiện | Mặc định |
|---|---|
| Chỉ báo có mũi tên trên nến vừa đóng: xanh (PFL) → BUY, đỏ (PFH) → SELL | – |
| **Xu hướng rõ**: giá đóng nến cùng phía với cả EMA50 và EMA200 của chỉ báo | `InpTrendMode` |
| Chiều đó đang được phép | `InpAllowBuy`, `InpAllowSell`, hoặc nút trên panel |
| Còn trong 5 phút đầu của nến mới, giá chưa chạy xa quá 0,3 ATR | `InpMaxEntryDelayMin`, `InpMaxRunATR` |
| Spread ≤ 0,8 giá | `InpMaxSpread` |
| Chưa thua đủ 2 lệnh trong ngày, chưa lỗ 5% trong ngày, chưa đến tối thứ Sáu | mục 4 |

Mỗi lúc chỉ có **1 lệnh**. Có tín hiệu ngược chiều hợp lệ thì bot đóng lệnh cũ rồi mở lệnh mới.

Chỉ báo chỉ ra tín hiệu trong khoảng 7–19 giờ UTC, tối đa 1 lần mỗi chiều một ngày. Có ngày không có lệnh nào là bình thường.

Các kiểu lọc xu hướng khác: chỉ EMA200, EMA50+200+800, EMA STACK (số bậc 5>13>50>200>800 đúng thứ tự), hoặc tắt lọc.

---

## 3. Khi nào bot thoát lệnh

**SL và TP tính đúng công thức của chỉ báo:**
- SL: đáy (BUY) hoặc đỉnh (SELL) của ngày theo giờ UTC, cộng thêm 0,2 ATR.
- TP: lấy biên đối diện của phiên Á và mức 2R. Cái gần hơn là TP1, cái xa hơn là TP2. Nếu giá đã vượt biên phiên Á thì TP1 = 1R, TP2 = 2R.

| Việc bot làm | Chi tiết |
|---|---|
| **SL ảo** | Chỉ bot biết, sàn không thấy. SL của chỉ báo có lúc rất rộng (tới 6 ATR), nên mặc định bot ép không quá **1,5 ATR**. Muốn giữ nguyên SL chỉ báo: `InpMaxSLATR = 0` |
| **SL cứu hộ** | SL thật trên sàn, xa gấp 1,5 lần SL ảo, phòng khi mất mạng hoặc tắt máy. Muốn ẩn hoàn toàn: `InpEmergencySL = false`, khi đó mất mạng là **không còn gì bảo vệ lệnh** |
| **Khoá lãi từ +2,5 giá** | Mức khoá = lãi cao nhất − 1,5 giá, chỉ tiến không lùi. Giá quay về mức khoá thì bot chốt |
| **TP1** | Chốt 50% lot. Lot quá nhỏ để chia thì giữ nguyên, mức khoá tiếp tục bám. TP1 gần hơn 2,5 giá thì bỏ qua |
| **TP2** | Chốt hết. TP2 cũng được đặt thật trên sàn |
| **Giãn spread** | Spread giãn đột ngột không làm dính SL ảo hay mức khoá |

Ví dụ BUY vàng tại 4100:

| Giá lên cao nhất | Lãi cao nhất | Bot khoá |
|---|---|---|
| 4102,0 | +2,0 | chưa khoá, SL ảo giữ nguyên |
| 4102,5 | +2,5 | +1,0 |
| 4105,0 | +5,0 | +3,5 |
| 4112,0 | +12,0 | +10,5 |

Tắt máy, đổi khung hay khởi động lại, bot vẫn nhớ SL ảo, mức khoá và TP của lệnh đang chạy.

---

## 4. Tham số hay dùng

| Tham số | Mặc định | Ý nghĩa |
|---|---|---|
| `InpAllowBuy` / `InpAllowSell` | true / true | Cho phép BUY / SELL. Có nút bật tắt trên panel |
| `InpTrendMode` | EMA50 + EMA200 | Kiểu lọc xu hướng |
| `InpMinScore` | 60 | Điểm tín hiệu tối thiểu của chỉ báo (60–95) |
| `InpMaxSLATR` | 1.5 | Giới hạn độ rộng SL ảo |
| `InpLockStart` | 2.5 | Lãi bao nhiêu giá thì khoá |
| `InpLockTrail` | 1.5 | Mức khoá bám sau đỉnh lãi bao nhiêu giá |
| `InpTP1ClosePct` | 50 | % lot chốt ở TP1 (0 = không chốt) |
| `InpRiskPct` | 1.0 | % vốn mất nếu dính SL ảo (0 = dùng lot cố định `InpFixedLot`) |
| `InpMaxMinLotRiskPct` | 5.0 | Vốn nhỏ phải dùng lot tối thiểu: bỏ lệnh nếu 1 SL vượt % này |
| `InpMaxDailyLossPct` | 5.0 | Lỗ trong ngày chạm mức này: đóng hết, nghỉ đến mai |
| `InpMaxLossTradesDay` | 2 | Thua đủ số lệnh này trong ngày thì nghỉ |
| `InpNewsFilter` | false | Không vào lệnh quanh tin mạnh USD |

**USD, CENT, ECN dùng chung một bộ mặc định.** Bot tự lấy từ sàn: tiền tệ tài khoản, lot tối thiểu và bước lot, số lẻ, hậu tố symbol, kiểu khớp lệnh, khoảng cách stop, phí hoa hồng (tính từ lịch sử), Hedging hay Netting. Không khoá tài khoản, sàn hay ngày hết hạn. Điều kiện duy nhất là sàn có MT5 cho phép dùng EA.

**Vốn nhỏ:** SL vàng H1 ước tính rộng 10–30 giá, tức mất 10–30$ cho mỗi 0,01 lot trên tài khoản USD. Khi 1% vốn không đủ cho lot tối thiểu, bot vẫn vào lot tối thiểu miễn là 1 SL không quá 5% vốn. Ví dụ vốn 300$: lệnh có SL rộng hơn 15 giá sẽ bị bỏ qua. Vốn nhỏ nên dùng tài khoản CENT.

---

## 5. Về file chỉ báo và quyền DLL

- Chỉ báo gọi hai thư viện Windows: `wininet.dll` (gửi dữ liệu qua Internet) và `shell32.dll` (mở trang web hoặc chương trình). Không bật DLL thì chỉ báo không chạy và bot không có tín hiệu.
- Khi chạy thử khoảng 20 giây với Telegram tắt, không thấy chỉ báo gửi gì ra ngoài. Thời gian đó quá ngắn để kết luận file an toàn.
- Mã của chỉ báo bị mã hoá nên không kiểm tra được bên trong. Nên chạy trên VPS riêng hoặc tài khoản demo trước, không để chung máy với ví hay tài khoản quan trọng.
- Bản thân `MMIndicatorBot` không dùng DLL nào. File chỉ báo không được đưa vào kho mã này.

---

## 6. Đã kiểm tra những gì

| Hạng mục | Kết quả |
|---|---|
| Biên dịch | 0 lỗi, 0 cảnh báo |
| SL/TP1/TP2 so với đường chỉ báo tự vẽ | 42/42 lệnh khi phát lại lịch sử và 81/81 lần đối chiếu khi bot chạy trực tiếp đều trùng |
| Độ trễ vào lệnh | Thường ngay tick đầu tiên của nến H1 mới, chậm nhất 13 giây trong bài thử |
| So từng lệnh với bản tính độc lập bằng Python | 87/87 lệnh trùng (giá vào, SL, TP, lot, giờ đóng, lãi lỗ) |
| 15 cấu hình trên sàn giả lập | USD, CENT, ECN Netting có phí, sàn từ chối lệnh 2/3 số lần, spread giãn, vốn 200$, chỉ BUY, chỉ SELL, đổi giờ mùa… không có lệnh sai |
| Tắt và mở lại bot nhiều lần giữa chừng | Kết quả giống hệt khi chạy liền |
| Nút BUY, SELL, TẠM DỪNG, ĐÓNG LỆNH (bấm 2 lần) trên panel | Đúng, và nhớ trạng thái sau khi khởi động lại |

**Hiệu quả mô phỏng.** Dữ liệu là 4 cặp forex 2023–2024 quy đổi về biến động của vàng (ATR H1 = 20$), 357 lệnh. Đây **không phải dữ liệu vàng**:

| Cách chạy | Thắng | Profit factor | Tổng (R = số tiền rủi ro 1 lệnh) |
|---|---|---|---|
| **Mặc định của bot** | 85% | 1.24 | +0,8R (sai số ±8R) |
| Không khoá lãi, chỉ theo SL/TP | 37% | 0.82 | −30R (±30R) |
| Khoá lãi nhưng **không lọc xu hướng** (1.090 lệnh) | 84% | 0.68 | −84R (±55R) |

- Lọc xu hướng và khoá lãi giúp giảm lỗ rõ, nhưng tổng kết quả chỉ quanh **hoà vốn**.
- **Tỉ lệ thắng cao không có nghĩa là lãi.** Lệnh thắng thường ăn 1–5 giá, lệnh thua mất 10–30 giá: một lệnh thua xoá khoảng 4–5 lệnh thắng.
- Khi vàng ít biến động (ATR H1 khoảng 6–7$), cùng bộ này **lỗ** (profit factor 0.6–0.7), vì 2,5 giá lúc đó là đoạn đường dài hơn.

Muốn ăn xa hơn thì tăng `InpLockTrail`. Muốn chốt nhanh hơn thì giảm. Trong mô phỏng, 1,0, 1,5 và 2,0 cho kết quả gần như nhau.

**Backtest trên MT5:** Strategy Tester → chọn bot, vàng, H1, **"Every tick based on real ticks"**. Trong Tester, MT5 coi giờ GMT bằng giờ server, nên phiên Á của chỉ báo lệch 2–3 giờ so với chạy thật. Kết quả Tester và chạy thật vì vậy sẽ không trùng nhau.

---

## 7. Lỗi thường gặp

| Panel báo | Cách xử lý |
|---|---|
| `CHUA BAT DLL` | Bật ở bước 4 mục Cài đặt, rồi gắn lại bot |
| `THIEU FILE CHI BAO` | File chỉ báo chưa nằm trong `MQL5\Indicators`, hoặc sai tên |
| `CHI BAO CHUA TINH` | Đợi MT5 tải xong dữ liệu H1. Nếu vẫn báo, xem lỗi trong tab Experts |
| `Cho tick dau tien` | Thị trường đang đóng, đợi có giá |
| `CHUA BAT ALGO TRADING` | Bật nút Algo Trading |
| `KHONG RO -> dung ngoai` | Xu hướng chưa rõ, bot chủ động đứng ngoài |
| `NGHI DEN MAI` | Đã chạm giới hạn lỗ trong ngày |
| `tai khoan Netting dang co lenh khac cung symbol` | Tài khoản Netting chỉ giữ 1 vị thế mỗi symbol. Đóng lệnh tay, hoặc dùng tài khoản Hedging |

Nhật ký lệnh: `MQL5\Files\MMIndicatorBot_<tài khoản>_<symbol>.csv`. Lý do bỏ qua từng tín hiệu nằm ở tab **Experts**.
