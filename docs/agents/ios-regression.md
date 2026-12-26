# Nợ kiểm chứng iOS

Phát triển bắt đầu trên máy ảo Android. Runner mặc định dùng `flatform=android`; iOS được build và kiểm sau trên Mac qua skill `regression-ios` (`$regression-ios` ở Codex, `/regression-ios` ở Claude Code). Tốc độ TTS, RAM và phát nền trên iPhone cần máy thật. Đây không phải cắt phạm vi iOS hay đổi định nghĩa hoàn thành.

Từ 2026-12-26 (chủ dự án): PR không còn build iOS trên CI, để tập trung cho Android. Mã iOS viết từ đây chưa được build ở đâu cả, nên việc đầu tiên khi có Mac là build lại. `ios-build.yml` chỉ chạy khi bấm tay: `gh workflow run ios-build.yml --ref <nhánh>`.

Nguồn chuẩn: `.automation/state.json` trên nhánh `automation/ls-state`. Lệnh `python3 scripts/agents/workflow.py ios-regression-status` liệt kê task đang làm hoặc đã merge còn kiểm tra iOS chưa đạt. Bảng dưới chỉ là chỉ mục để tìm lại, không thay cho kết quả thật.

Runner không cập nhật tệp này cho từng task: sổ trên nhánh state đã đủ, và một commit tài liệu mỗi task chỉ tốn thêm thời gian CI. Mỗi khoản nợ trong state có task, PR, SHA, kiểm tra và AC, lý do, cách làm, `completion_condition` và hạn `before_release`. Không ghi đạt chỉ vì Android đã qua.
