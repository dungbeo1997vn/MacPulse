# MacPulse — hướng dẫn làm việc

MacPulse giúp developer biết IDE hoặc app nào đang dùng nhiều CPU/RAM và cảnh báo khi mức sử dụng cao kéo dài. Ưu tiên Apple Silicon và phân nhóm tiến trình của IDE, toolchain, Simulator và AI coding tool để giải thích tải quan sát được.

- Đọc [PLANS.md](PLANS.md) để biết phạm vi, giả định và tiêu chí nghiệm thu. Đọc [PROGRESS.md](PROGRESS.md) để biết bằng chứng, việc đang chờ và bước tiếp theo.
- **Design chuẩn hiện tại:** Penpot page `MacPulse · UI Review`; token, typography, bố cục wide/compact/small/ultra-small và copy tiếng Anh theo [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md). Giữ `Sample data`/`Demo badge` chỉ trong mockup. Alerts/Settings đã dựng ở M4; không thêm mục điều hướng trống. Saved sessions trên đĩa tách sang M4b.
- Bản ý tưởng v1.0 là context sản phẩm. Các đề xuất được đánh giá theo bằng chứng và yêu cầu trực tiếp của người dùng. POC ban đầu đã hoàn tất. Bắt đầu implementation khi người dùng gửi prompt chọn mốc trong [OPENCODE_PROMPTS.md](OPENCODE_PROMPTS.md). Dùng [OPENCODE.md](OPENCODE.md) làm điểm vào cho bàn giao.
- Core app chạy cục bộ, chỉ đọc tài nguyên hệ thống với quyền người dùng thường. Không yêu cầu sudo, Full Disk Access, task port của tiến trình khác, thay đổi SIP hoặc helper đặc quyền. Dùng API có trong SDK cho core metrics và xác minh hành vi trên hệ điều hành mục tiêu.
- Force Quit là thao tác thủ công riêng trên một app GUI, cần xác nhận rõ tên app và rủi ro mất dữ liệu. Cảnh báo không kích hoạt thao tác này. Chỉ kiểm thử thoát ứng dụng với fixture được cho phép.
- Giữ metadata tối thiểu. Không thu full argv, environment, working directory, nội dung project, prompt, credential hay Keychain. Không ghi đường dẫn thô hoặc dữ liệu tiến trình nhạy cảm vào log và lịch sử. Không gửi telemetry.
- Đo và phân loại qua một sampling pipeline dùng chung. Nhận dạng lifetime bằng PID và start time, xử lý lỗi theo từng metric, ghi rõ đơn vị, nguồn và thời gian. Dữ liệu thiếu, warm-up hoặc cũ phải có trạng thái riêng. Mỗi tiến trình có tối đa một nhóm sở hữu trong tổng workload.
- Dùng số logical core và RAM vật lý của máy làm tham chiếu. Cảnh báo phải có thời lượng, số liệu và độ tin cậy. Không suy ra một app gây chậm máy chỉ từ việc app đứng đầu bảng.
- Giao diện macOS độc lập. Tách fixtures khỏi đường chạy thật. Đối chiếu UX bằng giao diện thực khi được yêu cầu build hoặc chạy app.
- Mỗi lượt chọn một mục có tiêu chí nghiệm thu, giữ thay đổi đúng phạm vi, ghi kết quả kiểm tra và quyết định mới vào `PROGRESS.md`. Chỉ build hoặc chạy app/Simulator khi người dùng yêu cầu. Mọi số liệu chưa đo và kiểm tra chưa thực hiện cần được ghi đúng trạng thái.
