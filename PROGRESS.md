# MacPulse — trạng thái và bằng chứng

## Bàn giao triển khai cho OpenCode

- Đã chuẩn bị [lộ trình triển khai](OPENCODE.md) và [prompt theo từng mốc](OPENCODE_PROMPTS.md). POC ban đầu đủ để bắt đầu M1 theo quyết định của người dùng. M1 đã triển khai xong với project `MacPulse.xcodeproj`, scheme `MacPulse` và mã nguồn trong `MacPulse/`. Người dùng sẽ tự kiểm chứng khi cần.
- Design chuẩn hiện tại là Penpot page `MacPulse · UI Review`: Overview/Workloads/Alerts/Settings 1240 × 820, compact 680 × 704, Force Quit menu/confirm, Small screen 380 × 560 và Ultra-small 280 × 256. Token, typography, bố cục và copy ở [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md). Các link Figma cũ (Overview rộng/compact/Force Quit) chỉ còn là tham chiếu lịch sử.

- Người dùng đồng ý kết thúc POC ban đầu. Đã khảo sát tính năng liên quan và thêm đề xuất xem chi tiết đợt tải cao vào kế hoạch. Việc triển khai app và những kiểm chứng sâu hơn nằm ở các mốc tương ứng.

## 2026-12-23 · Kiểm chứng phát hành build 17: đo hiệu năng Release + DMG/appcast/Sparkle feed

- Tăng `CURRENT_PROJECT_VERSION` 16 → 17 cả 4 cấu hình; build Release vào DerivedData riêng `build/Release17` → `** BUILD SUCCEEDED **`, bundle `1.0 (17)`, ký Apple Development (Team ID `MM886KU7BH` như build 16), `codesign --verify --deep --strict` hợp lệ. Test suite ở source tương ứng (trước bump) đã xanh ở các lượt trước.
- **Đo hiệu năng (rút gọn giao thức, chưa chạy đủ 10 phút/mode + 30 phút growth):** chạy bản Release, lấy mẫu CPU time/RSS mỗi 5 giây cho PID của app: idle foreground 120 giây (bỏ mẫu đầu) trung bình **4,69% một logical core** (max 6,20%), RSS trung bình **99,8 MB** (max 106,2 MB); idle background 120 giây trung bình **4,49%** (max 6,00%), RSS 99,8 MB. Đối chiếu ngân sách `PLANS.md`: **chưa đạt CPU** (<1% background, <3% foreground), RSS sát ngưỡng <100 MB — ghi nhận là việc tối ưu riêng sau, không coi là đã đạt.
- Đóng `build/MacPulse-1.0-17.dmg` (3,6 MB): `hdiutil verify` hợp lệ, mount kiểm tra app build 17 + feed URL đúng + codesign hợp lệ. Sinh appcast build 17 ký EdDSA (`sparkle:version=17`); giữ backup asset build 16 tại `build/updates/build16-backup/` (ngoài git) để rollback nhanh.
- Phát hành: thay toàn bộ asset trên Release `v1.0.0` (xoá DMG 16/appcast cũ, upload DMG 17 + appcast 17, đổi tên `MacPulse 1.0 (build 17)` kèm ghi chú). Kiểm chứng không cần đăng nhập: appcast qua `releases/latest/download` trùng SHA-256 bản local, enclosure trả 200 đúng dung lượng.
- **Chưa kiểm chứng:** luồng Sparkle cài đặt thật trong app (tải → thay bundle → mở lại) trên bản cài build 16 ở `/Applications` — cần người dùng bấm **Check for Updates…** trong popover menu bar của bản đã cài; chưa đối chiếu trực quan toàn bộ UI mới (thẻ Thermal/°C, thanh mốc, Saved sessions) trên bản Release 17. Chưa gửi thư mục `build/` lên git (vẫn bị ignore như trước).

## 2026-12-23 · M4b lát cắt snapshot: lưu phiên JSON, xem lại và xoá trong Settings

- Thêm `SavedSessionStore` + DTO (`SavedSession` schemaVersion 1): snapshot gồm toàn bộ cửa sổ `historySamples` hiện tại (CPU, pressure, RAM/swap, workload, RPM, nhiệt, CPU °C) và `sessionMarks`, ghi một file JSON nguyên tử vào `Application Support/MacPulse/SavedSessions`, giữ tối đa 50 phiên mới nhất (prune khi lưu). Đọc lại dựng `HistorySample` với instant monotonic suy từ ngày thật; file hỏng/schema mới hơn bị bỏ qua. `OverviewModel.saveCurrentSession()` trả nil khi chưa có mẫu/ghi lỗi (không chặn live), `refreshSavedSessions()` nạp danh sách khi mở Settings.
- UI: hàng `Saved sessions: Off` cũ trong Monitoring được thay bằng mục cùng tên có nút **Save current session** (disable khi chưa có mẫu), số phiên đã lưu và danh sách mở rộng: biểu đồ của phiên + thanh mốc chỉ-đọc (`SessionMarksBar.allowsEditing = false`, chọn mốc xem chi tiết như bản live) và nút **Delete session**. Chưa ghi liên tục theo thời gian thực, chưa SQLite/GRDB, chưa retention theo ngày.
- Kiểm chứng: `xcodebuild test` → `** TEST SUCCEEDED **` gồm `SavedSessionStoreTests` (round-trip save/list/reload gồm workload/RPM/nhiệt/°C/mốc, xoá đúng phiên, prune giữ 50 mới nhất, thư mục trống rỗng). Chưa đối chiếu trực quan trong Settings bằng app đang chạy ở lượt này.

## 2026-12-23 · Mốc Đánh dấu phiên build/debug (wide/compact, lưu RAM)

- Thêm `SessionMark` + `SessionMarkDetail`/`SessionMarkLookup`: đặt mốc tại mẫu mới nhất với nhãn dựng sẵn (`Build started`/`Build finished`/`Mark`), tối đa 50 mốc; lookup lấy mẫu gần nhất trong cùng đoạn trong dung sai 10 giây, mốc nằm qua gap khác đoạn/ngoài cửa sổ giữ/quá dung sai trả `nil` (UI báo không có mẫu, không nội suy). Workload quanh mốc ưu tiên CPU lớn nhất, thiếu hết CPU thì footprint lớn nhất.
- History mở rộng: `HistorySample` lưu thêm RPM từng quạt (nil khi kênh không tươi), `thermalLevel`, `cpuTemperature` từ cùng nhịp hệ thống. UI: vạch mốc dashed trên `SystemActivityChart` (mốc chọn nối liền màu warning), thanh `SessionMarksBar` dưới chart ở Overview wide/compact gồm menu Add mark, chip mốc cuộn ngang, panel chi tiết (CPU busy, pressure, swap, fans, thermal, CPU °C, workload lớn nhất) và nút Delete. Small/ultra-small chưa có chart nên chưa có mốc; chưa xuống đĩa (M4b), chưa tích hợp sự kiện Xcode.
- Kiểm chứng: `xcodebuild test` → `** TEST SUCCEEDED **` gồm `SessionMarkTests` mới (lookup cùng đoạn, qua gap khác đoạn, ngoài dung sai, chọn workload, buffer lưu RPM/nhiệt/°C). Chưa đối chiếu trực quan thanh mốc trong app đang chạy ở lượt này; đặt/xoá/chọn mốc không đụng sampling generation nên không phá baseline CPU (đường code không reset sampler).

## 2026-12-23 · Layout siêu nhỏ: tách dòng quạt và dòng nhiệt/CPU riêng

- Ảnh chạy thật của người dùng: dòng gọn ultra-small nhồi `Fan 0 … · Fan 1 … · Thermal Nominal · CP…` bị cắt mất CPU °C ở bề rộng 280pt. Đã sửa `FanSpeedRow.compact` thành hai dòng riêng: dòng quạt (icon fan) và dòng nhiệt (icon thermometer, `Thermal … · CPU …°C` qua `ThermalText.compactLine`), mỗi dòng vẫn giới hạn một dòng và tự thu chữ khi hẹp nhưng đoạn ngắn hơn nên không bị cắt.
- Kiểm chứng: `xcodebuild test` → `** TEST SUCCEEDED **` gồm test mới cho `ThermalText.compactLine` (gộp trạng thái + CPU, từng phần riêng, rỗng khi không có). Chưa đối chiếu trực quan bằng ảnh mới ở lượt này — cần người dùng mở bản mới ở layout siêu nhỏ xác nhận hai dòng hiển thị đủ.

## 2026-12-23 · Đưa nhiệt độ CPU °C vào app (tầng 2 của mốc Nhiệt độ)

- Thêm `FanSpeedReader.cpuTemperature(at:)`: đọc `TC10`–`TC13` qua cùng giao thức AppleSMC sẵn có (chỉ đọc), lấy giá trị lớn nhất sau khi lọc hữu hạn và trong 0–120°C (`hottestCPUValue`), trả `MetricReading<Double>` unit `°C`/source `AppleSMC`; không đọc được key nào thì `unavailable(.notCollected)` để UI ẩn phần °C. Vào `SystemReadings.cpuTemperature` trong cùng sampling pipeline, `OverviewModel` đánh dấu stale như các metric hệ thống.
- Hiển thị: thẻ Thermal thêm dòng `CPU <số>°C` (làm tròn nguyên, `OverviewFormat.celsius`), dòng gọn ultra-small thêm đoạn `CPU …°C`; accessibility đọc kèm “CPU temperature: …”. Hàng hiện khi có quạt, trạng thái nhiệt tươi hoặc CPU °C tươi. Máy không có key `TC10`–`TC13` thì không hiện °C, không hiện số giả.
- Kiểm chứng: `xcodebuild test` → `** TEST SUCCEEDED **` gồm test mới lọc/lấy max/format và `ThermalText.cpuValue`; probe biên dịch từ chính `FanSpeedReader`/`MetricReading` thật ngay sau đợt build test đọc được mẫu tươi `96,9°C` (máy đang nóng do biên dịch ở lượt kiểm chứng, không phải số idle). Chưa mở app đối chiếu trực quan thẻ/dòng °C ở lượt này; chưa kiểm chứng trên model máy khác; chưa tăng build number (sẽ tăng khi đóng bản phát hành kế tiếp).

## 2026-12-23 · POC tầng 2: đọc nhiệt độ °C qua AppleSMC trên M1 Pro (chỉ đọc, đạt để vào app sau)

- Phương pháp: harness Swift độc lập ngoài app target dùng cùng giao thức AppleSMC user client như `FanSpeedReader` (chỉ đọc, không sudo, không ghi). Liệt kê key theo index (lệnh 8) không dùng được từ user client (mọi index đều trả `#KEY`; `#KEY` đọc dạng big-endian cho tổng 2181 key) nên chuyển sang dò namespace key `Txxx` theo pattern chuẩn SMC (59.280 ứng viên, key không tồn tại bị firmware từ chối): tìm thấy **159 key `T…` tồn tại**, 128 key cho số trong khoảng 10–120, đều kiểu `flt ` (tên kiểu lưu đảo thứ tự byte như `FanSpeedReader` đã xử lý, giá trị float32 little-endian).
- Đối chiếu tải (8 tiến trình `yes` trong 45 giây, đã dừng sau POC): nhóm **`TC10`–`TC13`** tăng mạnh nhất `+14,4…+15,4°C` (idle 49,3–51,2°C → tải 64,0–65,9°C); các nhóm `Tp0*` tăng `+11…+14°C`, `Te*/Td*/Tg*/TC2*/TC3*` tăng `+7…+9°C`; nhóm `TD*/TB*/TH0*` gần như đứng yên (kiểu cảm biến bo mạch/ambient). `TVV0` trùng giá trị `TC11` (alias cùng cảm biến) — không lấy cả hai khi tính. `thermalState` vẫn `Nominal` suốt lúc tải, củng cố việc tầng 1 không thay được số °C. Kết luận POC: đọc được °C thật bằng quyền thường trên M1 Pro này; key ứng viên CPU là `TC10`–`TC13` theo bằng chứng phản ứng tải (nhãn chưa có xác nhận chính thức của Apple).
- Chưa làm: chưa đưa °C vào app (định nghĩa metric đề xuất: nhiệt CPU = giá trị lớn nhất trong `TC10`–`TC13` khi đọc tươi, ngoài khoảng hợp lý hoặc thiếu key thì `unavailable`/ẩn; kiểm chứng trên model khác trước khi công bố). Harness POC nằm ngoài repo (thư mục tạm của phiên), không phải code app.

## 2026-12-23 · Mốc Nhiệt độ tầng 1: trạng thái nhiệt `thermalState` cạnh Fan RPM

- Phạm vi lượt này theo `PLANS.md` §5: chỉ tầng 1. Thêm `ThermalLevel` (Nominal/Fair/Serious/Critical) vào domain, `ThermalStateReader` đọc `ProcessInfo.thermalState` trong cùng system pipeline (`SystemReadings.thermal`, có source `ProcessInfo.thermalState`, unit `level`, thời điểm và trạng thái unavailable nếu hệ điều hành trả trạng thái lạ), `OverviewModel` đánh dấu stale như các metric hệ thống khác.
- Hiển thị: `FanSpeedRow` nhận thêm `thermal` — layout thường thêm thẻ Thermal (màu live/caution/warning/critical theo bậc, kênh lỗi hiện `Unavailable`), ultra-small thêm đoạn `Thermal …` vào dòng gọn; hàng hiện khi có quạt hoặc đọc được trạng thái nhiệt tươi, ngược lại ẩn (máy không quạt vẫn thấy Thermal). Đây là bậc trạng thái của hệ điều hành, **không phải °C**; cảnh báo không đổi (vẫn CPU/memory pressure). Chưa có board Penpot riêng cho thẻ này — làm theo pattern thẻ Fan sẵn có, ghi ở đây để đối chiếu thiết kế sau.
- Kiểm chứng: `xcodebuild test` → `** TEST SUCCEEDED **` gồm 4 test mới `ThermalStateReaderTests` (ánh xạ 4 trạng thái, reading mang source/unit/thời điểm, chuỗi hiển thị/khả năng truy cập khi có giá trị và khi unavailable); probe biên dịch từ chính các file collector/domain thật trên máy này đọc được `.nominal` tươi (idle). Chưa mở app đối chiếu trực quan thẻ Thermal và chưa kiểm chứng trạng thái chuyển bậc khi máy nóng thật ở lượt này; chưa tăng build number (sẽ tăng khi đóng bản phát hành kế tiếp).
- **Chưa làm:** tầng 2 POC cảm biến °C qua SMC (chưa có key/đơn vị/đối chiếu đủ tin cậy trên M1 Pro nên app giữ nguyên “chưa có °C”), menu bar chưa hiển thị nhiệt, nhiệt chưa vào history/chart (dùng ở mốc đánh dấu phiên sau).

## 2026-12-23 · Chốt roadmap tiếp theo (chỉ cập nhật tài liệu, chưa code)

- Người dùng xác nhận hướng: cập nhật tài liệu trước, chưa triển khai code cho các ý mới ở lượt này. Đã ghi vào `PLANS.md` §1/§2/§5/§6/§7 và `OPENCODE.md`/`OPENCODE_PROMPTS.md`; đồng bộ các đoạn cũ lệch thực tế (deployment target macOS 14 thay giả định 26+, license MIT đã chốt, DMG + Sparkle đã phát hành thay “Sparkle hoãn”, M5 đã vượt phạm vi Debug-only, menu bar đã triển khai).
- Thứ tự đã chốt: (1) Nhiệt độ hai tầng — tầng 1 trạng thái nhiệt `thermalState` cạnh Fan RPM, tầng 2 POC cảm biến °C qua AppleSMC chỉ hiển thị khi key/đơn vị/đối chiếu đạt (private API, theo model; chưa có số °C nào được công bố); (2) đánh dấu mốc phiên build/debug thủ công trên chart 5 phút, xem CPU/pressure/RPM/nhiệt/workload quanh mốc, lưu trong RAM; (3) M4b saved sessions trên đĩa (opt-in) gồm cả mốc; song song kiểm chứng trước phát hành kế tiếp: Sparkle đầu–cuối ở `/Applications`, đo ngân sách hiệu năng trên Release (vẫn chưa đo), notarization khi có Developer ID.
- Điều khiển quạt (ghi xuống SMC) được xác nhận **ngoài phạm vi sản phẩm**, không đưa vào roadmap; RPM/nhiệt chỉ đọc. Backlog P1/P2 cũ (đĩa, network, per-core, export…) giữ nguyên sau các mốc trên.
- **Chưa làm:** chưa sửa code (không có thermalState, chưa POC SMC °C, chưa UI mốc phiên, chưa M4b), chưa có board Penpot cho UI nhiệt/mốc, chưa build/chạy kiểm chứng lượt này. Các mốc trên cần giao riêng từng lượt kèm điều kiện qua mốc trong `PLANS.md` §5.

## 2026-12-23 · Kiểm tra mất icon ở build 11 trong Finder

- Ảnh người dùng cho thấy app ở `build/Release/...` hiện icon trắng generic trong Finder. Kiểm tra gói build 11: `AppIcon.icns` hợp lệ (iconutil đọc được iconset), `CFBundleIconName`/`CFBundleIconFile` đúng — icon không mất trong bundle.
- Nguyên nhân: cache icon của Finder/LaunchServices cho đúng đường dẫn `build/Release` (bản ở đường dẫn này trước khi gắn asset catalog chưa có icon; các bản tạm thời lại nằm ở path khác nên hiện đúng). Đã chạy `lsregister -f -R -trusted` + `touch` bundle; probe `NSWorkspace.icon(forFile:)` sau đó trả về đúng icon MacPulse thật.
- **Chưa làm:** chưa đối chiếu lại trong Finder sau khi mở lại thư mục Products; nếu vẫn trắng thì relaunch Finder hoặc chuyển app sang đường dẫn mới (`/Applications`) sẽ hết cache cũ.

## 2026-12-23 · Thêm LICENSE MIT + ảnh social preview 1280×640

- Thêm file `LICENSE` MIT (bản quyền 2026 Dung Nguyen) ở root repo và sửa mục License trong README thành MIT; GitHub API đã nhận diện license là MIT. Commit/push bằng identity cá nhân như các commit trước.
- Vẽ ảnh social preview 1280×640 từ icon app + palette/typography Inter của project (nền tối, tên MacPulse, tagline, đường pulse, chip tính năng) lưu tại `build/social-preview-1280x640.png`. GitHub không có API upload social preview nên việc gắn ảnh phải làm thủ công trong Settings → Social preview → Edit (tải file này lên).
- **Chưa làm:** chưa upload social preview (cần thao tác web UI của người dùng); homepage vẫn để trống vì chưa có website.

## 2026-12-23 · Hoàn thiện trang GitHub (description/topics/release notes/README)

- Repo trước đó trống description/topics, Release còn mang tên build 13, README chưa nhắc menu bar/Sparkle/fan mọi layout và còn ghi "no network use"/"no DMG yet". Đã cập nhật: description + 12 topics qua API; đổi tên Release thành `MacPulse 1.0 (build 16)` với ghi chú cài đặt/Gatekeeper/yêu cầu đúng thực tế; sửa README (mục Install dùng link Releases, menu bar + fan mọi layout + auto-update, network chỉ còn Sparkle check sau khi được hỏi quyền, macOS 14 đã kiểm chứng trên máy 14 và 26.7.3). Commit và push README, kiểm chứng lại bằng API công khai (lúc đầu bản đọc cũ do cache CDN 60 giây).
- **Còn trống có chủ ý:** license chưa chọn (README ghi maintainer chưa chốt, GitHub hiển thị No license), homepage để trống vì chưa có website, ảnh social preview chưa đặt (API không upload được). Wiki/Projects vẫn bật nhưng trống.

## 2026-12-23 · Chốt ký Release bằng Apple Development cá nhân (Team ID thật) + phát hành build 16

- Người dùng mở thử DMG build 15 ký team và app lên được — xác nhận nguyên nhân crash cũ: cert tự ký không nhúng Team ID (`TeamIdentifier=not set`) nên vẫn lệch team dưới translocation; chứng chỉ Apple Development cá nhân (Team ID `MM886KU7BH`) nhúng team thật lên mọi thành phần (`Authority` + `TeamIdentifier` đã kiểm chứng trên app và Sparkle.framework).
- Cố định vào project: Release ký bằng cert cá nhân đó (Debug giữ ad-hoc), nâng build 15 → 16. Giấy chứng nhận tự ký do đó không còn dùng cho bản phát hành (backup vẫn ở `~/Desktop/macpulse-selfsign/` ngoài repo); khi có Developer ID cùng team thì thay identity mà không phá chuỗi cập nhật.
- Đã thay asset trên Release `v1.0.0`: xóa DMG 14/appcast cũ, upload `MacPulse-1.0-16.dmg` (3,2 MB) + appcast build 16 ký EdDSA. Kiểm chứng feed công khai tải về đúng appcast local (SHA-256 trùng), enclosure trả 200 đúng kích thước; app build 16 mở trực tiếp tại chỗ chạy bình thường. Nút kiểm tra cập nhật nằm trong popover menu bar (`Check for Updates…`); app phải nằm trong `/Applications` (không chạy từ DMG-translocated) để Sparkle cài được bản mới.
- **Chưa kiểm chứng** luồng Sparkle cài đặt thật đầu-cuối (tải → thay bundle → mở lại) trên máy người dùng cuối; các bản cài build ≤14 ký khác identity cần cài đè DMG 16 một lần.

## 2026-12-23 · DMG build 15 để mở thử trực tiếp từ DMG (bản tự ký)

- Build lại Release từ source hiện tại sau khi nâng `CURRENT_PROJECT_VERSION` 14 → 15; bundle ký bằng chứng chỉ tự ký thống nhất (`Authority=MacPulse Self Signed` trên app), `codesign --verify --deep --strict` hợp lệ. Đóng `build/MacPulse-1.0-15.dmg` (3,2 MB), mount kiểm tra build 15/ký hợp lệ.
- Chạy vòng tái hiện translocation tự động với app build 15: `open` bị Gatekeeper chặn trước khi tiến trình khởi động (không phát sinh crash report mới) — khác với crash dyld của build 13; vòng tự động không phân biệt được bước trust Gatekeeper bằng thao tác chuột của người dùng. Release trên GitHub hiện vẫn phục vụ DMG build 14; chỉ thay asset sang bản 15 sau khi người dùng mở thử trực tiếp từ DMG và xác nhận app lên được.

## 2026-12-23 · Sửa crash mở từ DMG ở build 13/14: ký tự ký thống nhất toàn bundle + DMG build 14

- **Triệu chứng:** cài từ DMG rồi mở app báo lỗi hệ thống. Crash report cùng máy ghi dyld dừng ngay khi khởi động: nạp `Sparkle.framework` bị từ chối vì "different Team IDs" dưới App Translocation (app mở trực tiếp từ DMG đã tải về + đã trust Gatekeeper).
- **Đã thử và không đủ:** tắt library validation bằng build setting (không nhúng entitlement khi ký ad-hoc thủ công), thêm entitlement `disable-library-validation` tường minh, và tắt hẳn hardened runtime bằng override — cả ba vẫn crash đúng lỗi dyld cũ trong vòng tái hiện (DMG có quarantine, mở từ volume read-only). Mọi thành phần đều ad-hoc không Team ID; dưới translocation dyld suy ra team khác nhau giữa app và framework nên chỉ khớp khi cả bundle dùng chung một identity có Team.
- **Thay đổi:** tạo chứng chỉ tự ký "MacPulse Self Signed" (OU=MacPulse) trong login keychain, ký Release (app + Sparkle + helper/XPC đều cùng identity này), Debug giữ nguyên ad-hoc. Chứng chỉ hết hạn 10 năm; bản sao khóa nằm ngoài repo tại `~/Desktop/macpulse-selfsign/` (cần chuyển vào password manager). Khi có Developer ID thật, đổi identity một lần và người dùng cài lại thủ công một lần.
- **Kiểm chứng:** vòng tái hiện translocation với bản tự ký: app sống sau 4 giây, không có crash report mới (trước đó bản 13 chết kèm report dyld). Test Debug xanh (`** TEST SUCCEEDED **`). Đóng DMG build 14, thay toàn bộ asset trên Release `v1.0.0` (xóa DMG 13 + appcast cũ, upload DMG 14 + appcast mới ký EdDSA), feed công khai tải về appcast build 14 trùng SHA-256 bản local, enclosure trả 200 đúng kích thước. Lần thử mở DMG 14 bằng `open` tự động bị Gatekeeper chặn trước khi chạy (không có crash report) nên bước xác nhận cuối là người dùng mở trực tiếp từ DMG như lần crash trước.
- **Giới hạn:** app vẫn chưa notarize nên người nhận vẫn cần trust Gatekeeper lần đầu; mở trực tiếp từ DMG (translocated, read-only) sẽ không tự cài được bản cập nhật — Sparkle sẽ yêu cầu chuyển app vào `/Applications` như thông lệ.

## 2026-12-23 · Phát hành Release v1.0.0 trên GitHub (Sparkle feed thật)

- Đã tạo Release `v1.0.0` (`MacPulse 1.0 (build 13)`, không phải prerelease) trên `dungbeo1997vn/MacPulse` bằng GitHub API với credential đã đăng nhập trong máy, upload `MacPulse-1.0-13.dmg` (3.386.863 bytes) và `appcast.xml` (877 bytes).
- Kiểm chứng đầu-cuối không cần đăng nhập: `SUFeedURL` (`releases/latest/download/appcast.xml`) tải về appcast có SHA-256 giống hệt bản local, chứa `sparkle:version=13`; URL enclosure DMG trả 200 đúng kích thước. Các bản cài build 13 từ đó tự kiểm tra được cập nhật qua GitHub Releases.
- **Chưa kiểm chứng** luồng cài đặt tự động trong app (tải → thay bundle → mở lại) bằng cách bấm chạy thật trên máy người dùng cuối; feed và enclosure đã đúng định dạng Sparkle.

## 2026-12-23 · Chuẩn bị push GitHub cá nhân: đổi identity commit, chưa push

- Repo `dungbeo1997vn/MacPulse` trên GitHub đang trống (chưa có commit nào, đã xác minh bằng API và `git ls-remote`). Các commit local trước đó mang author/committer là email công việc cũ nên không thể push nguyên trạng.
- Đã đặt identity của repo này thành tài khoản cá nhân, commit phần Sparkle còn treo, rồi viết lại author/committer của các commit cũ sang identity cá nhân bằng `git filter-branch` (chỉ thay các commit thuộc email cũ; commit gốc `dev@macpulse.local` giữ nguyên), xóa `refs/original`, expire reflog và `gc --prune=now`.
- Kiểm chứng sau viết lại: mọi commit chỉ còn hai email `dungbeo1997vn@gmail.com` và `dev@macpulse.local`; tìm toàn bộ lịch sử patch không còn chuỗi email công việc cũ. Remote vẫn trống ở thời điểm ghi.
- **Đã push và kiểm chứng:** người dùng đã đăng nhập tài khoản cá nhân và push `master` lên `dungbeo1997vn/MacPulse`. Kiểm tra lại bằng `git ls-remote` và GitHub API: remote `master` trùng HEAD local, credential lưu trong keychain thuộc tài khoản cá nhân, toàn bộ commit trên GitHub chỉ mang email cá nhân và `dev@macpulse.local` ở commit gốc — không có email công việc cũ. Bước còn lại: tạo Release `v1.0.0` và upload DMG build 13 + appcast như đã chuẩn bị.

## 2026-12-23 · Feed URL thật qua GitHub Releases (dungbeo1997vn/MacPulse) + DMG build 13

- Tài khoản GitHub cá nhân `dungbeo1997vn` tồn tại (0 public repo, repo `MacPulse` chưa được tạo); đã gắn remote `origin` = `https://github.com/dungbeo1997vn/MacPulse.git` cho project. Đổi `SUFeedURL` từ placeholder sang `https://github.com/dungbeo1997vn/MacPulse/releases/latest/download/appcast.xml`, nâng build 12 → 13.
- Build Release mới (thành công, `CFBundleVersion=13`, feed đúng địa chỉ trên trong bundle) và đóng `build/MacPulse-1.0-13.dmg` (3,2 MB, ký ad-hoc). Sinh lại `build/updates/appcast.xml` bằng `generate_appcast --account local.macpulse.app --download-url-prefix https://github.com/dungbeo1997vn/MacPulse/releases/latest/download/` — enclosure build 13 trỏ đúng Release mới nhất. Mount DMG kiểm tra build/feed đúng, ký hợp lệ.
- **Bước còn lại của người dùng:** tạo public repo trống `MacPulse` trên GitHub → commit toàn bộ thay đổi Sparkle → `git push origin master` (cần xác thực HTTPS bằng token/SSH của tài khoản này) → tạo Release (tag `v1.0.0`, không prerelease) và upload `MacPulse-1.0-13.dmg` + `appcast.xml`. Từ đó các bản cài build 13 tự cập nhật được; bản 12 (feed placeholder) phải cài lại bản 13 thủ công một lần.

## 2026-12-23 · Tích hợp Sparkle tự cập nhật (ad-hoc) + DMG/appcast build 12

- **Thay đổi:** thêm Sparkle 2.11.1 qua Swift Package Manager (chỉ target MacPulse), khởi tạo `SPUStandardUpdaterController` dùng chung vòng đời app (không khởi động dưới test host), thêm nút `Check for Updates…` trong popover menu bar. Nâng `CURRENT_PROJECT_VERSION` 11 → 12.
- **Info.plist vật lý:** Xcode chỉ sinh khóa Info.plist chuẩn từ `INFOPLIST_KEY_*` nên `SUFeedURL`/`SUPublicEDKey` bị bỏ qua — đã chuyển app sang `MacPulse/Info.plist` thật (`GENERATE_INFOPLIST_FILE=NO`, `INFOPLIST_FILE=MacPulse/Info.plist`) chứa toàn bộ khóa hiện tại + hai khóa Sparkle (biến `$(...)` giữ nguyên giá trị động). Còn cảnh báo thừa `Resources/Info.plist` do synchronized group; thử exception set không hợp định dạng Xcode này nên đã hoàn lại, file thừa vô hại.
- **Khóa Ed25519:** sinh một lần bằng `generate_keys --account local.macpulse.app`, private key nằm trong login Keychain của máy này và đã export backup ra `~/Desktop/macpulse-sparkle-private.key` — cần chuyển vào password manager và xóa bản ở Desktop; mất private key thì mọi bản cài cũ không cập nhật được nữa. Public key nhúng trong app: `QxU7j1D86ctmnBu0/aLGF1KFh819UfUC5LbUrFEYyCs=`.
- **Feed URL đang là placeholder** `https://updates.example.com/macpulse/appcast.xml` vì repo chưa có remote: trước khi gửi bản Sparkle đầu cho người khác phải tạo repo/host thật, đổi `SUFeedURL` trong `MacPulse/Info.plist` (và tiền tố enclosure khi sinh appcast) rồi build lại. Bản cài trước build 12 không có Sparkle nên phải cài thủ công lần đầu.
- **Kiểm chứng:** `xcodebuild test` → `** TEST SUCCEEDED **` (app load được Sparkle framework ký ad-hoc khi chạy test host); build Release → `** BUILD SUCCEEDED **`; `build/MacPulse-1.0-12.dmg` (3,2 MB) mount kiểm tra: build 12, minOS 14.0, đủ `SUFeedURL`/`SUPublicEDKey`, có `Sparkle.framework`, ký hợp lệ. Đã sinh `build/updates/appcast.xml` đã ký EdDSA cho enclosure build 12 (`sparkle:version=12`, `minimumSystemVersion=14.0`, arm64) bằng `generate_appcast --account local.macpulse.app` — sẵn sàng upload cùng DMG lên host thật.
- **Chưa kiểm chứng:** luồng cập nhật thật đầu-cuối (tải appcast → thay app → mở lại) vì chưa có feed host thật; hành vi library validation với hardened runtime trên máy người nhận; chuyển Developer ID sau này sẽ bắt buộc cài lại thủ công một lần.

## 2026-12-23 · Build Release từ source hiện tại (build 11)

- Nâng `CURRENT_PROJECT_VERSION` 10 → 11 cho cả 4 cấu hình. Lệnh: `xcodebuild build -configuration Release -derivedDataPath build/Release` (không có instance MacPulse nào đang chạy khi build) → `** BUILD SUCCEEDED **`.
- Sản phẩm: `build/Release/Build/Products/Release/MacPulse.app` (5,7 MB; `1.0 (11)`, `LSMinimumSystemVersion=14.0`, icon `AppIcon`, arm64; `codesign --verify --deep --strict` hợp lệ; đủ `AppIcon.icns`/`Assets.car` và tài nguyên hiện có).
- Source không đổi so với build 10 ngoài số version; chưa chạy lại test lượt này.
- Đã đóng thêm `build/MacPulse-1.0-11.dmg` (2,4 MB) từ chính bundle build 11 này (không build lại): DMG build 10 trước đó khác bản này ở số build trong gói. DMG 11 đã mount kiểm tra: build 11/minOS 14.0/icon `AppIcon`, ký hợp lệ.

## 2026-12-23 · Đàm phán kích thước buffer RAM với kernel (mọi OS ≥ 14) + DMG build 10

- **Cơ chế:** `vm_statistics64` chỉ thêm trường ở cuối giữa các phiên bản nên các trường RAM ở đầu giữ nguyên vị trí word; kernel ghi đúng số word của phiên bản nó và trả count thật. Đọc RAM nay truyền buffer theo kích thước struct SDK, nhận mọi count trả về đủ tới word 32 (compressor), và nếu kernel mới hơn báo `KERN_INVALID_ARGUMENT` kèm count cần thiết lớn hơn buffer thì cấp lại buffer đúng kích thước đó và gọi lại một lần — không còn phụ thuộc việc SDK build khớp kernel máy người dùng (14.x tới 26.7.3 và mới hơn). Nâng `CURRENT_PROJECT_VERSION` 9 → 10.
- **Kiểm chứng:** test giải mã đúng với count 33/76/104/200; probe file collector thật trên máy phát triển đọc 30,9 GiB; `xcodebuild test` → `** TEST SUCCEEDED **`; build Release → `** BUILD SUCCEEDED **`; `build/MacPulse-1.0-10.dmg` mount kiểm tra app build 10/minOS 14.0 ký hợp lệ (2,4 MB).
- **Chưa kiểm chứng runtime thật trên 14 và 26.7.3:** cần cài DMG build 10 lên máy macOS 14 (đã có) và máy 26.7.3 của bạn người dùng để đóng vòng kiểm chứng; các metric còn lại không qua đường count này.

## 2026-12-23 · Sửa đọc RAM trên macOS 14 (count theo phiên bản kernel) + DMG build 9

- **Triệu chứng:** trên máy macOS 14 của người dùng, CPU/pressure/swap/quạt đọc được nhưng RAM đã dùng báo `Permission denied` (ảnh Overview build 8).
- **Nguyên nhân:** `vm_statistics64_data_t` của SDK mới (macOS 27) có 104 word, kernel macOS 14 chỉ ghi số word của struct bản cũ và trả `count` nhỏ hơn. Code cũ bắt buộc `count` khớp đúng 104 nên loại kết quả, rồi gán nhãn từ `errno` sót lại (Mach không đặt errno) thành Permission denied. Các trường đầu struct (active/inactive/wire/purgeable/speculative/compressor ở word 1/2/3/22/23/32) giữ nguyên vị trí giữa các phiên bản.
- **Thay đổi:** `SystemMemoryReader.usedBytes()` đọc buffer word thô, chấp nhận mọi `count` trả về đủ tới word 32, giải mã theo vị trí word cố định (`usedBytes(words:returnedCount:pageSize:)`), bỏ suy diễn lý do từ errno cho lời gọi Mach (dùng `kern_return_t`). Thêm test giải mã với count 33 kiểu kernel cũ và count thiếu trường thì nil. Nâng `CURRENT_PROJECT_VERSION` 8 → 9.
- **Kiểm chứng:** probe dùng đúng file collector thật trên máy phát triển đọc được RAM 30,9 GiB (khớp số liệu trước đây); `xcodebuild test` → `** TEST SUCCEEDED **`; build Release → `** BUILD SUCCEEDED **`; `build/MacPulse-1.0-9.dmg` (2,4 MB) mount kiểm tra app build 9/minOS 14.0, ký hợp lệ.
- **Chưa kiểm chứng trên macOS 14 thật** — cần người dùng cài DMG build 9 lên máy 14 để xác nhận RAM hiện số; các metric còn lại trên máy đó đã chạy đúng ở build 8.

## 2026-12-23 · Hỗ trợ macOS 14 (deployment target 14.0) + DMG build 8

- **Thay đổi:** đổi `MACOSX_DEPLOYMENT_TARGET` 26.0 → 14.0 ở cả 6 cấu hình trong `project.pbxproj`; không sửa code nguồn vì typecheck với target macOS 14 cho 0 lỗi (không API nào vượt macOS 14, không Liquid Glass). Nâng `CURRENT_PROJECT_VERSION` 7 → 8 cho cả 4 cấu hình. Cập nhật README: yêu cầu macOS 14+, Apple Silicon, ghi rõ macOS 14 chưa kiểm chứng runtime.
- **Kiểm chứng:** `xcodebuild test` Debug → `** TEST SUCCEEDED **`; build Release → `** BUILD SUCCEEDED **`. Bundle ghi `CFBundleVersion=8`, `LSMinimumSystemVersion=14.0`, Mach-O `minos 14.0`, arm64, codesign hợp lệ. Đóng `build/MacPulse-1.0-8.dmg` (2,4 MB, ký ad-hoc) và mount kiểm tra: app trong DMG đúng build 8/minOS 14.0, ký hợp lệ.
- **Chưa kiểm chứng runtime trên macOS 14 thật** (máy phát triển chạy macOS 27): hành vi `MenuBarExtra`/Charts và đọc RPM qua AppleSMC trên macOS 14 chưa đo; kênh quạt đọc lỗi vẫn có trạng thái `Unavailable`. Binary vẫn arm64-only nên máy Intel chạy macOS 14 không mở được.

## 2026-12-23 · Đóng gói DMG bộ cài build 7 để gửi người khác

- **Version:** nâng `CURRENT_PROJECT_VERSION` 6 → 7 cho cả 4 cấu hình (bundle `1.0 (7)`) theo quy ước mỗi bản build mới tăng version.
- **Chữ ký:** máy hiện chỉ có chứng chỉ Apple Development/iPhone Developer (một chứng chỉ đã bị revoke), không có Developer ID Application nên chưa ký phân phối và chưa notarize được. App và DMG ký ad-hoc + hardened runtime như cấu hình hiện có; người nhận sẽ bị Gatekeeper chặn ở lần mở đầu và cần qua bằng chuột phải → Open (hoặc `xattr -dr com.apple.quarantine`).
- **Đóng gói:** build Release mới vào DerivedData tạm, stage gồm `MacPulse.app` + lối tắt `Applications`, tạo `build/MacPulse-1.0-7.dmg` (2,4 MB, UDZO, ký ad-hoc) bằng `hdiutil create`, ký DMG bằng `codesign -s -`.
- **Kiểm chứng:** `hdiutil verify` CRC hợp lệ; mount thử thấy `MacPulse.app` + `Applications`, bundle trong DMG ghi `CFBundleVersion=7`, arm64, `codesign --verify --deep --strict` hợp lệ cả app trong DMG lẫn file DMG. Yêu cầu máy nhận: Apple Silicon, macOS 26+.
- **Chưa làm:** chưa notarize bằng Developer ID (cần chứng chỉ Developer ID Application + tài khoản Apple Developer để gửi `notarytool`); chưa kiểm tra mở app từ DMG trên máy khác.

## 2026-12-23 · Căn thẳng hàng chữ/biểu tượng trên nhãn menu bar + build version 6

- **Nguyên nhân lệch hàng:** ảnh người dùng cho thấy biểu tượng tam giác thấp hơn hàng chữ. Đo bitmap vẽ thử: tâm hàng chữ cao hơn tâm khung 2.5pt (kể cả khi baseline theo công thức capHeight), tâm biểu tượng thấp hơn 0.5pt; thêm vào đó biểu tượng bị ép vào ô vuông 14×14 làm méo tỉ lệ thật (17×15).
- **Thay đổi:** vẽ biểu tượng theo tỉ lệ thật (cao 13pt) nhích lên 0.5pt, hạ baseline chữ 2.5pt — cả hai về cùng trục giữa khung 22pt (số đo từng biểu tượng: tam giác/circle lệch 0.5pt, octagon 0pt, gộp thành một hiệu chỉnh 0.5pt). Nâng `CURRENT_PROJECT_VERSION` 5 → 6 cho cả 4 cấu hình.
- **Kiểm chứng:** probe vẽ bitmap xác nhận tâm chữ và tâm biểu tượng cùng về 10.5/22 sau hiệu chỉnh; typecheck + test + build Release đều đạt, sản phẩm `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-v6-release/Build/Products/Release/MacPulse.app` (`1.0 (6)`, ký hợp lệ).
- **Chưa làm:** chưa đối chiếu trực quan nhãn mới trên máy; instance build 5 vẫn đang chạy, cần thoát rồi mở bản v6.

## 2026-12-23 · Menu bar vẽ vào NSImage cố định (đủ CPU/biểu tượng/RAM) + build version 5

- **Nguyên nhân mất biểu tượng ở build 4:** biểu tượng SF Symbol nhúng inline trong `Text` (nội suy) bị macOS bỏ trống khi render nhãn menu bar — ảnh người dùng còn nguyên khoảng trắng giữa `·` và RAM. Các vòng trước cũng xác định: nhiều `Text` con bị gộp mất phần; chỉ cấu trúc ảnh/chữ đơn giản mới render đủ.
- **Thay đổi:** toàn bộ nhãn được vẽ vào một `NSImage` (template) kích thước cố định suy từ tổng RAM (`MenuBarText.labelWidth`): border bo góc, CPU căn phải trong ô mẫu `100%`, dấu `·`, biểu tượng pressure 14pt cạnh RAM, RAM căn phải trong ô mẫu dài nhất. Nhãn menu bar đưa đúng một `Image(nsImage:)` vào. Nâng `CURRENT_PROJECT_VERSION` 4 → 5 (cả 4 cấu hình) theo quy ước mỗi bản build mới tăng version.
- **Kiểm chứng:** probe AppKit ngoài app xác nhận baseline vẽ chữ theo công thức `(height − capHeight)/2` nằm trọn trong khung 22pt không bị cắt (hàng chữ 3–14/22). Typecheck không cảnh báo; thêm test `labelWidth` chỉ phụ thuộc tổng RAM; `xcodebuild test` → `** TEST SUCCEEDED **`; build Release → `** BUILD SUCCEEDED **`, sản phẩm `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-v5-release/Build/Products/Release/MacPulse.app` (`1.0 (5)`, ký hợp lệ).
- **Chưa làm:** chưa mở app đối chiếu trực quan nhãn vẽ trên máy. Instance build 4 vẫn đang chạy — cần thoát rồi mở bản v5 để kiểm chứng, phân biệt bằng `CFBundleVersion=5`.

## 2026-12-23 · Menu bar một Text duy nhất (hiện đủ CPU/biểu tượng/RAM) + nâng build version 4

- **Chẩn đoán:** chỉ có một instance MacPulse đang chạy (bản `menubar3-release`) nên không phải trùng instance. Nhãn menu bar nhiều `Text` con (ô CPU, dấu, icon, ô RAM) bị macOS gộp mất phần, chỉ giữ biểu tượng và một số — ảnh người dùng còn nguyên thứ tự đó. Đổi nhãn thành **một `Text` duy nhất** dùng nội suy có biểu tượng inline cạnh RAM (`23% · ⚠ 31.1/32 GiB` dạng mẫu), vẫn trong khung border + chiều rộng cố định theo mẫu dài nhất và `minimumScaleFactor(0.85)` chống cắt chữ. Cấu trúc một-Text là cấu trúc đã hiện đủ số ở các bản trước.
- **Version:** nâng `CURRENT_PROJECT_VERSION` 3 → 4 cho cả 4 build config theo yêu cầu người dùng (giữ `MARKETING_VERSION = 1.0` → bundle `1.0 (4)`); từ nay mỗi bản build mới nâng build version để phân biệt.
- **Kiểm chứng:** typecheck nguồn app không cảnh báo, `git diff --check` đạt; `xcodebuild test -configuration Debug` → `** TEST SUCCEEDED **`; `xcodebuild build -configuration Release` → `** BUILD SUCCEEDED **`, sản phẩm `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-v4-release/Build/Products/Release/MacPulse.app` (5,7 MB; `CFBundleVersion=4`, `CFBundleShortVersionString=1.0`; codesign hợp lệ).
- **Chưa làm:** chưa mở app đối chiếu trực quan nhãn mới trên máy. Instance `menubar3-release` (build 3) vẫn đang chạy — cần thoát nó rồi mở bản v4, kiểm tra bằng `CFBundleVersion` trong gói trước khi kết luận.

## 2026-12-23 · Menu bar: đủ CPU + biểu tượng + RAM trong border, sửa đo độ rộng theo font thật

- Ảnh của người dùng cho thấy chỉ còn biểu tượng và số CPU, mất số RAM (ảnh không có border nên nghi là instance bản trước vẫn chạy; máy có thể chạy nhiều instance từ các thư mục build khác nhau, mỗi instance thêm một mục menu bar). Bản này đặt đủ ba phần trong một khung border duy nhất: ô CPU cố định, dấu `·`, biểu tượng pressure cạnh RAM, ô RAM cố định.
- Nguyên nhân kỹ thuật có thể khiến chữ bị cắt: ô được đo bằng `NSFont.monospacedDigitSystemFont` trong khi `Text` hiển thị bằng font hệ thống mặc định của menu bar — lệch font làm khung thiếu rộng. Sửa: đo bằng `NSFont.systemFont(13)` đúng cỡ chữ đặt tường minh (`.system(size: 13)`) trên từng `Text`, cộng dư địa 6pt, và thêm `minimumScaleFactor(0.85)` để chữ tự co thay vì bị cắt khi thiếu rộng.
- **Kiểm chứng:** typecheck + test + build Release đều đạt (`** TEST SUCCEEDED **`, `** BUILD SUCCEEDED **`), sản phẩm `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-menubar3-release/Build/Products/Release/MacPulse.app` (5,7 MB, ký hợp lệ).
- **Chưa làm:** chưa mở app đối chiếu trực quan trên máy. Cần thoát mọi instance MacPulse cũ (các thư mục build khác nhau) rồi mở đúng bản `menubar3-release` này để tránh nhầm với mục menu bar của instance cũ.

## 2026-12-23 · Menu bar: biểu tượng pressure cạnh RAM, khung border ô số cố định

- **Thay đổi:** theo ảnh người dùng, biểu tượng cảnh báo pressure chuyển từ đầu nhãn xuống đặt ngay trước số RAM (đây là cảnh báo bộ nhớ). Toàn bộ nhãn menu bar bọc trong border bo góc cố định; CPU và RAM mỗi thứ một ô rộng cố định riêng đo theo mẫu dài nhất (`100%`, và RAM theo tổng RAM thực của máy qua `MenuBarText.ramSlotSample`/`slotWidth`), icon cũng có khung 16pt cố định — số CPU/RAM thay đổi độ dài không còn làm khung xô lệch.
- **Kiểm chứng:** thêm test mẫu ô RAM và quan hệ độ rộng ô; typecheck nguồn app + `git diff --check` đạt; `xcodebuild test -configuration Debug` → `** TEST SUCCEEDED **`; `xcodebuild build -configuration Release` → `** BUILD SUCCEEDED **`, sản phẩm `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-menubar2-release/Build/Products/Release/MacPulse.app` (5,7 MB; icon + codesign hợp lệ).
- **Chưa làm:** chưa mở app đối chiếu trực quan khung mới trên máy; bề rộng ô đo ở cỡ chữ 13pt như lượt trước.

## 2026-12-23 · Quạt ở mọi layout + menu bar khung số cố định

- **Quạt mọi layout:** gộp hàng quạt thành `FanSpeedRow` dùng chung (`MetricCards.swift`): wide/compact hiện thẻ Fan dưới `MetricCardsRow`, small giữ hai thẻ như trước, ultra-small hiện một dòng gọn `Fan 0 2,321 RPM · Fan 1 2,521 RPM` ngay dưới khối CPU/RAM. Máy không có quạt vẫn ẩn ở mọi layout.
- **Menu bar mất số:** ảnh của người dùng cho thấy chỉ còn biểu tượng pressure — `Label` trong nhãn `MenuBarExtra` chỉ hiện icon. Đổi lại `HStack` (biểu tượng + `Text`) như bản đầu, và cố định khung chữ theo mẫu dài nhất `100% · 31.1/32 GiB` đo bằng `NSFont` ở 13pt (+16pt dư địa), căn phải, `fixedSize` ngang: item giữ nguyên bề rộng khi số CPU/RAM thay đổi độ dài thay vì nhảy liên tục.
- **Kiểm chứng:** thêm test `FanSpeedText.compactLine`; typecheck nguồn app + `git diff --check` đạt; `xcodebuild test -configuration Debug` → `** TEST SUCCEEDED **`; `xcodebuild build -configuration Release` → `** BUILD SUCCEEDED **`, sản phẩm `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-fanall-release/Build/Products/Release/MacPulse.app` (5,7 MB; icon + codesign hợp lệ). Đo thử độ rộng mẫu dài nhất được 121pt ở 13pt.
- **Chưa làm:** chưa mở app đối chiếu trực quan menu bar (khung cố định) và dòng quạt ultra-small trên máy; bề rộng khung suy từ cỡ chữ 13pt, máy đặt cỡ chữ menu bar lớn hơn có thể cần tăng dư địa.

## 2026-12-23 · Thêm tốc độ quạt Fan 0/Fan 1 ở layout nhỏ

- **Thay đổi:** thêm `MacPulse/Collectors/FanSpeedReader.swift` đọc RPM từng quạt qua AppleSMC (chỉ đọc, quyền thường): phát hiện số quạt qua `FNum` (dò `F0Ac`… khi thiếu), giải mã `flt `/`fpe2`, kiểm tra khoảng 0–20.000 RPM; mỗi kênh lỗi có `MetricReading` riêng. `SystemReadings.fans` mang dữ liệu theo pipeline hệ thống (kèm marking-stale). Layout `small` hiện hàng hai thẻ Fan 0/Fan 1 cạnh nhau dưới thẻ CPU/Memory khi máy có quạt, format `2,521 RPM` (`OverviewFormat.rpm`), VoiceOver đọc tên từng quạt; máy không quạt ẩn hàng. Ultra-small/wide/compact/menu bar chưa hiển thị quạt.
- **Bằng chứng trên máy này:** probe biên dịch dùng đúng file collector thật (stub type tối thiểu ngoài app) đọc được 2 kênh, `Fan 0: 0.0 RPM`, `Fan 1: 0.0 RPM` lúc quạt nghỉ — khớp POC Python cũ. Hai lỗi đã sửa trong lúc kiểm chứng: `IOServiceOpen` cần `mach_task_self_` (không phải `kIOMainPortDefault`), và khóa SMC phải ghi thứ tự đảo ngược dạng số nguyên.
- **Kiểm chứng:** typecheck nguồn app + `git diff --check` đạt; thêm `MacPulseTests/FanSpeedReaderTests.swift` (giải mã float/fpe2, độ dài sai, format RPM) — `xcodebuild test -configuration Debug` → `** TEST SUCCEEDED **`; `xcodebuild build -configuration Release` → `** BUILD SUCCEEDED **`, sản phẩm `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-fan-release/Build/Products/Release/MacPulse.app` (5,7 MB; `CFBundleIconName=AppIcon`; ký hợp lệ).
- **Chưa làm:** chưa mở app đối chiếu trực quan hàng quạt ở layout nhỏ; AppleSMC chưa xác minh trên model/macOS khác M1 Pro này; chưa đưa quạt vào wide/compact/ultra-small/menu bar. Cập nhật `README.md` và `docs/DESIGN_SYSTEM.md` tương ứng.

## 2026-12-23 · Làm gọn menu bar và hiển thị trạng thái bộ nhớ

- Ảnh kiểm tra của người dùng cho thấy số CPU/RAM đã hiện nhưng chấm trạng thái không đọc được. Đổi sang `Label` với một SF Symbol theo memory pressure (Normal, Warning, Critical, hoặc chưa có dữ liệu hiện hành), cạnh hai số gọn như `28% · 31.1/32 GiB`. Tooltip và nhãn VoiceOver ghi đầy đủ tên chỉ số.
- Popover làm nổi bật dòng `Memory pressure` và ghi giờ mẫu cuối. Menu bar dùng dấu gạch khi mẫu CPU/RAM bị cũ thay vì tiếp tục hiển thị số cũ như số hiện tại. Đã cập nhật test formatter cho trạng thái mẫu cũ.
- Kiểm chứng: typecheck nguồn app và `git diff --check` đạt. Chưa build lại, chạy test hay đối chiếu giao diện macOS trong lượt này.

## 2026-12-23 · Hiển thị CPU/RAM trên menu bar

- **Thay đổi:** thêm `MenuBarExtra` (kiểu `.window`) trong `MacPulse/App/MacPulseApp.swift`, dùng chung `OverviewModel` với cửa sổ chính. Label gồm chấm màu theo memory pressure + chuỗi `CPU 23% · RAM 18.2/32 GiB` (`MenuBarText` trong `MacPulse/Features/MenuBar/MenuBarViews.swift`); bấm vào mở popover chi tiết (CPU busy + idle/cores, RAM đã dùng/tổng kèm %, memory pressure, swap, thời điểm cập nhật, nút `Open MacPulse`/`Quit MacPulse`). Chưa thêm toggle ẩn/hiện menu bar và chưa đặt `LSUIElement` — app vẫn là app thường có icon Dock.
- **Sampling:** chuyển `.task` vòng lấy mẫu từ content cửa sổ chính sang label của `MenuBarExtra` để vẫn cập nhật khi cửa sổ đóng; trạng thái background giờ theo `NSApplication.didBecomeActive/didResignActive` ở label (thêm vào handler `scenePhase` của cửa sổ). Vòng system (`refreshSystem`) không còn giãn tối thiểu 10 giây khi background — chạy theo `samplingInterval` (mặc định 2 giây) để menu bar tươi; vòng quét tiến trình (`refreshProcesses`/workload) giữ nguyên nhịp giãn.
- **Trạng thái số liệu:** mẫu CPU đầu (`warmingUp`) hiện `--%`/`--` thay vì 0 giả; giá trị stale giữ số cũ trên label, popover hiện nhãn lý do; pressure thiếu dữ liệu hiện nhãn ngắn (`Warming up`…).
- **Kiểm chứng:** thêm `MacPulseTests/MenuBarTextTests.swift` (8 test: format CPU/RAM/%/pressure/label từ snapshot, placeholder khi warming-up/thiếu). `xcodebuild test -configuration Debug` → `** TEST SUCCEEDED **`; `xcodebuild build -configuration Release` → `** BUILD SUCCEEDED **`, sản phẩm `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-menubar-release/Build/Products/Release/MacPulse.app` (5,6 MB; `CFBundleIconName=AppIcon`; `codesign --verify --deep --strict` hợp lệ).
- **Chưa làm:** chưa mở app bản mới kiểm tra trực quan menu bar/popover trên máy (tiến trình cũ vẫn chạy từ `build/Release`, không thay bundle); chưa có toggle tắt menu bar hay tuỳ chọn chỉ hiện icon (tránh vướng notch) — làm khi người dùng yêu cầu.

## 2026-12-23 · Gắn app icon vào asset catalog + build lại Release

- **Thay đổi:** thêm `MacPulse/Assets.xcassets/AppIcon.appiconset` (đủ size macOS 16–1024, sinh từ `MacPulse/Resources/AppIcon-1024.png` bằng `sips`) và đặt `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` cho target MacPulse ở cả Debug/Release trong `MacPulse.xcodeproj/project.pbxproj`. Trước lượt này icon chỉ là resource thường, chưa có `CFBundleIconName`/`CFBundleIconFile` nên bundle dùng icon mặc định (đã ghi ở các entry icon trước).
- **Lệnh:** `xcodebuild build -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS' -configuration Release -derivedDataPath /private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-release-icon` → `** BUILD SUCCEEDED **`. Build vào DerivedData tạm vì tiến trình MacPulse cũ vẫn đang chạy từ `build/Release/Build/Products/Release/MacPulse.app`, không xoá/thay bundle đó.
- **Sản phẩm:** `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-release-icon/Build/Products/Release/MacPulse.app`.
- **Kiểm tra gói:** `Info.plist` có `CFBundleIconName=AppIcon`, `CFBundleIconFile=AppIcon`; `Contents/Resources` có `AppIcon.icns` và `Assets.car` (assetutil thấy các rendition `AppIcon`); `codesign --verify --deep --strict` hợp lệ.
- **Chưa làm:** chưa mở app bản mới kiểm tra trực quan icon trên Finder/Dock; chưa chạy test; chưa notarize/DMG. Bản trong `build/Release` vẫn là bản cũ chưa icon cho tới lượt build/thay bundle tiếp theo sau khi thoát tiến trình cũ.

## 2026-12-22 · Cấu hình Penpot MCP bằng userToken

- **Thay đổi:** bổ sung `userToken` (người dùng cung cấp) vào `url` của MCP server `penpot` trong `~/.config/opencode/opencode.json` (ngoài repo, không commit token). Trước đây URL chỉ là `https://design.penpot.app/mcp/stream` không có token.
- **Kiểm chứng kết nối:** gọi trực tiếp endpoint bằng JSON-RPC: `initialize` → HTTP 200, `serverInfo=penpot 1.0.0`, `protocolVersion=2024-11-05`; `tools/list` → HTTP 200, đủ 5 tool (`execute_code`, `high_level_overview`, `penpot_api_info`, `export_shape`, `submit_feedback`). Lần gọi đầu bằng User-Agent mặc định của Python bị Cloudflare chặn 403 (error 1010 `browser_signature_banned`) — không liên quan token; đổi User-Agent trình duyệt thì thông.
- **Chưa có session file:** trong session OpenCode hiện tại, `execute_code` báo `typeof penpot === "undefined"` (chưa plugin nào kết nối) và session này vẫn dùng kết nối MCP cũ trước khi sửa config. Cần khởi động lại OpenCode (session mới) để MCP reconnect với token, đồng thời mở file trong Penpot và kết nối MCP plugin trong UI thì agent mới đọc/sửa được design.

## 2026-12-22 · Build lại Release bản toggle sort, build 3

- **Version:** nâng `CURRENT_PROJECT_VERSION` 2 → 3 cho cả 4 build config; giữ `MARKETING_VERSION = 1.0` → bundle `1.0 (3)`.
- **Lệnh:** xoá `build/Release` và `xcodebuild build -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS' -configuration Release -derivedDataPath build/Release` (clean/fresh DerivedData, Xcode 27.2, 27B52) → `** BUILD SUCCEEDED **`.
- **Sản phẩm:** `build/Release/Build/Products/Release/MacPulse.app` (5,1 MB, arm64, bundle ID `local.macpulse.app`; SHA-256 binary `bb6d945904a95d86c67e14fdd290717bb8b9026cb7fc5a838f1e4c8c95263550`). Gồm toggle sort CPU/Footprint ở entry dưới.
- **Kiểm tra gói:** `CFBundleShortVersionString=1.0`, `CFBundleVersion=3`; `codesign --verify --deep --strict` hợp lệ (ad-hoc `Sign to Run Locally`, hardened runtime `adhoc,runtime`); `lipo -archs` = `arm64`; đủ resource `InterVariable.ttf`, `Inter-OFL.txt`, `AppIcon-1024.png`, `AppIcon.svg`. Log build không có cảnh báo biên dịch Swift; chỉ có cảnh báo bình thường của `appintentsmetadataprocessor` (không dùng AppIntents).
- **Chưa làm:** chưa chạy `xcodebuild test`, chưa mở app kiểm tra trực quan toggle; chưa notarize/DMG. Tiến trình MacPulse cũ đã dừng khi thay bundle — mở lại app để dùng bản mới.

## 2026-12-22 · Thêm toggle sort CPU/Footprint ở layout nhỏ

**Trạng thái:** Theo lựa chọn của người dùng sau entry kiểm tra ảnh dưới: lưu tiêu chí sort dùng chung ở `OverviewModel.appSort` (mặc định CPU), Small/Ultra-small có nút toggle `CPU`/`Footprint` ở header danh sách thay cho nhãn tĩnh, wide/compact dùng chung trạng thái qua Picker. CPU tie-break theo giá trị đã làm tròn số nguyên như hiển thị rồi mới tới footprint; sort Footprint tie-break bằng nguyên tắc ngược lại. Thêm test `roundedCPUTieBreaksByFootprint`. Typecheck app + test sources sạch. **Chưa build `xcodebuild`/chạy test/mở app bản mới và chưa rebuild Release** — app đang chạy vẫn là bản build 2 trước thay đổi này.

## 2026-12-22 · Kiểm tra ảnh thứ tự Running applications sau bản sửa tổng app

- **Phản hồi:** ảnh Small sau build 2 cho Device Hub 8% · 346,8 MiB, Zalo 6% · 1,2 GiB, ChatGPT 3% · 1,5 GiB, MacPulse 3% · 41,7 MiB, Xcode 2% · 11,6 GiB; người dùng thấy thứ tự chưa đúng vì Xcode RAM lớn nhất lại ở dưới.
- **Xác minh bản đang chạy:** tiến trình MacPulse PID 75991 khởi chạy 10:14:04, sau bundle build 10:13:35, `CFBundleVersion=2`, hash khớp bản Release mới → không phải app cũ.
- **Probe dữ liệu thật:** tổng CPU Xcode chỉ 1,4–5,2%/2 giây trong khi footprint ~11,8 GiB cố định (lldb-rpc-server ~6,2 GiB + SWBBuildService ~3 GiB đang idle); Device Hub ~6%, Zalo ~7%, ChatGPT dao động 0,6–3%. Thứ tự trong ảnh giảm dần đúng theo tổng CPU. `ps` snapshot cũng khớp (Device Hub ~6%, Zalo ~6,8%, Xcode main ~3,2%).
- **Simulator:** GUI `Simulator.app` không có main process tại thời điểm probe (runtime vẫn chạy headless, CPU workload ~52%) nên không có dòng trong Running applications — màn Workloads mới hiển thị nhóm này.
- **Nguyên nhân cảm nhận sai:** (1) mặc định sort theo CPU nên app RAM lớn nhưng idle tụt xuống; (2) CPU hiển thị làm tròn số nguyên trong khi sort theo giá trị thô — hai dòng cùng `3%` (ChatGPT/MacPulse) không phân biệt được bằng mắt, tie-break footprint chỉ áp dụng khi CPU thô bằng đúng nhau; (3) Small/Ultra-small không có nút đổi sort sang Footprint như wide/compact. Chưa sửa code lượt này; chờ người dùng chọn hướng (thêm toggle sort ở small/ultra-small, đổi mặc định Footprint, hoặc điểm tổng hợp).

## 2026-12-22 · Build lại Release với bản sửa tổng app, build 2

- **Version:** nâng `CURRENT_PROJECT_VERSION` 1 → 2 cho cả 4 build config trong `project.pbxproj`; giữ `MARKETING_VERSION = 1.0` → bundle `1.0 (2)`.
- **Lệnh:** `rm -rf build/Release && xcodebuild build -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS' -configuration Release -derivedDataPath build/Release` (clean/fresh DerivedData, Xcode 27.2, 27B52) → `** BUILD SUCCEEDED **`.
- **Sản phẩm:** `build/Release/Build/Products/Release/MacPulse.app` (5,1 MB, arm64, bundle ID `local.macpulse.app`, `CFBundleShortVersionString=1.0`, `CFBundleVersion=2`; SHA-256 binary `f86ea440341986159102fb45fd061c4701655e91bc91c21bd36432c8c099d8af`). Gồm bản sửa gộp tổng app + giảm nhịp workload Overview ở entry dưới.
- **Kiểm tra gói:** `codesign --verify --deep --strict` hợp lệ (ad-hoc `Sign to Run Locally`, hardened runtime flags `adhoc,runtime`), `lipo -archs` = `arm64`, đủ resource `InterVariable.ttf`, `Inter-OFL.txt`, `AppIcon-1024.png`, `AppIcon.svg`. Log build không có cảnh báo biên dịch Swift; chỉ có cảnh báo bình thường của `appintentsmetadataprocessor` (không dùng AppIntents).
- **Chưa làm:** chưa chạy `xcodebuild test` và chưa mở app bản mới kiểm tra trực quan; chưa notarize/DMG.

## 2026-12-22 · Sửa thứ tự Running applications theo tổng app (hướng 1)

**Trạng thái:** Đã triển khai theo lựa chọn của người dùng: mỗi dòng app cộng main process + helper/tiến trình con/runtime; sort tổng CPU giảm dần, hoà thì footprint; giảm tần suất quét workload ngoài màn Workloads. Typecheck source app + test source sạch; harness tạm dùng chính `WorkloadEngine` mới với dữ liệu thật cho kết quả tổng đúng và quét nhanh hơn. **Chưa build bằng `xcodebuild`, chưa chạy test, chưa mở app bản mới** (app Release đang chạy vẫn là bản trước khi sửa).

### Thay đổi chính

- **Gom app totals:** thêm `AppOwnershipResolver` (main process → executable trong bundle, bundle lồng nhau chọn path dài nhất, CoreSimulator/runtime khi Simulator đang chạy, ancestry dừng ở shell) và `AppUsageAggregator` (cộng CPU/footprint các thành viên; CPU đủ coverage `available`, thiếu một phần `estimated`, thiếu hết giữ reason; footprint tổng ≥2 tiến trình `estimated`, 1 tiến trình `available`). Mỗi tiến trình tối đa thuộc một app.
- **Một pipeline tiến trình dùng chung:** `WorkloadEngine.sample` trả `ProcessSample` gồm `apps` (tổng app) + `workloads` optional; `OverviewModel` gộp `refreshApps`/`refreshWorkloads` thành `refreshProcesses`. Bỏ actor `OverviewEngine` chỉ đo main process; `OverviewEngine.cpuUnit` giữ làm hằng đơn vị.
- **Nhịp workload:** chỉ màn Workloads quét theo `effectiveInterval`; Overview/Alerts/Settings tối thiểu 10 giây. Giữ baseline CPU theo identity cho tiến trình workload-only giữa các nhịp bỏ qua, tránh warming-up lặp lại. Ngưỡng stale workload dùng cadence của snapshot gần nhất; đổi màn không reset generation (không mất baseline), chỉ xin workload snapshot ở tick kế.
- **Sort/UI:** `AppSort.ranksBefore` sort CPU (hoặc footprint) giảm dần rồi tie-break theo metric còn lại, sau đó tên/PID. Đổi tooltip/footnote thành tổng app (`App total CPU/footprint`, `Totals include app helpers and child processes`); cập nhật comment `AppUsage`, README/OPENCODE.

### Kiểm chứng

- `swiftc -typecheck ... -D DEBUG` app sources → exit 0; emit module `MacPulse` `-enable-testing` rồi typecheck toàn bộ `MacPulseTests/*.swift` → exit 0 (gồm test mới `AppOwnershipResolverTests`, `AppUsageAggregatorTests`, `AppSortTests`).
- Harness tạm ngoài repo chạy `WorkloadEngine` thật 5 tick × 2 giây: Xcode gom 15 tiến trình (gồm lldb-rpc-server/SWBBuildService), footprint 12.632 MiB; ChatGPT 23 tiến trình; Google Chrome 29 tiến trình; Device Hub tách riêng khỏi Xcode (đúng path lồng nhau). `includeWorkloads=false` 11–15 ms/lượt, `includeWorkloads=true` 43–52 ms/lượt (trước đây workload scan chạy mỗi 2 giây).
- **Chưa làm:** chưa `xcodebuild build`/`test`, chưa mở bản app mới, chưa đo lại CPU/RSS thực tế của app bản mới; chưa rebuild Release.

## 2026-12-22 · Rà phản hồi thứ tự "Running applications"

- **Phản hồi:** đôi lúc thấy app khác lên đầu dù CPU/RAM thua Xcode/Simulator; ảnh chụp Small 380 cho thấy Xcode 15% · 3.6 GiB, MacPulse 6% · 49 MiB, Docker 0% · 246.1 MiB (đúng thứ tự CPU giảm dần).
- **Rà code:** `AppSort.ranksBefore` (`AppListSection.swift`) giảm dần theo CPU, hoà thì tên rồi PID; cả Small/Ultra-small đều dùng `AppSort.cpu.ranksBefore`; wide/compact mặc định CPU và chỉ đổi sang footprint khi chọn Picker. RAM không phải khoá sort khi đang sort CPU. Công thức CPU/footprint đọc qua `proc_pid_rusage` đã đối chiếu probe C: `ri_user_time/ri_system_time` đúng là Mach ticks (timebase 125/3), nhân `nanosecondsPerTick` cho kết quả khớp `getrusage` (~2,10 s user cho ~2,14 s elapsed).
- **Probe dữ liệu thật (không điều khiển UI, script tạm ngoài repo):** 20 app GUI regular, 10 nhịp 2 s. Xcode main process dao động mạnh 1,4–13,7% CPU nhưng footprint ~2,76 GiB; MacPulse tự dùng ~6,5–7,1% CPU (quét workload toàn bộ tiến trình mỗi 2 s ngay trên Overview), Device Hub ~5,8–7,1%, OpenCode ~6–7%; nhiều nhịp MacPulse/OpenCode/Device Hub xếp trên Xcode main process. Thứ tự sort luôn khớp giá trị CPU hiển thị, không thấy đảo ngược dữ liệu trong probe.
- **Nguyên nhân khả dĩ:** (1) Running applications chỉ đo CPU/footprint của **main process** trong cửa sổ ~2 s, không cộng helper/XPC/runtime của Xcode/Simulator; (2) CPU dao động ngắn hạn và làm tròn hiển thị; (3) MacPulse tự tiêu ~7% CPU do quét workload toàn bộ tiến trình mỗi 2 s trên Overview, nên hay chen gần đầu danh sách. Chưa sửa code; chờ chọn hướng (gộp tổng app hay chỉ giảm self-overhead + tie-break footprint/smoothing).

## 2026-12-22 · Build lại Release trên source hiện tại

- **Yêu cầu:** người dùng yêu cầu build lại một bản Release trên source code hiện tại (`HEAD=1122970`, working tree sạch). Đây là phạm vi mở rộng trực tiếp cho lượt này, tương tự lần build Release cục bộ trước; không notarize, không DMG, không phân phối.
- **Lệnh:** `xcodebuild build -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS' -configuration Release -derivedDataPath build/Release` (DerivedData mới, tương đương clean build) → `** BUILD SUCCEEDED **` (Xcode 27.2, 27B52; arm64-apple-macos26.0).
- **Sản phẩm:** `build/Release/Build/Products/Release/MacPulse.app` (5,0 MB, binary arm64 4,1 MB, SHA-256 `d0c7a4c4808b26a95640981a9eaa1713a1f0514e4a75e54a8cf15f708df3b59c`; bundle ID `local.macpulse.app`, version 1.0 (1), deployment target 26.0).
- **Kiểm tra gói:** `codesign --verify --deep --strict` hợp lệ (ad-hoc `Sign to Run Locally`, hardened runtime flags `adhoc,runtime`); `lipo -archs` = `arm64`; resource có `InterVariable.ttf`, `Inter-OFL.txt`, `AppIcon-1024.png`, `AppIcon.svg`. Log build không có cảnh báo biên dịch Swift; chỉ có cảnh báo bình thường của `appintentsmetadataprocessor` (không dùng AppIntents).
- **Chưa làm:** chưa mở app, chưa chạy unit test, chưa đo hiệu năng Release. Icon vẫn là resource thường, chưa gắn asset catalog/`CFBundleIconName` nên icon chính thức của bundle vẫn mặc định.

## 2026-12-21 · Build Release theo yêu cầu người dùng

- Lệnh: `xcodebuild build -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS' -configuration Release -derivedDataPath /private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-release` → `** BUILD SUCCEEDED **`. Sản phẩm: `…/macpulse-release/Build/Products/Release/MacPulse.app` (Mach-O arm64, 4,1 MB binary, bundle 5,0 MB, ký ad-hoc `Sign to Run Locally` + hardened runtime như cấu hình hiện có).
- Đây là build Release cục bộ theo yêu cầu trực tiếp của người dùng, mở rộng phạm vi M5 Debug-only trước đây cho riêng lượt này. Chưa notarize, chưa đóng DMG, chưa phân phối. Resource `AppIcon.svg`/`AppIcon-1024.png` được copy vào bundle dưới dạng resource thường; icon chính thức của app vẫn là icon mặc định cho tới khi gắn vào asset catalog.
- Chưa mở app và chưa đo hiệu năng trên bản Release này — ngân sách ở `PLANS.md` vẫn ở trạng thái “chưa đo”.

## 2026-12-21 · App icon + board Penpot

- **Icon trong repo:** `MacPulse/Resources/AppIcon.svg` (vector nguồn: squircle gradient `#232E42→#10141C`, pulse `#90B8FF` chuyển `#78E0BA`, hàng cột nhịp mờ) và `AppIcon-1024.png` (1024×1024 xuất bằng `sips`). Tạo ảnh bằng model AI không thực hiện được trong lượt này (số dư OpenCode trống) nên icon được vẽ bằng SVG trực tiếp.
- **Penpot:** Đã thêm board `App Icon` (560×640) tại (2860, 120) trên page `MacPulse · UI Review`, chứa icon dựng lại bằng shape đặc màu (Penpot không hiển thị gradient stroke của SVG nguồn). Đã export PNG board kiểm tra trực quan: pulse, đoạn mint và nhãn đúng hình. Board id: `f40c328d-d8ad-8044-8009-219a3a6c0676`.
- **Chưa làm:** Chưa gắn icon vào Xcode asset catalog (`Assets.xcassets`/`AppIcon.appiconset`) và chưa build kiểm chứng — cần lượt build riêng khi người dùng yêu cầu.

## 2026-12-21 · Đồng bộ tài liệu theo code latest (review `code-review`)

**Trạng thái:** Đã cập nhật tài liệu (chỉ Markdown, không sửa code trong lượt này) để khớp code ở working tree: Overview không còn section Top workloads ở mọi layout, Alerts/Settings đã dựng ở M4, M5 tối thiểu đã hoàn tất, M4b (saved sessions) chưa làm, hiệu năng chưa có số đo Release. Lượt review dùng skill `code-review` với fixed point `HEAD=df16c3b`, diff là working tree chưa commit (15 file, +416/−472). Chưa build/test lại trong lượt đồng bộ tài liệu này.

### Đã sửa

- `PLANS.md`: dòng trạng thái đầu file (M1–M4 + M5 tối thiểu đã có code; M4 là mốc tiếp theo → không còn đúng); §1 và checklist trải nghiệm ghi rõ không có Top workloads trên Overview, danh sách Running applications thay thế; hoà giải M5 Debug-only với ngân sách hiệu năng ở checklist Performance (chưa đo, cần duyệt riêng).
- `OPENCODE.md`: bỏ mô tả “gửi M1 để bắt đầu” và “Alerts/Settings thuộc M4 / chart thuộc M4” dạng tương lai; small/ultra-small và Overview wide/compact mô tả theo code hiện tại (Running applications, không Top workloads).
- `README.md`: bỏ “top workloads” khỏi Overview; thêm giới hạn đã biết về việc chưa đo ngân sách hiệu năng trên Release.
- `docs/DESIGN_SYSTEM.md`: bảng board/bố cục, mục Card và § Khác biệt đã biết viết lại nhất quán với `§ Top workloads` đã có (đã bỏ khỏi mọi layout; file/enum/test tương ứng đã xoá). Board Penpot vẫn vẽ Top workloads — đây là khác biệt có chủ ý, không phải chưa dựng.
- `OPENCODE_PROMPTS.md`: header ghi M1–M5 là lịch sử đã thực thi, các mô tả Top workloads trong prompt cũ đã bị thay thế.
- `PROGRESS.md`: entry này; gắn nhãn superseded cho các entry bị thay thế (xem dưới).

### Số test

Đếm tĩnh working tree hiện tại: **49 `@Test`** (AlertEngine 8, ForceQuitPolicy 5, ForceQuitService 7, FreshnessPolicy 3, ProcessCPUMath 6, SystemHistoryBuffer 4, SystemMemoryReader 3, WorkloadAggregator 4, WorkloadAttributor 5, WorkloadModels 4). Các số 48/51/52 test ở entry cũ là số tại thời điểm ghi (trước khi xoá 3 test `WorkloadRankingTests` và thêm `eventsAreCapped`); giữ nguyên như bằng chứng lịch sử, không sửa ngược.

### Chưa xử lý (ngoài phạm vi lượt này — chỉ tài liệu)

- Comment/preview còn nhắc Top workloads (`OverviewView.swift`, `WorkloadsPreviews.swift`, `M3PreviewFixtures.swift`) và accessibility label ở small/ultra-small chưa đọc CPU/footprint.
- Hiệu năng: chưa đo CPU/RSS trước–sau, chưa đối chiếu ngân sách `PLANS.md` (dưới 1% một core ở background idle, dưới 3% foreground, footprint dưới 100 MB trên bản Release).

### Bổ sung cùng ngày — sửa A2/A3 theo review

- **A2 (identity first-sight):** `WorkloadEngine.swift` — lượt đầu thấy identity (chưa có mốc `ri_proc_start_abstime` đã ghi nhận) nay kiểm tra BSD trực tiếp như cũ trước khi chấp nhận mẫu rusage và ghi mốc; các lượt sau vẫn so ticks đã ghi nhận để tránh thêm `proc_pidinfo`. Chặn PID reuse giữa `scan()` và đọc rusage ở lượt đầu.
- **A3 (stale flap):** `OverviewModel.swift` — thêm `workloadInterval` (nhịp quét thực: 10s tối thiểu ở Alerts/Settings) và `workloadStaleThreshold = 3 × workloadInterval`; `expireOverdueReadings` và `freshnessSleepDuration` dùng ngưỡng riêng này cho workloads thay vì ngưỡng nhịp chung 6s. Workloads không còn bị đánh dấu stale trong chu kỳ quét 10s ở Alerts/Settings.
- Kiểm tra: `swiftc -typecheck … -strict-concurrency=complete -D DEBUG` trên toàn bộ `MacPulse/**/*.swift` → sạch. Chưa build app, chưa chạy test, chưa chạy app trong lượt này (chỉ typecheck theo quy tắc chỉ build/run khi người dùng yêu cầu).

## 2026-12-21 · Đồng bộ UI + tài liệu theo Penpot design mới nhất

**Trạng thái:** Đã cập nhật code và tài liệu theo Penpot page `MacPulse · UI Review` (design chuẩn mới nhất, gồm màn siêu nhỏ 280 × 256). Typecheck source app và test source đều sạch. **Chưa build app, chưa chạy test, chưa mở app/Simulator, chưa kiểm tra preview bằng mắt** — người dùng tự test.

> **Lưu ý (superseded):** Các dòng trong mục “Chưa kiểm chứng / khác biệt cần lưu ý” của entry này nói Alerts/Settings chưa dựng và M2 chưa có RAM collector đã bị thay thế bởi entry M4 và entry RAM used phía dưới. Đọc trạng thái hiện tại ở entry “Đồng bộ tài liệu theo code latest” ở đầu file.

### Code đã cập nhật

- **Design tokens:** `OverviewPalette` dùng đúng hex Penpot (dark-first): canvas `#10141C`, sidebar/nav `#151A25`, card `#1A2130`, hàng inset `#111722`, border `#2C3749`, text `#F1F5FB`/`#ADBACB`, accent `#90B8FF`, accentSoft `#253B58`, live `#78E0BA`, warning `#F6CE88`, critical `#FF625B`, caution `#FFC04A`; light mode là bộ token suy ra cùng ngữ nghĩa. Bundle font Inter variable (`MacPulse/Resources/InterVariable.ttf`, license `Inter-OFL.txt`), đăng ký CoreText trong `OverviewDesign.swift`, helper `Font.macPulse(...)` thay toàn bộ `.font(.system(...))`; fallback system font nếu không đăng ký được.
- **Layout 4 kích thước:** `OverviewLayoutMode` có `wide` (≥920, board 1240 × 820), `compact` (560–919, board 680 × 704), `small` (340–559, board 380 × 560), `ultraSmall` (<340, board 280 × 256); mặc định 680 × 704, tối thiểu 280 × 256, sidebar 210 px. `OverviewView` dùng sidebar/thanh điều hướng cho wide/compact, chuyển sang `SmallOverviewView`/`UltraSmallOverviewView` cho small/ultra-small; `Open full view →` mở rộng cửa sổ về 680 × 704.
- **Overview:** heading `Overview` + subtitle tiếng Anh; thẻ `CPU busy` (giá trị accent, caption `<idle>% idle · <cores> logical cores`) và `Memory pressure` (`Normal`/`Warning`/`Critical`, caption `<RAM> RAM · <swap> swap`); `Top workloads` dạng bảng `Sorted by CPU` với cột `App / workload`/`Workload`, `CPU · one core`, `Footprint`, `Status` (wide); bảng ứng dụng GUI, trạng thái trống/warming/stale/unavailable, status pill và sidebar/footer chuyển sang tiếng Anh và token mới.
- **Small/Ultra-small:** dựng theo board — small giữ heading + context, 2 thẻ metric, top workloads 4 dòng, banner pressure khi warning/critical, footer freshness + `Open full view →`; ultra-small bỏ điều hướng/chart/bảng nhiều dòng, gộp CPU busy / Memory pressure hai cột có divider, 1 top workload card, banner pressure, footer freshness + `Open full view →`.
- **Workloads:** copy tiếng Anh (`Workloads`, `Inspect how much each application and its processes contribute.`), giữ card nhóm + cây tiến trình + coverage/confidence/reason theo M3, cập nhật màu card/row/viền theo design và footnote tiếng Anh.
- **Force Quit:** copy theo board: `Force quit <App>?`, `Unsaved changes in <App> may be lost.` + `This action applies to the selected <App> instance.`, nút `Cancel`/`Force Quit`, alert kết quả `OK`. Thông điệp policy/outcome/lỗi service và menu `Force Quit…` chuyển sang tiếng Anh.
- **Nhãn nội bộ:** `MetricUnavailableReason`, `MemoryPressure.rawValue`, `AttributionConfidence` label/detail, role/reason của `WorkloadAttributor`, source của `WorkloadAggregator`, preview fixtures và fallback tên app chuyển sang tiếng Anh; đã cập nhật expectation tương ứng trong test.
- **Preview:** thêm preview small 380 × 560 và ultra-small 280 × 256; đổi tên preview sang tiếng Anh/design.

### Tài liệu đã cập nhật

- Thêm `docs/DESIGN_SYSTEM.md`: nguồn Penpot, bảng board/kích thước, breakpoint 4 layout, token màu dark/light, typography Inter, thành phần UI, copy tiếng Anh, chuẩn Force Quit và các khác biệt đã biết giữa design và code.
- `OPENCODE.md`: thay link Figma cũ bằng Penpot page `MacPulse · UI Review`; mô tả UI theo token/bố cục mới (wide/compact/small/ultra-small, min 280 × 256, `Open full view →`); M4 ghi rõ màn Alerts và Settings.
- `PLANS.md`: cập nhật trạng thái (M1–M3 đã có code, M4 tiếp theo), thêm đoạn design/bố cục hiện hành, milestone M4 gồm Alerts/Settings theo Penpot, checklist trải nghiệm kiểm tra 4 layout + token/font.
- `OPENCODE_PROMPTS.md`: prompt M4 yêu cầu dựng Alerts/Settings theo board Penpot; prompt kiểm chứng yêu cầu kiểm tra 1240/680/380/280, palette/font Inter, copy tiếng Anh và `Open full view →`.
- `AGENTS.md`: ghi nhận Penpot `MacPulse · UI Review` + `docs/DESIGN_SYSTEM.md` là design chuẩn hiện tại; `Sample data`/`Demo badge` chỉ trong mockup; Alerts/Settings thuộc M4.
- `PROGRESS.md`: cập nhật mục bàn giao sang design chuẩn Penpot và thêm mục này.

### Kiểm tra đã chạy

- `swiftc -typecheck -sdk "$(xcrun --show-sdk-path --sdk macosx)" -target arm64-apple-macos26.0 -swift-version 6 -strict-concurrency=complete -D DEBUG $(find MacPulse -name '*.swift' | sort)` → exit 0, không output.
- Emit module testable tạm trong `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-test-typecheck/` rồi typecheck `MacPulseTests/*.swift` với `-I <tempdir> -F .../Developer/Library/Frameworks -plugin-path .../host/plugins/testing -D DEBUG` → exit 0, không output.
- Chưa chạy `xcodebuild build`, `xcodebuild test`, app, Simulator hoặc kiểm tra preview trực quan.

### Chưa kiểm chứng / khác biệt cần lưu ý

- Cần kiểm tra thực tế khi build: resource `InterVariable.ttf` được copy vào app bundle và CoreText đăng ký thành công; fallback system font nếu không.
- Cần kiểm tra trực quan 4 layout ở 1240 × 820, 680 × 704, 380 × 560, 280 × 256; resize, cửa sổ tối thiểu 280 × 256 và nút `Open full view →`.
- Design wide gộp app và workload vào một bảng `Top workloads` (Xcode, iOS Simulator, Chrome, MacPulse) kèm icon và menu `•••`; code vẫn giữ bảng Top workloads cho nhóm dev và bảng ứng dụng GUI riêng do chưa có grouping helper của app thường. Design cũng có chart `Last 5 min`, fan speed, alert banner (`See Alerts`) — thuộc M4/P2. Màn Alerts/Settings chưa dựng (M4).
- Design Workloads dùng bảng phẳng `Processes in Xcode` + `Shared processes` + chart CPU share; code giữ card nhóm/cây/coverage/confidence theo M3 (chart thuộc M4).
- Thẻ Memory pressure hiển thị `<RAM> RAM · <swap> swap` thay vì `28.4 of 32 GiB` trong mockup vì M2 chưa có collector RAM đã dùng; không điền số giả.
- Window chrome trong board là khung mockup; app dùng title bar chuẩn macOS. Pill `Sample data`/`Demo badge` không xuất hiện trong app thật.

## 2026-12-21 · Bổ sung số liệu RAM đã dùng cho mọi tab thống kê RAM

**Trạng thái:** Đã fix theo yêu cầu: mọi vị trí trước đây chỉ hiển thị tổng RAM hoặc ghi chú chưa có dữ liệu giờ hiển thị **RAM đã dùng** bằng số. Build Debug thành công, toàn bộ test pass.

- **Collector:** `SystemMemoryReader.usedBytes()` đọc `host_statistics64(HOST_VM_INFO64)` (`vm_statistics64_data_t`), tính theo công thức Activity Monitor: App Memory (`active + inactive + speculative − purgeable`, bão hoà ở 0) + Wired + Compressor. Nguồn ghi `Mach host_statistics64 · HOST_VM_INFO64`; lỗi quyền/đọc trả trạng thái unavailable riêng, không điền 0.
- **Hiển thị:** thẻ Memory pressure ở wide/compact ghi `<used> of <total> · <swap> swap` (ví dụ `28.4 of 32 GiB` trong mockup); small ghi tương tự; ultra-small ghi `<used> of <total>`. Chart `System activity` và chart quanh đợt ở Alerts vẽ thêm đường **RAM used** (xanh lá, % của RAM vật lý) cạnh CPU busy, đứt đoạn theo segment như CPU. History lưu thêm `memoryUsedBytes`.
- **Kiểm chứng:** probe trực tiếp `host_statistics64` trên máy này cho ~30,7 GiB, khớp `PhysMem: 31G used` của `top` tại thời điểm đo. Thêm `SystemMemoryReaderTests` (3 test công thức/bão hoà/page size 0). Typecheck app+test sạch; `xcodebuild build` Debug **BUILD SUCCEEDED**; `xcodebuild test` **TEST SUCCEEDED** (51 test).
- **Bỏ đường RAM used trên chart (phản hồi chạy thật):** đường RAM used ~94% nằm sát đỉnh trục 0–100% gây nhiễu và legend tự động `CPU busy 0 / RAM used 0` thừa ở góc dưới — đã bỏ hẳn đường RAM used khỏi `SystemActivityChart` (Overview + Alerts), ẩn `chartLegend`, bỏ ghi chú phần trăm; số RAM used vẫn hiển thị ở thẻ Memory pressure. Build Debug **BUILD SUCCEEDED**, test **TEST SUCCEEDED**.
- **Fix chart + Live trùng (phản hồi chạy thật):** hai đường CPU/RAM bị nối thành một series tạo đường chéo sai — đã tách series riêng cho từng đoạn/metric trong `SystemActivityChart` (kèm `chartForegroundStyleScale` và miền trục X cố định theo dữ liệu). Bỏ pill `Live` ở hàng tiêu đề Overview khi compact (đã có trên thanh điều hướng ngang); wide giữ nguyên. Build Debug **BUILD SUCCEEDED**, test **TEST SUCCEEDED**.
- **Penpot (RAM-only):** đã rà soát page `MacPulse · UI Review` qua MCP — mọi board liên quan (Overview 1240, compact 680, small 380, ultra-small 280, Alerts) đều đã hiển thị RAM used mẫu dạng `28.4 of 32 GiB` và legend chart `RAM used (green)`. Chỉ sửa một chỗ không nhất quán với app: caption board Small screen `28.4 of 32 GiB · 0 swap` → `28.4 of 32 GiB · 0 MiB swap`; đã export PNG kiểm tra không tràn card/board.

## 2026-12-21 · Bỏ Top workloads khỏi Overview wide/compact, ưu tiên Running applications

**Trạng thái:** Theo phản hồi chạy thật — section ứng dụng chỉ còn thấy ~2 dòng vì bị Top workloads + chart chèn ở trên. Đã bỏ `TopWorkloadsSection` khỏi `OverviewContentView` (wide/compact); Running applications giờ chiếm trọn chiều cao còn lại với đầy đủ trạng thái từng dòng (số liệu tươi/thiếu/stale, tooltip nguồn). Tab Workloads giữ nguyên chi tiết nhóm/cây tiến trình. Theo phản hồi tiếp theo, đã bỏ Top workload ở **mọi** layout: xoá card/danh sách top workload khỏi small và ultra-small, xoá hẳn `TopWorkloadsSection.swift`, enum `WorkloadRanking` và `WorkloadRankingTests`. Ở small/ultra-small, phần vừa bỏ được thay bằng danh sách **Running applications** quen thuộc (icon, tên/PID, CPU, footprint; sắp xếp mặc định theo CPU; vẫn có Force Quit qua context menu/accessibility như bản thường) — ultra-small cuộn dọc trong không gian còn lại. Build Debug **BUILD SUCCEEDED**, test **TEST SUCCEEDED**.

## 2026-12-21 · Ultra-small co giãn theo chiều cao cửa sổ

**Trạng thái:** Đã sửa theo phản hồi chạy thật: ultra-small hiện 1 top workload ở chiều cao thiết kế 256, kéo cửa sổ cao lên hiện thêm từng dòng (mỗi dòng 40pt + cách 6pt, tối đa 6 nhóm), nhãn đổi `Top workloads` khi hơn 1 dòng. Build Debug **BUILD SUCCEEDED**, test **TEST SUCCEEDED**.

> **Lưu ý (superseded):** Hành vi “top workload co giãn theo chiều cao” này đã bị thay thế hoàn toàn bởi entry “Bỏ Top workloads khỏi Overview…” phía trên (xoá top workload ở mọi layout, thay bằng Running applications). Không áp dụng cho code hiện tại.

## 2026-12-21 · Hiệu năng P1 — icon cache, giới hạn đợt, nhịp workload theo màn hình

**Trạng thái:** Đã triển khai các mục P1 khả thi. Build Debug **BUILD SUCCEEDED**, toàn bộ test **TEST SUCCEEDED** (52 test, thêm 1 test giới hạn đợt).

- **Icon:** catalog render icon 48px thay vì 96px; `AppIconView` dùng `DecodedIconCache` (tối đa 128 ảnh, khoá theo bundle ID/PID) nên không decode PNG mỗi lần render.
- **Giới hạn đợt:** `AlertEngine` giữ tối đa 100 đợt gần nhất, chỉ loại đợt đã đóng.
- **Fix lỗi thật phát hiện khi viết test:** mẫu hồi phục đóng đợt xong có thể kích hoạt ngay một đợt mới trong cùng nhịp vì trung bình cửa sổ chưa kịp hạ — đã đổi thứ tự trong `AlertEngine.evaluateCPU`: đánh giá kích hoạt trước, đóng đợt khi hồi phục sau. Test `eventsAreCapped` (105 chu kỳ) bao quát cả lỗi này.
- **Freshness monitor:** ngủ tới mốc hết hạn gần nhất (kẹp 0,25–5 giây) thay vì polling mỗi giây.
- **Nhịp workload theo màn hình:** ở Alerts/Settings, workload scan giãn xuống tối thiểu 10 giây (vẫn < gap CPU 15 giây); quay về Overview/Workloads khởi động lại vòng mẫu ngay qua `section.didSet`.
- **Identity re-check:** `WorkloadEngine` xác minh cùng instance bằng `ri_proc_start_abstime` đã ghi nhận từ rusage các lượt trước thay cho một lần `proc_pidinfo` mỗi tiến trình; nhánh lỗi rusage và trường hợp rusage thiếu start ticks vẫn dùng kiểm tra BSD.
- **Chưa làm:** gộp publish giữa các loop (sẽ làm chậm số liệu hệ thống khi quét tiến trình chậm — giữ tách loop như hiện tại); bản Release để đo thật (cần người dùng duyệt lệch quyết định M5 Debug-only).

## 2026-12-21 · Hiệu năng P0 — giảm syscall lặp và nhịp quét nền

**Trạng thái:** Đã triển khai gói P0 sau review hiệu năng. Build Debug **BUILD SUCCEEDED**, toàn bộ test **TEST SUCCEEDED** (51 test). Chưa đo số CPU/RSS trước–sau trên app đang chạy.

> **Lưu ý thứ tự/superseded:** Entry này viết trước entry “Hiệu năng P1” phía trên trong cùng ngày. Danh sách “Review còn lại (chưa làm)” ở cuối entry này (cache icon, icon 48px, cap ~100 đợt alert, freshness ngủ tới mốc, nhịp workload ở Alerts/Settings, identity re-check) đã được entry P1 phía trên xử lý, trừ mục “gộp publish giữa các loop” và đo Release vẫn chưa làm. Đây là nhật ký theo thời gian ngược (mới trước), không phải hai trạng thái cùng tồn tại.

- **Force Quit eligibility:** tính một lần mỗi lần publish trong `OverviewModel.refreshForceQuitEligibility` (lưu `forceQuitEligibleIDs`); `AppListSection` chỉ đọc set, không còn gọi `eligibility(for:)` (tạo `NSRunningApplication` + 2 syscall) trong body của từng dòng. `confirm` vẫn xác minh lại như cũ.
- **`ProcessTreeReader`:** tái sử dụng một buffer `pidpath` 4 KB cho toàn bộ lượt quét (trước đây cấp phát mỗi PID); bỏ qua `proc_pidpath` cho tiến trình của user khác và zombie (attribution không dùng tới).
- **Catalog dùng chung:** `refreshApps` và `refreshWorkloads` dùng chung `catalogEntries()` có cache theo nhịp (`< refreshInterval`), bớt một lần duyệt `NSWorkspace` mỗi nhịp.
- **Nhịp nền:** `scenePhase` qua `MacPulseApp` → `OverviewModel.setBackgrounded`: cửa sổ không active (thu nhỏ/background) thì giãn nhịp tối thiểu lên 10 giây (`effectiveInterval`, áp dụng cho cả wait tick và ngưỡng stale); trở lại foreground khởi động lại vòng mẫu ngay.
- **Review còn lại (chưa làm):**
  - P1: cache `NSImage` đã decode cho icon thay vì `NSImage(data:)` trong body (`AppListSection.swift`); giảm icon render 96px → 48px; cắt `alertEvents` còn ~100 đợt gần nhất; gộp publish snapshot/history/alerts mỗi nhịp; freshness monitor ngủ tới mốc hết hạn thay vì polling 1 giây.
  - P1 tuỳ chọn: giảm nhịp workload scan khi đang ở Alerts/Settings (contributor khi kích hoạt sẽ cũ hơn); thay identity re-check trong `WorkloadEngine` bằng `ri_proc_start_abstime` đã đọc.
  - P2: dùng bản Release cho máy thật (Debug nặng hơn đáng kể) — mâu thuẫn với quyết định M5 chỉ build Debug, cần người dùng duyệt lại nếu muốn.
  - Sàn bộ nhớ: app SwiftUI/AppKit thường khoảng 40–90 MB RSS; các cache hiện tại (icon PNG, history ≤300 điểm) không phải phần đáng kể.

## 2026-12-21 · M5 tối thiểu — Build Debug thành app + README

**Trạng thái:** Hoàn tất theo phạm vi đã chốt lại của người dùng: **chỉ build Debug thành app**, không build Release, không profile/notarize/DMG. Đã build thành công, toàn bộ unit test pass. Chưa mở app để kiểm tra trực quan 4 layout (người dùng tự kiểm tra khi cần).

### Đã làm

- Cập nhật prompt M5 trong `OPENCODE_PROMPTS.md` thành bản "Beta tối thiểu: build thành app" (cho phép build Debug bằng `xcodebuild`; cấm Release/profile/notarize/DMG/Developer ID/chốt license). Đồng bộ dòng M5 trong `PLANS.md` và `OPENCODE.md`.
- Thêm `README.md` tiếng Anh: tính năng M1–M4, yêu cầu macOS 26+/Apple Silicon-first, lệnh build Debug và test, privacy/permissions, giới hạn đã biết (chưa có RAM-used series, saved sessions là M4b, fan speed P2), credit Inter OFL, license ghi rõ "chưa chốt bởi maintainer" (không tự chọn).

### Bằng chứng

- `xcodebuild build -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS' -configuration Debug -derivedDataPath <temp>` → `** BUILD SUCCEEDED **`; sản phẩm: `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-m5-yHDzjh/Build/Products/Debug/MacPulse.app` (bundle ID `local.macpulse.app`, ad-hoc ký cục bộ như cấu hình hiện có).
- `xcodebuild test ... -configuration Debug` (cùng DerivedData) → `** TEST SUCCEEDED **`, 48 test trong 10 suite đều pass, gồm replay test M4 mới.
- Kiểm tra tĩnh privacy: history/alert chỉ giữ số liệu tổng hợp và tên nhóm đã phân loại; không có argv/env/cwd/path thô/prompt/credential trong payload mới. Không thêm `PrivacyInfo.xcprivacy` vì chưa phân phối.

### Chưa làm / cần kiểm chứng

- Chưa mở app kiểm tra trực quan 4 layout, font Inter trong bundle, banner/chart/alert thật trên tải kéo dài. Chưa đo hiệu năng (theo yêu cầu không build Release/profile).
- Tên thương hiệu và license (MIT là đề xuất) chưa được người dùng duyệt; Developer ID/notarization/DMG chưa làm.
- Máy/OS đã thử: M1 Pro 32 GiB, macOS 27.3, Xcode 27.2. Chưa xác minh OS/máy khác.

## 2026-12-21 · M4 — History trong RAM, alert engine, màn Alerts/Settings

**Trạng thái:** Đã triển khai xong code M4 (trừ saved sessions trên đĩa, tách sang M4b theo mặc định đã đề xuất ở lượt trước và được áp dụng khi người dùng ra lệnh thực thi). Typecheck sạch, build Debug thành công, replay test pass. Chưa kiểm tra trực quan bằng mắt.

### Giả định đã áp dụng

- Saved sessions (GRDB/SQLite) tách thành **M4b**; M4 chỉ làm history trong RAM. Không thêm dependency.
- Không có màn History riêng: chart 60s/5m nằm ở Overview và Alerts theo Penpot.
- Không có alert theo từng app (giữ mặc định tắt như PLANS). Chỉ thu thập khi app đang mở; thông báo macOS mặc định Off, opt-in trong Settings.
- Dòng fan speed trong Settings board thuộc P2: chỉ có ghi chú data availability, không hiển thị hàng fan.

### Phạm vi đã làm

- **Domain/settings:** `AlertModels.swift` gồm `AlertKind` (CPU/memory), `AlertLevel` (dashboard/critical), `AlertEvent`/`AlertContributor`, `AlertSettings` (ngưỡng POC: CPU dashboard idle ≤20%/90s, CPU critical idle ≤10%/120s; RAM dashboard warning+ 60s, RAM critical 60s; rearm 30s, cooldown 300s, gap tối đa 15s), `MonitorSettings` (sampling interval, history window, toggles, macOS notifications) lưu cục bộ bằng UserDefaults JSON.
- **History:** `SystemHistoryBuffer` ring buffer theo `ContinuousClock`, cửa sổ 60s/300s, tối đa 300 điểm/series, chỉ lưu system series + tối đa 6 workload points đã phân loại; gap/sleep/mất mẫu tạo `segment` mới để chart đứt đoạn; giá trị thiếu giữ `nil`, không điền 0. Mặc định không ghi đĩa.
- **Alert engine:** `AlertEngine` thuần, replay được bằng fixture: trung bình idle có trọng số thời gian trên cửa sổ liên tục (gap/mẫu thiếu làm hỏng cửa sổ), theo dõi warning/critical liên tục cho RAM, đóng đợt khi hồi phục liên tục 30 giây (CPU idle >25% hoặc pressure normal), cooldown 5 phút cùng loại/mức, contributor ghi tại thời điểm kích hoạt (top 3 theo CPU cho CPU alert, theo footprint cho RAM alert, kèm thay đổi footprint so với mẫu ~60 giây trước nếu có). Alert không bao giờ gọi Force Quit.
- **Model:** `OverviewModel` ghi mẫu vào buffer và đánh giá alert mỗi nhịp system; đổi sampling interval áp dụng từ nhịp kế; sleep làm đóng đợt và đứt đoạn; mất mẫu hệ thống (stale) làm hỏng cửa sổ cảnh báo; đợt critical gửi thông báo macOS chỉ khi người dùng bật trong Settings (xin quyền tại thời điểm bật).
- **UI:** thêm mục điều hướng **Alerts/Settings** (sidebar/compact). Overview thêm `SystemActivityChart` (Swift Charts, đường CPU busy đứt đoạn theo segment, ghi rõ RAM used chưa có collector) và `ActiveAlertBanner` bấm để mở Alerts. Màn **Alerts**: đợt mới nhất, chart quanh đợt (60 giây trước tới hết đợt), bảng contributors, notification threshold, danh sách đợt gần đây và trạng thái trống. Màn **Settings**: sampling interval (1/2/5/10s), history window (1/5 phút), toggle từng rule kèm ngưỡng hiện tại, macOS notifications opt-in, ghi chú data availability; hàng `Saved sessions: Off` là thông tin (M4b), không phải nút bấm.
- **Fixtures/previews:** `M4PreviewFixtures` tạo history/đợt bằng engine thật trên chuỗi mô phỏng; thêm preview Alerts/Settings/chart ở wide/compact.
- **Tests:** thêm `AlertEngineTests` (7) và `SystemHistoryBufferTests` (4): CPU dashboard/critical đúng mốc, spike ngắn không kích hoạt, gap/mẫu thiếu reset, hồi phục + cooldown, RAM warning/critical, tắt rule, contributors; cắt cửa sổ/giới hạn điểm, đứt đoạn, nil giữ nguyên.

### Kiểm tra đã chạy

- Typecheck app và test source (kèm emit module testable) → sạch, không warning.
- `xcodebuild build` Debug → `** BUILD SUCCEEDED **` (xem mục M5).
- `xcodebuild test` Debug → `** TEST SUCCEEDED **`, 48/48 test pass. Lần chạy đầu có 3 test fail do helper test lấy `clock.now` mỗi lần gọi làm trôi mốc; đã cố định base instant trong test và chạy lại pass (không đổi logic engine).

### Chưa kiểm chứng / lệch design đã biết

- Chưa xem trực quan Alerts/Settings/banner/chart; chưa chạy tải thật kéo dài đủ ngưỡng trên máy. Replay test chỉ xác minh quy tắc trên chuỗi giả lập.
- Chart RAM used (xanh lá trong board) chưa vẽ vì chưa có collector RAM đã dùng đã xác minh; card Memory pressure hiển thị `<RAM> RAM · <swap> swap` thay vì `28.4 of 32 GiB` của mockup.
- Chart `Xcode CPU share · Last 5 min` trên Workloads chưa dựng; fan speed thuộc P2. Saved sessions/GRDB là M4b (cần duyệt dependency).

## 2026-12-21 · M3 — Workload grouping/process tree + Force Quit thủ công

**Trạng thái:** Đã viết xong code M3 và các sửa lỗi từ lượt review trước (freshness theo thời điểm hoàn tất, CPU math dùng chung, bundle path cho app metadata). Đã thêm test target `MacPulseTests` và 8 tệp test. Kiểm tra tĩnh đạt: typecheck source app và test source đều sạch, lint project/scheme hợp lệ, `xcodebuild -list` thấy đủ target/scheme. **Chưa build app, chưa chạy test, chưa mở app/Simulator, chưa kiểm tra preview bằng mắt** — người dùng tự test theo yêu cầu.

### Phạm vi đã làm

- **Domain:** `ProcessIdentity` (PID + start time µs), `WorkloadFamily` (Xcode, Simulator, VS Code, Codex CLI), `WorkloadGroupID` (+ `.shared`, `.unattributed`), `AttributionConfidence`, `WorkloadCoverage`, `WorkloadProcess`/`WorkloadUsage`/`WorkloadSnapshot`. Snapshot luôn đủ 6 nhóm theo thứ tự; nhóm rỗng có trạng thái `notCollected` và `capturedAt == nil`; `markingStale()` giữ giá trị/timestamp gốc.
- **Collectors:** `ProcessTreeReader` đọc metadata BSD tối thiểu (PID, PPID, start time, uid, cờ zombie/system, tên executable; đường dẫn chỉ transient để phân nhóm) và helper `identity(pid:)`. `ProcessUsageReader` dùng `RUSAGE_INFO_V0` + `ri_proc_start_abstime`; `RunningApplicationCatalog`/`RunningAppMetadata` bổ sung `bundlePath` transient, không đưa vào snapshot/log.
- **Attribution:** `WorkloadAttributor` là luật thuần, test được bằng fixture: root trực tiếp theo bundle ID/executable (`exact`); con kế thừa family qua ancestry hợp lệ (`inferred`, kiểm tra parent còn sống, khác identity, sinh trước/cùng lúc child); Simulator gán ở mức tool (`inferred`) cho CoreSimulator/Simulator.app/runtime; daemon toolchain, LSP, MCP không rõ chủ → `.shared`; runtime chung không thuộc app GUI/bundle nào và không có shell ancestor sở hữu → `.unattributed`; shell/Terminal chỉ là ngữ cảnh, không phải thành viên; helper của app GUI khác không đổ vào Unattributed; nhãn hiển thị được sanitize (một dòng, bỏ control char, giới hạn độ dài).
- **Aggregator:** `WorkloadAggregator.build` nhận dictionary theo `ProcessIdentity`, mỗi tiến trình đúng một nhóm; dựng cây tiền thứ tự root→con, tính lại depth, bỏ parentID mồ côi/khác nhóm/tự tham chiếu/vòng lặp; coverage riêng CPU/footprint; tổng CPU `available` khi đủ coverage, `estimated` khi thiếu; footprint luôn `estimated`; nguồn ghi rõ số tiến trình được cộng trên tổng.
- **Engine/sampling:** `ProcessCPUMath` dùng chung cho `OverviewEngine` và `WorkloadEngine` (Mach timebase, `ContinuousClock`, gap tối đa 15 giây, counter giảm → nil, 0 tick hợp lệ = 0%). `WorkloadEngine` quét metadata → gắn bundle app GUI → phân nhóm → chỉ đọc rusage cho tiến trình đã phân nhóm → xác minh lại identity sau khi đọc; loại observation đã thoát/đổi instance khi đọc lỗi. Baseline CPU giữ theo `ProcessIdentity` nên PID reuse không kế thừa delta cũ.
- **Freshness (sửa lỗi review):** `FreshnessPolicy` dùng mốc thời điểm **hoàn tất** lượt đọc (`ContinuousClock.Instant`) cho system/apps/workloads; sửa lỗi lượt quét chậm > 3 nhịp vừa publish đã bị đánh dấu stale. `OverviewModel` chạy 3 vòng refresh độc lập + monitor freshness, mỗi vòng publish snapshot giữ nguyên phần còn lại; discard dòng app đã thoát trong lúc đọc.
- **Force Quit:** `ForceQuitService` chỉ mở từ menu ngữ cảnh của một dòng app GUI (qua `ForceQuitApplicationHandle`); policy từ chối: đã thoát, `pid <= 1`/cờ system, chính MacPulse (PID hoặc bundle ID), không phải GUI thường, khác user, app trong `/System/`, thiếu start time. `com.apple.*` không bị chặn chung. `confirm` xác minh lại danh tính (start time + bundle ID + executable), kiểm tra policy, kiểm tra instance gốc còn sống ngay trước khi gửi `forceTerminate()`, rồi poll đến khi instance tắt hoặc hết timeout (mặc định 3 giây, poll 50 ms); không gửi lệnh nếu policy từ chối hoặc instance đã thoát/đổi; báo `.terminated`/`.alreadyExited`/`.identityMismatch`/`.refused(lý do)`. Không có đường nào gọi từ cảnh báo hay cho tiến trình con/nhóm.
- **UI:** `ForceQuitDialog` (alert xác nhận nêu tên app + cảnh báo thay đổi chưa lưu; nút `Cancel`/`Force Quit`; alert kết quả `OK`; `AppListSection` chờ 250 ms cho alert xác nhận đóng hẳn trước khi mở kết quả). Màn `Workloads` (`WorkloadsContentView`, `WorkloadsComponents`, `WorkloadsPreviews`), `TopWorkloadsSection` trên Overview, `AppSection`/navigation, fixtures DEBUG `M3PreviewFixtures` (Force Quit service/handle giả trong bộ nhớ, không đụng tiến trình thật).
- Không thêm dependency, không đổi App Sandbox/Hardened Runtime/signing, không dùng API đặc quyền; không thêm history/alerts/M4.

### Test target

- Đã thêm target `MacPulseTests` (synchronized root group `MacPulseTests/`, product `MacPulseTests.xctest`, Debug/Release, `TEST_HOST`/`BUNDLE_LOADER`/`ENABLE_TESTING_SEARCH_PATHS`) vào `MacPulse.xcodeproj/project.pbxproj` và `TestableReference` vào scheme `MacPulse`.
- Tệp test: `ProcessCPUMathTests.swift`, `FreshnessPolicyTests.swift`, `WorkloadAttributorTests.swift`, `WorkloadAggregatorTests.swift`, `WorkloadModelsTests.swift`, `WorkloadRankingTests.swift`, `ForceQuitPolicyTests.swift`, `ForceQuitServiceTests.swift`.
- Đã rà tĩnh test expectation so với implementation; sửa fixture số liệu trong `ProcessCPUMathTests` (chia delta 24.000.000 ticks thành user 20.000.000 + system 4.000.000) để assertion 100%/200% khớp công thức. Các chỗ phụ thuộc thứ tự dictionary đã kiểm tra là ổn định nhờ sort theo `isRoot`/role/name/pid trước khi lấy reason/aggregate.

### Kiểm tra đã chạy

- `swiftc -typecheck -sdk "$(xcrun --show-sdk-path --sdk macosx)" -target arm64-apple-macos26.0 -swift-version 6 -strict-concurrency=complete -D DEBUG $(find MacPulse -name '*.swift' | sort)` → exit 0.
- Emit module testable tạm trong `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-test-typecheck/` (`-emit-module -parse-as-library -enable-testing ... -module-name MacPulse`), rồi typecheck `MacPulseTests/*.swift` với `-I <tempdir> -F .../Developer/Library/Frameworks -plugin-path .../host/plugins/testing -D DEBUG` → exit 0, không output.
- `plutil -lint MacPulse.xcodeproj/project.pbxproj` → OK; `xmllint --noout MacPulse.xcodeproj/xcshareddata/xcschemes/MacPulse.xcscheme` → OK.
- `xcodebuild -list -project MacPulse.xcodeproj` → targets `MacPulse`, `MacPulseTests`; scheme `MacPulse`.

### Chưa chạy / cần kiểm chứng thực tế

- `xcodebuild build`, `xcodebuild test`, mở app, chạy Simulator, kiểm tra preview trực quan (rộng/compact, cây mở sẵn, trạng thái thiếu quyền/stale) — chưa thực hiện.
- Coverage thực của cây tiến trình Xcode, Simulator, VS Code, Codex CLI trên macOS 27.3 (đặc biệt `sourcekit-lsp`/`lldb` bị reparent, tên tiến trình CoreSimulator, Electron/Code Helper thực tế).
- Luồng Force Quit thật chỉ nên thử với một app fixture tự viết (theo `AGENTS.md`), kiểm tra tên app/cảnh báo mất dữ liệu, báo từ chối của macOS, kết quả sau khi thoát, và việc không kích hoạt từ cảnh báo.

### Giả định và ghi chú tài liệu

- Test target dùng app `MacPulse` làm test host; chạy qua `xcodebuild test -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS'`.
- Mốc freshness là thời điểm hoàn tất đọc; ngưỡng stale = 3 × refresh interval (mặc định 6 giây).
- Sửa ghi chú lệch tài liệu M1: cửa sổ mặc định thực tế là **680 × 704** (không phải 1240 × 820 như mục M1 ghi); tệp collector hiện tại là `ProcessUsageReader.swift` (không phải `ProcessFootprintReader.swift` như danh sách M1 ghi).

## 2026-12-21 · Bổ sung màn hình siêu nhỏ vào Penpot design

**Trạng thái:** Đã thêm board `Overview · Ultra-small (280 × 256)` vào page `MacPulse · UI Review` của file Penpot đang mở; không sửa code app, không build/chạy.

- Vị trí x=-940, y=120 (bên trái bản Compact 680 px, cách 40 px). Chỉ giữ các ý chính: CPU busy 46% (kèm 54% idle · 10 cores), memory pressure Warning (kèm 28.4 of 32 GiB), top workload Xcode 142% CPU · 6.2 GiB, một dòng cảnh báo `Memory pressure elevated · 1m 18s` và footer cập nhật 2s trước + link `Open full view →`.
- Lược bỏ so với bản 380 px: thanh điều hướng, fan speed, biểu đồ, bảng nhiều dòng, nút dạng pill; thẻ CPU/Memory gộp thành hai cột cạnh nhau có divider; dùng lại palette, Inter và pill `Sample data`.
- Đã export PNG kiểm tra: không tràn khỏi board, không chồng lấn board khác. Lưu ý z-order trong Penpot: pill `Sample data` tạo sau nhãn nên che mất chữ; đã đưa nhãn lên trên.

## 2026-12-21 · Bổ sung màn hình nhỏ vào Penpot design

**Trạng thái:** Đã thêm một board mới vào page `MacPulse · UI Review` của file Penpot đang mở; không sửa code app, không build/chạy.

- Board `Overview · Small screen (380 × 560)` đặt tại x=-620, y=888 (dưới bản Compact 680 px). Chỉ giữ thông tin cần thiết: CPU busy, memory pressure, cảnh báo memory pressure, top 4 workload theo CPU (tên, CPU, footprint) và thời điểm cập nhật; bỏ sidebar, fan speed, biểu đồ và bảng đầy đủ.
- Dùng lại palette và typography hiện có (Inter; nền #10141C, title bar #151A25, card #1A2130, viền #2C3749, chữ chính #F1F5FB, phụ #ADBACB, nhấn xanh #90B8FF, cảnh báo #F6CE88, tốt #78E0BA). Có nút `Open full view →` và pill `Sample data` theo mẫu các màn hiện có.
- Đã kiểm tra bằng export PNG của Penpot: không có phần tử tràn khỏi board, không chồng lấn board khác, không có text bị cắt.

## 2026-12-21 · Rà trạng thái source (không build)

**Trạng thái:** M2 đã xong phần code theo phạm vi đã chốt; M3–M5 chưa bắt đầu. Lượt này chỉ đọc source và tài liệu, không sửa code, không build/run.

- Đã có: app shell một cửa sổ, Overview rộng/compact, CPU toàn máy, CPU/footprint theo app GUI, pressure/swap, search/sort/selection, trạng thái warming-up/stale/permission, preview fixture DEBUG.
- Bằng chứng build: PROGRESS ghi build Debug arm64 thành công; artifact `/tmp/macpulse-m2-verify/Build/Products/Debug/MacPulse.app` còn tồn tại (`local.macpulse.app`, deployment target 26.0). Chưa build lại trong lượt này.
- Chưa có: M3 workload grouping/process tree/Force Quit; M4 history/cảnh báo/saved session; M5 release/perf/packaging; test target; README/license; commit Git (repo chưa có commit).
- Điểm cần xử lý: `OverviewModel.refreshApps` đặt `appsCapturedAt` bằng thời điểm bắt đầu quét rồi gọi `expireOverdueReadings()` ngay sau khi publish; nếu một lượt quét kéo dài quá 3 nhịp (6 giây), kết quả vừa publish bị đánh dấu stale ngay. Cần đo lại khi quét chậm và sửa mốc freshness theo thời điểm hoàn tất.
- Tài liệu lệch code: PROGRESS M1 ghi cửa sổ mặc định 1240×820, code dùng 680×704 (`OverviewLayout.swift`); danh sách file M1 còn nhắc `ProcessFootprintReader.swift`, hiện là `ProcessUsageReader.swift`.

## 2026-12-21 · M2 — Đã triển khai xong

**Trạng thái:** Hoàn tất code theo phạm vi M2 đã chốt cho Overview. Đã rà source, điểm nối AppKit/SwiftUI và khai báo Darwin cần dùng trong SDK cục bộ. Đã build Debug arm64 thành công sau khi bỏ phần nhánh layout cũ còn sót trong `OverviewView.swift`. Người dùng sẽ tự kiểm chứng runtime. Chưa mở app hay chạy test.

### Phạm vi đã làm

- CPU từng app và footprint lấy từ cùng một bản ghi `RUSAGE_INFO_V0` của tiến trình chính. Dùng PID + `ri_proc_start_abstime` theo Mach ticks cho danh tính, thay cho cặp lời gọi BSD info và rusage ở M1. Tính CPU bằng delta user/system đã quy đổi Mach timebase chia elapsed monotonic. Một logical core bận hoàn toàn tương đương 100%, có thể vượt 100% khi chạy nhiều luồng. Baseline được lấy lại sau sleep/wake, mất mẫu, đổi instance, counter giảm hoặc gap quá 15 giây.
- System sampler và lượt quét app chạy trên hai actor riêng và hợp nhất vào một Overview snapshot. Nhịp mặc định 2 giây, bỏ qua tick khi lượt trước kéo dài. Hai phần có timestamp riêng. Giá trị quá ba nhịp (mặc định 6 giây) chuyển sang trạng thái số liệu cũ và giữ timestamp gốc. Khi wake, vòng lấy mẫu bắt đầu lại, với baseline CPU mới.
- Thẻ Bộ nhớ hiển thị RAM vật lý, memory pressure và swap đã dùng. M2 dùng hai nguồn `sysctl` đã quan sát ở POC trên M1 Pro, macOS 27.3 là `kern.memorystatus_vm_pressure_level` và `vm.swapusage`. Nguồn thiếu, bị từ chối hoặc trả dữ liệu không hợp lệ có nhãn riêng. Khả năng đọc pressure từ app trên macOS đích vẫn cần kiểm chứng.
- Overview tìm theo tên, định danh app hoặc PID, sắp xếp giảm dần theo CPU/footprint, xếp số liệu cũ và thiếu xuống cuối. Selection gắn với instance và không phụ thuộc bộ lọc. Giữ điều khiển bảng khi đổi layout rộng/compact. Hai layout và dữ liệu mẫu vẫn dùng chung đường hiển thị.
- Đơn vị CPU dựa trên từng logical core ở bảng và toàn máy ở thẻ CPU. Tooltip hiển thị đơn vị, nguồn và timestamp theo metric. Preview DEBUG có ví dụ CPU trên 100%, pressure, swap và các trạng thái chưa có dữ liệu.
- Phạm vi chốt cho lượt này là Overview và sampler. Inspector và Settings nằm trong backlog rộng hơn của `PLANS.md`. Gộp helper, Workloads và Force Quit thuộc M3.

### Checklist để người dùng tự kiểm chứng

- [x] Build Debug scheme `MacPulse` cho macOS arm64 bằng `xcodebuild`. Sản phẩm ở `/tmp/macpulse-m2-verify/Build/Products/Debug/MacPulse.app`.
- [ ] Mở Overview rộng và compact, kiểm tra card, tìm kiếm và sort ở kích thước compact.
- [ ] So CPU từng app với Activity Monitor trên cùng khoảng đo. Thử app một luồng và nhiều luồng, kiểm tra warm-up và số liệu trên 100%.
- [ ] Đối chiếu memory pressure và swap với Activity Monitor hoặc các nguồn sysctl tương ứng. Xác nhận swap 0 khi đọc thành công và nhãn đúng khi thiếu nguồn hoặc thiếu quyền.
- [ ] Thử sleep/wake, gián đoạn trên 15 giây và mở lại app đang chọn. Xác nhận không có spike qua gap, baseline cũ không đi theo instance mới và nhãn số liệu cũ giữ timestamp gốc.
- [ ] Trong lượt quét app chậm, kiểm tra timestamp của CPU/pressure tiếp tục cập nhật. Kiểm tra sắp xếp, lọc rồi bỏ lọc và selection khi giá trị refresh hoặc app thoát.

## 2026-12-21 · M1 — Đã triển khai xong

**Trạng thái:** Đã hoàn tất phần code trong phạm vi M1. Ảnh người dùng gửi thể hiện Overview compact có CPU toàn máy, RAM vật lý và bảng app có footprint. Lượt rà source và cập nhật tài liệu không build, chạy app hay chạy test. Người dùng sẽ tự kiểm chứng khi cần. Nhật ký triển khai ghi nhận `plutil -lint` cho project, `xmllint --noout` cho scheme và `swiftc -parse` để kiểm tra cú pháp Swift.

### Project và scheme

- Project: `MacPulse.xcodeproj/project.pbxproj` (objectVersion 77, `PBXFileSystemSynchronizedRootGroup` trỏ vào thư mục `MacPulse/`), một app target `MacPulse` (`com.apple.product-type.application`, ID `A1B2C3D40000000000000006`), sản phẩm `MacPulse.app`. Không có dependency, asset catalog hay test target.
- Scheme chia sẻ: `MacPulse.xcodeproj/xcshareddata/xcschemes/MacPulse.xcscheme` (Debug khi chạy, Release khi archive).
- Build settings chính: `PRODUCT_BUNDLE_IDENTIFIER = local.macpulse.app`, `MACOSX_DEPLOYMENT_TARGET = 26.0`, `SWIFT_VERSION = 6.0`, `SWIFT_STRICT_CONCURRENCY = complete`, `GENERATE_INFOPLIST_FILE = YES`, `ENABLE_APP_SANDBOX = NO`, `ENABLE_HARDENED_RUNTIME = YES`, `ENABLE_PREVIEWS = YES`, ký ad-hoc `CODE_SIGN_IDENTITY = "-"` / `CODE_SIGN_STYLE = Manual`.

### Phạm vi đã làm

- App macOS native SwiftUI + AppKit, một cửa sổ `Window("MacPulse", id: "main")`, mặc định 1240 × 820, kích thước tối thiểu 560 × 560; một pipeline lấy mẫu qua `.task` gắn vòng đời cửa sổ.
- Overview rộng (bề rộng ≥ 920 px): sidebar dọc (chỉ có Overview, không thêm mục nav inert), tiêu đề + pill trạng thái, hai thẻ CPU toàn máy và Bộ nhớ, bảng ứng dụng GUI (icon + tên, CPU, footprint), footnote footprint tiến trình chính.
- Overview compact (< 920 px): không có sidebar dọc, header ngang có pill trạng thái, hai thẻ CPU + Bộ nhớ cạnh nhau, metric phụ (logical cores, RAM vật lý, nguồn CPU, giờ cập nhật) xuống dòng dưới; bảng vẫn giữ icon/tên, CPU, footprint.
- Ứng dụng GUI: `NSWorkspace.shared.runningApplications` lọc `activationPolicy == .regular` và chưa terminated; tên/icon đọc từ `NSRunningApplication` (`localizedName`, `bundleIdentifier`, `executableURL?.lastPathComponent`, `icon`). Fallback tên: `localizedName` → tên executable → bundle ID → "Ứng dụng không tên". Icon render PNG 96 px, cache theo bundle ID (xóa cache của app đã thoát); thiếu icon dùng icon chung `app.dashed`.
- CPU toàn máy: `host_processor_info(PROCESSOR_CPU_LOAD_INFO)` trong `HostCPUSampler`, giải phóng buffer bằng `vm_deallocate`. Lần đọc đầu, đổi số logical core, counter giảm hoặc khoảng cách > 15 giây trả `unavailable(.warmingUp)` và lấy baseline mới; còn lại `100 * Δbusy / Δtotal`, kẹp 0…100, đơn vị `%`, nguồn `Mach host_processor_info`.
- Footprint: `proc_pid_rusage(RUSAGE_INFO_V0).ri_phys_footprint` của tiến trình chính, đơn vị `bytes`, nguồn `libproc proc_pid_rusage · RUSAGE_INFO_V0`; lỗi map `ESRCH` → `.processExited`, `EPERM`/`EACCES` → `.permissionDenied`, khác → `.readFailed`; `ri_proc_exit_abstime != 0` → `.processExited`.
- Danh tính instance: PID + start time (`PROC_PIDTBSDINFO`, `pbi_start_tvsec * 1_000_000 + pbi_start_tvusec`) + bundle ID; dùng làm `ForEach` id và selection. Selection xóa khi ID không còn trong snapshot; scroll giữ qua refresh nhờ id ổn định.
- Trạng thái thiếu: CPU chưa có mẫu → "Đang làm nóng"; thẻ Bộ nhớ → "Chưa có dữ liệu" (áp lực/swap chưa nối, chỉ hiển thị RAM vật lý thật từ `ProcessInfo`); CPU theo app luôn `unavailable(.notCollected)` → "Chưa có"; footprint thiếu → nhãn lý do. Không điền số giả trong đường chạy thật.
- Fixture và preview nằm trong `#if DEBUG` (`M1PreviewFixtures.swift`, `OverviewPreviews.swift`, `OverviewModel.preview(snapshot:)`), không khởi động vòng lấy mẫu thật.
- Không thêm dependency, nút inert, Workloads/Alerts/Settings, Force Quit, RPM hay lịch sử.

### Tệp đã tạo

- `MacPulse.xcodeproj/project.pbxproj`
- `MacPulse.xcodeproj/xcshareddata/xcschemes/MacPulse.xcscheme`
- `MacPulse/App/MacPulseApp.swift`
- `MacPulse/Domain/MetricReading.swift`, `AppUsage.swift`, `OverviewSnapshot.swift`, `M1PreviewFixtures.swift`
- `MacPulse/Collectors/HostCPUSampler.swift`, `ProcessFootprintReader.swift`, `RunningApplicationCatalog.swift`
- `MacPulse/Sampling/OverviewEngine.swift`, `OverviewModel.swift`
- `MacPulse/Features/Overview/OverviewLayout.swift`, `OverviewPalette.swift`, `OverviewFormat.swift`, `OverviewView.swift`, `MetricCards.swift`, `AppListSection.swift`, `OverviewPreviews.swift`

### Giả định

- Deployment target macOS 26.0 là giả định tạm (máy local macOS 27.3, Xcode 27.2, SDK 27.2); chưa xác minh trên macOS 26 hay OS khác.
- Palette dark-first nhưng theo appearance hệ thống (`@Environment(\.colorScheme)`), không ép dark; preview light chỉ để kiểm tra bảng màu.
- Footprint chỉ tính tiến trình chính; helper/app con chưa gộp (M3). CPU theo app, áp lực bộ nhớ/swap, lịch sử và các màn khác để M2–M4.
- Ngưỡng chuyển rộng/compact 920 px; kích thước tối thiểu cửa sổ 560 × 560. Chu kỳ refresh 2 giây; gap CPU > 15 giây coi như không liên tục.
- Chưa thêm menu bar, Force Quit, Workloads, Alerts, Settings hay nút inert.
- Ký ad-hoc `-`, tắt App Sandbox, bật Hardened Runtime để chạy cục bộ; chưa cấu hình Developer ID/notarization.

### Checklist để người dùng tự kiểm chứng

Giữ checklist dưới đây để người dùng dùng khi tự kiểm chứng. Chưa cần chạy lại ngay.

- [ ] `xcodebuild -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS' build` — xác nhận project parse, Swift 6 strict concurrency compile sạch và link thành công.
- [ ] `xcodebuild -project MacPulse.xcodeproj -list` và `-showBuildSettings` — xác nhận scheme, bundle ID, deployment target, signing.
- [ ] Mở app: cửa sổ rộng ~1240 px có sidebar, 2 thẻ, bảng app thật (tên + icon), CPU toàn máy live sau lượt warm-up, footprint tiến trình chính, "Chưa có" cho CPU theo app và "Chưa có dữ liệu" cho Bộ nhớ.
- [ ] Thu cửa sổ xuống ~680 px: không còn sidebar dọc, header ngang, hai thẻ cạnh nhau, metric phụ xuống dưới, bảng còn icon/tên + CPU + footprint; resize qua lại giữ thông tin chính.
- [ ] Chọn một dòng, chờ nhiều lượt refresh: selection và vị trí scroll không nhảy; app thoát thì selection được xóa.
- [ ] Giao diện light/dark theo hệ thống; icon thiếu dùng icon chung; trạng thái warming-up/permissionDenied hiển thị đúng.
- [ ] Kiểm tra biên dịch thực tế cho `mach_task_self_`, `errno`, actor isolation của `OverviewModel`/`OverviewEngine`, `#Preview` và macro `@Observable`; ghi nhận kết quả compile khi tự kiểm chứng.

## 2026-12-21 · POC đo RPM hai quạt khi build và debug

Chạy lại fixture Xcode 27.2 + Chrome với bốn tab HTML cục bộ trên M1 Pro 32 GiB, macOS 27.3. Dùng iPhone 17 Simulator iOS 27.2 riêng. Clean build và incremental build thành công. LLDB attach, resume, xác nhận app đang chạy rồi detach. Bộ đo độc lập lấy CPU, memory pressure, swap và RPM mỗi 2 giây. Đọc `F0Ac`/`F1Ac` qua AppleSMC ở quyền người dùng thường. Cả hai quạt trả kết quả ở 99/99 mẫu.

| Pha | Thời lượng | Mẫu | Quạt 0 | Quạt 1 |
| --- | ---: | ---: | ---: | ---: |
| Clean build | 8,2 s | 4 | 0 RPM | 0 RPM |
| Incremental build | 1,9 s | 1 | 0 RPM | 0 RPM |
| Boot, cài và launch | 19,7 s | 9 | 0 RPM | 0 RPM |
| Debug, gồm thời gian attach/detach | 128,5 s | 65 | đỉnh 2.321 RPM | đỉnh 2.521 RPM |
| Recovery sau debug | 15,8 s | 8 | 0 RPM | 0 RPM |

- Cả hai quạt có RPM khác 0 ở 23/65 mẫu debug. Mẫu quay đầu tiên khoảng 54,2 giây sau mốc bắt đầu pha attach, mẫu quay cuối khoảng 98,3 giây. Đỉnh từng quạt tính riêng. Số liệu thuộc toàn máy, chưa tách được phần tải do riêng fixture debug.
- CPU toàn máy chạm 100% ở một số mẫu. Trung bình trượt cao nhất là 78,8%/90 giây và 67,7%/120 giây. Memory pressure chuyển từ normal sang warning, không ghi nhận critical; swap 0 MiB. Không đổi ngưỡng cảnh báo. Clean build ngắn và incremental build chỉ có một mẫu, nên kết luận về RPM lúc build giới hạn ở các mẫu đã thu.
- Đã xác minh đọc được RPM khác 0 trên máy này. AppleSMC là giao diện chưa được Apple tài liệu hóa cho mục đích này; kết quả chưa xác minh cho model hoặc phiên bản macOS khác. Fixture, trình đo và `fan-host.csv` ở `/tmp/macpulse-fan.17CxbTSK`. Đã dừng Chrome profile và Simulator của POC. Chỉ cập nhật tài liệu, chưa viết code MacPulse.

## 2026-12-21 · POC Xcode + Chrome + debug trên Simulator

**Kết luận:** Tạm giữ các ngưỡng hiện tại cho MVP. Lượt đo lại có các đỉnh CPU 100% lúc boot/launch, nhưng trung bình cửa sổ 90 giây và 120 giây vẫn dưới ngưỡng. Memory pressure giữ ở warning đủ lâu để hiện trên dashboard, chưa chạm critical. Đây là kết quả của một workflow mẫu trên một máy; chưa xác minh được hành vi ở tải kéo dài thực sự chạm ngưỡng nghiêm trọng.

### Môi trường và cách đo

- M1 Pro 10 logical cores, 32 GiB, cắm nguồn, macOS 27.3, Xcode 27.2 (27B52), Chrome 159.0.8154.112. Giữ nguyên Xcode, Chrome và một Simulator đã chạy trên máy. POC dùng thêm một iPhone 17 Simulator iOS 27.2 riêng và một profile Chrome riêng với bốn tab HTML cục bộ.
- Mở fixture SwiftUI tạm trong Xcode, chạy clean build và incremental build Debug bằng `xcodebuild`, cài fixture và dùng `simctl launch --wait-for-debugger` rồi LLDB attach/continue. Lượt đầu boot Simulator mới, lượt hai boot lại cùng thiết bị sau khi tắt. Cả hai lượt xác nhận app chạy dưới debugger. Ảnh Simulator xác nhận giao diện fixture; thao tác chạm thử chưa xác nhận thay đổi giao diện, nên số đo debug chủ yếu phản ánh runtime đang mở.
- Dùng Mach CPU ticks, `vm.swapusage` và `kern.memorystatus_vm_pressure_level` đọc với quyền thường. Lấy mẫu 2 giây theo đồng hồ monotonic và áp dụng cửa sổ trung bình CPU có trọng số thời gian. XNU xuất bitmask `1` normal, `2` warning và `4` critical qua sysctl này. Đây là nguồn đối chiếu trong POC, chưa xác minh dùng được trên các macOS đích của app. Footprint nhóm dùng `proc_pid_rusage`; phân nhóm theo executable path và gồm cả tiến trình có sẵn của người dùng. [Apple XNU pressure conversion](https://github.com/apple-oss-distributions/xnu/blob/main/bsd/kern/kern_memorystatus_notify.c)

### Kết quả

| Pha | Quan sát |
| --- | --- |
| Baseline trước profile Chrome và Simulator fixture | Khoảng 30 giây. CPU toàn máy p50 **18,1%**, p95 **23,6%**. Pressure normal, swap **0 MiB**. |
| Lượt đầu · Build | Clean build thành công khoảng **8,4 giây**, incremental build cũng thành công. Clean build có đỉnh CPU toàn máy **56,1%** ở sample hợp lệ; thời gian build ngắn hơn cửa sổ cảnh báo. |
| Lượt đầu · Boot nguội và debug | Từ boot đến sẵn sàng khoảng **35 giây**; LLDB giữ app chạy khoảng **145 giây**. Bộ lấy mẫu chung mất nhịp khoảng **86,6 giây** khi boot/launch. Delta CPU qua khoảng đó tương đương **94,1%** busy trung bình, nhưng không đủ bằng chứng về chuỗi mẫu liên tục để đánh giá ngưỡng. Loại khoảng trống này khỏi kết quả cảnh báo. |
| Lượt đầu · Footprint theo nhóm | Trung vị từ baseline sang debug lần lượt **Xcode 6,21 → 8,76 GiB**, **Chrome 5,42 → 5,59 GiB**, **Simulator 2,53 → 4,93 GiB**. Các tổng là ước tính theo họ tiến trình và bao gồm workload sẵn có. Không cộng các nhóm để suy lượng RAM vật lý duy nhất. |
| Lượt đo lại · CPU | Collector hệ thống chạy riêng, tách việc quét tiến trình. Có 93 sample 2 giây hợp lệ trong khoảng **189 giây** của lượt đo lại, không có khoảng trống trên 3,5 giây. Có đỉnh **100%** quanh boot/launch. CPU bận trung bình cao nhất **64,2%/90 giây** và **69,0%/120 giây** trên cả lượt. Riêng pha attached debug, các cực đại lần lượt là **63,8%** và **59,7%**. Không đạt mức hiển thị CPU cao trên dashboard hoặc cảnh báo nghiêm trọng. |
| Lượt đo lại · RAM | Pressure ở **warning khoảng 189 giây**, **0 giây critical** và peak swap **0 MiB**. `top` trong một cửa sổ debug báo khoảng **31 GiB RAM dùng**, trong đó khoảng **14 GiB compressor**, và **383–624 MiB unused**. Quy tắc sẽ hiện áp lực bộ nhớ trên dashboard, không phát cảnh báo nghiêm trọng. |

- POC kiểm tra ngưỡng bằng cách áp dụng lại quy tắc dự kiến lên chuỗi mẫu, chưa chạy code cảnh báo của MacPulse. Lượt đo lại bắt đầu khi pressure đã ở warning, nên đây là phép lặp workflow với trạng thái máy còn tải, chưa phải phép lặp từ baseline normal. Fixture nhỏ, tab cục bộ, chưa có dự án build lớn hoặc tải kéo dài chạm ngưỡng. Không thay ngưỡng hoặc suy ra nguyên nhân khó phản hồi từ kết quả này.
- Tài liệu này là thay đổi duy nhất trong workspace. Fixture, harness và log thô nằm trong thư mục tạm `/tmp/macpulse-poc.fYnI0vRk`; không tạo app target hay code MacPulse. Dữ liệu chính là `samples.csv`, `host.csv`, các mốc `markers.tsv`/`repeat-markers.tsv` và log LLDB. Đã dừng sampler, Chrome profile và Simulator của POC; workspace fixture có thể vẫn hiện trong Xcode. Simulator đã boot từ trước vẫn đang chạy.

## Điều chỉnh ngưỡng cảnh báo nghiêm trọng

- Theo ưu tiên cảnh báo khi máy gần hết tài nguyên, dùng CPU idle còn tối đa 20% trong 90 giây để hiện tải cao trên dashboard. Nâng ngưỡng phát cảnh báo mặc định lên CPU idle còn tối đa 10% trong 120 giây.
- Memory pressure warning kéo dài 60 giây chỉ hiện trên dashboard. Cảnh báo mặc định khi critical kéo dài 60 giây. RAM trống không dùng làm điều kiện cảnh báo.
- Đây là ngưỡng POC chưa kiểm chứng. Chỉ cập nhật tài liệu, chưa sửa hoặc chạy app.

## Nghiên cứu bổ sung · Xcode, Chrome, debug và máy ảo

- Đối chiếu tài liệu Apple về CPU, memory pressure, build timing, Simulator và Virtualization, tài liệu Chrome DevTools, Android Studio và Docker Desktop. Các mức hệ thống Android và budget Docker là thông số cấu hình, chưa phải mức sử dụng quan sát được của workflow.
- Điều chỉnh đề xuất cảnh báo: dùng tải và pressure toàn máy làm điều kiện, đính kèm nhóm đóng góp và mức bao phủ. Giữ 30% CPU làm ứng viên theo dõi app có opt-in. Bỏ điều kiện một app phải vượt 25% RAM để cảnh báo áp lực do nhiều app cộng lại.
- Thêm ma trận POC Xcode + Chrome từ idle, build, debug Simulator đến thêm emulator/guest VM. Chưa chạy workload thực tế hoặc có số đo cho các biến thể này. Chỉ cập nhật tài liệu.

## 2026-12-21 · Điều chỉnh trọng tâm MVP

- Yêu cầu mới ưu tiên bảng xếp hạng IDE/app theo CPU và RAM, xem tiến trình đóng góp và cảnh báo khi tải cao. Đưa cảnh báo vào P0. Chuyển đĩa/mạng và chi tiết CPU từng core sang P1 theo giả định thu hẹp MVP.
- Đề xuất chuẩn hóa CPU theo logical cores, RAM theo RAM vật lý, kết hợp thời lượng và pressure cho RAM. Ghi ngưỡng thử trong [PLANS.md](PLANS.md) để hiệu chỉnh qua POC. Chưa có số liệu xác nhận ngưỡng hay quyết định bật thông báo nền.
- Chỉ sửa tài liệu. App target và M0 vẫn chưa bắt đầu.

## 2026-12-21 · Nghiên cứu ban đầu và lập kế hoạch

**Trạng thái:** Bản kế hoạch sẵn sàng để review. M0 vẫn đang chờ bắt đầu. Lượt này chỉ tạo ba tài liệu Markdown, chưa tạo repo Git, app target, dependency, source app hay build. Kiểm tra bằng lệnh hệ thống và probe Python chạy trong bộ nhớ ở quyền người dùng thường.

- Đọc toàn bộ 253 dòng, 15 mục của [bản ý tưởng v1.0](</Users/tranminhtien/Desktop/MacPulse_Project_Idea_v1.0.md>). Dùng tài liệu để hiểu mục tiêu và các phương án. Scope hiện tại theo yêu cầu trực tiếp của người dùng.
- Trong workspace `ChatGPT`, không phát hiện repo MacPulse hiện có. Tạo thư mục con `MacPulse/` riêng để lưu [AGENTS.md](AGENTS.md), [PLANS.md](PLANS.md) và tài liệu này.
- Máy local: MacBookPro18,3, Apple M1 Pro, arm64, 32 GiB RAM. macOS 27.3 (26C62), Xcode 27.2 (27B52), Swift 6.4.2, macOS SDK 27.2. Đây là môi trường quan sát, chưa có kết quả cho OS khác.

### Quan sát có thể tái lập

| Kiểm tra | Kết quả local | Kiểm chứng tiếp theo |
| --- | --- | --- |
| Mach CPU | Hai lần gọi `host_processor_info(PROCESSOR_CPU_LOAD_INFO)` cách khoảng 1,1 giây trả 10/10 logical cores có delta dương. Đọc/tính tổng tick và giải phóng buffer thành công. | So với reference cùng cửa sổ trên idle, tải có kiểm soát và sleep/wake; lặp từ app Release. |
| Process visibility | Một lần `proc_listallpids` trả 966 PID dương. Đọc đầy đủ BSD info và rusage cho 755, rusage bị từ chối vì quyền ở 211. Self và process con cùng user có start time và footprint dương. PID 1 trả `EPERM` cho BSD info và rusage. | Đo coverage theo nhóm mục tiêu thay vì lấy tỷ lệ toàn máy làm SLA. Test churn, PID reuse, process protected và signed build. |
| Đơn vị CPU process | Với vòng lặp một luồng cỡ 1,5 giây, chia raw `ri_user_time + ri_system_time` delta cho wall ns chỉ khoảng 2,40%. Quy đổi bằng Mach timebase `125/3` cho 99,81%, khớp với process CPU clock trong lần chạy này. `PROC_PIDTASKINFO` cũng trả delta dạng tick trong kiểm tra riêng. | Lặp các cửa sổ một/nhiều worker, đo process khác và kiểm tra target OS thấp nhất; thêm test riêng cho timebase. [Apple timebase](https://developer.apple.com/documentation/apple-silicon/addressing-architectural-differences-in-your-macos-code) · [XNU recount test](https://github.com/apple-oss-distributions/xnu/blob/main/tests/recount/recount_perf_tests.c) |
| RAM, swap, pressure | `vm_stat` báo page size 16.384 bytes; `sysctl hw.memsize vm.swapusage` đọc được, sample swap used là 0. SDK có `HOST_VM_INFO64` và dispatch pressure masks. | Thu trực tiếp VM snapshot, chốt định nghĩa các vùng, kiểm tra sự kiện pressure và trạng thái lúc cold start, so sánh Activity Monitor. |
| Disk | `df -k /System/Volumes/Data` và `iostat` trả dữ liệu. `ioreg -a -r -c IOBlockStorageDriver -d 1` tìm thấy 13 instances có bộ đếm integer read/write bytes, bao gồm tập thiết bị cần phân loại. | Xác nhận mapping ổ vật lý, dedupe driver/media, counter tăng theo workload kiểm soát, rút ổ và ký app. Con số instances không phải số ổ vật lý. |
| Network | `netstat -ibn` có các dòng link và dùng được làm comparator, SDK khai báo `if_msghdr2`. | Đọc direct 64-bit counters và so delta trên interface chọn. Test VPN, interface reconnect và dữ liệu reset. |
| Developer roots | Đọc Info.plist local cho Xcode `com.apple.dt.Xcode` và VS Code `com.microsoft.VSCode`. `codex` và `opencode` đều có trên PATH. | Chưa xác nhận bundle/runtime thực tế của Simulator và cây process của bất kỳ adapter. Kiểm tra cài đặt và workflow của cả bốn tool trong M0. |

Nguồn kỹ thuật, quyết định P0/P1/P2 và ứng viên dependency nằm trong [PLANS.md](PLANS.md). Mọi kết quả trên là quan sát trên một máy và không đại diện cho benchmark hoặc tương thích chính thức.

### Quyết định tạm thời

| Nội dung | Trạng thái | Điều kiện xác nhận |
| --- | --- | --- |
| POC trước UI | Đề xuất | Người dùng cho phép bắt đầu POC. |
| Swift 6, SwiftUI/AppKit và sampling pipeline dùng chung | Đề xuất | Chốt sau khi kiểm tra importer, quyền runtime, hiệu năng và UI basic ở M0/M1. |
| arm64, dùng M1 Pro làm máy đầu tiên; min macOS 26+ dự kiến | Đề xuất | Kiểm tra OS đích thật và thông qua trước khi thiết lập deployment target. |
| Codex CLI adapter đầu tiên; OpenCode dự phòng | Đề xuất | So root detection/child attribution bằng metadata tối thiểu. |
| Lịch sử RAM 60s/5m và SQLite opt-in trong MVP; menu bar tùy hiệu năng | Đề xuất | Chốt quota và retention sau benchmark. |
| MIT và Developer ID DMG; Homebrew sau | Đề xuất | User duyệt tên/license và xác nhận signing/phân phối nếu đến beta. |

### Backlog theo thứ tự thực hiện

- [x] Đọc brief, kiểm kê workspace và toolchain.
- [x] Đối chiếu SDK, tài liệu Apple, license ứng viên và smoke probe local cho API rủi ro cao.
- [x] Tạo tài liệu kế hoạch, phạm vi, tiêu chí nghiệm thu và hướng dẫn duy trì context.
- [x] M0 · Chạy POC ngưỡng CPU/RAM cho Xcode + Chrome + debug trên Simulator. Đối chiếu warning/critical và chạy lại với collector hệ thống tách riêng.
- [ ] M0 · Mở rộng POC sang build/indexing lớn kéo dài, xác minh coverage của bốn adapter và kiểm tra pressure provider trên macOS đích. Đo ca có tải nghiêm trọng nếu xuất hiện tự nhiên.
- [ ] M0 · Chốt deployment target và fallback P0 theo bằng chứng. Xác định thiết bị/OS beta có thể dùng.
- [ ] M1–M3 · App target, slice live, providers còn lại, công cụ tìm kiếm/sắp xếp và workload grouping.
- [ ] M4 · Cảnh báo CPU/RAM, history opt-in, benchmark, quyết định menu bar và thông báo nền.
- [ ] M5 · Beta acceptance, quy trình phân phối và xác minh build đã ký khi có điều kiện.

Mỗi lượt tiếp theo thêm ngày, mục công việc, kết quả/giới hạn kiểm tra, quyết định mới và hành động còn lại. Cập nhật `PLANS.md` khi scope hoặc tiêu chí nghiệm thu thay đổi.
