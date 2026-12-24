---
name: run-story-auto
description: "Explicitly run Listening Studio's resumable backlog loop as an orchestrator: claim each task, delegate it to a fresh story-worker subagent, review with story-reviewer subagents, merge only eligible PRs, close the subagents, and continue within the configured release scope."
disable-model-invocation: true
---

# Chạy liên tục trong phạm vi release_scope

Bạn là phiên điều phối. Làm đúng [quy trình điều phối](../../../docs/agents/playbooks/orchestrator.md) với `--mode auto`, lặp task này sang task khác. Không tự viết mã, không đọc story, diff hay log; việc đó thuộc subagent (`story-worker`, `story-reviewer` có ở Claude Code, Codex và Antigravity). Mỗi task một worker mới; đóng worker và reviewer khi task kết thúc.

Gọi skill rõ ràng nghĩa là được phép: push nhánh task, mở PR nháp, sửa theo review, merge thường (squash) qua `workflow.py merge --owner OWNER` khi gate đạt, rồi nhận task kế tiếp trong `release_scope` (trong `config/agents/workflow.json`). Không mở rộng phạm vi, không gửi store, không tiêu tiền.

Chỉ coi là đã merge khi GitHub xác nhận; helper ghi toàn bộ nợ kiểm chứng phát hành vào sổ `tasks` trên nhánh state. Checkbox backlog chỉ tick khi đủ định nghĩa hoàn thành ở cổng phát hành. Hết phạm vi thì báo riêng các điều còn chặn phát hành; không gọi sản phẩm là sẵn sàng phát hành.

Tham số thêm: `max_tasks=N` để dừng sạch sau N task đã merge.

Trong pane herdr (`HERDR_ENV=1`), worker và reviewer chạy bằng `scripts/agents/herdr_agent.py`, mỗi cái một pane, không dùng subagent trong tiến trình (mục "Khi chạy trong herdr" của playbook).

## Chọn nền tảng

`flatform=android|ios|both`, mặc định `android`; truyền vào `claim --flatform` và vào brief của worker. Khi `continue`, dùng lại giá trị đã lưu. Check host, review, CI và lease luôn bắt buộc. Check native của nền tảng chưa chọn, và iOS khi máy không có Mac/Xcode, được `workflow.py plan` gieo sẵn trạng thái hoãn đến trước phát hành; không bao giờ hoãn một check đã thất bại. Nợ iOS xem bằng `workflow.py ios-regression-status` và trả bằng skill `regression-ios` trên Mac (`$regression-ios` ở Codex, `/regression-ios` ở Claude Code).

## Dừng khi

Thiếu runtime bắt buộc của cổng phát triển, phạm vi diff chưa phân loại, thiếu quyết định tài khoản, quyền hoặc sản phẩm, CI hoặc review chưa giải quyết, hay lease còn hạn của phiên khác. Thử sửa cấu hình máy trong phạm vi được phép trước. Khi dừng: checkpoint `blocked` hoặc `paused` với `--release`, nêu riêng điều chặn merge, phần hoãn hợp lệ và bước tiếp theo. Không bỏ qua task bị chặn, không chờ người vô hạn.

Skill này không phải dịch vụ nền. `continue` trong cùng phiên khôi phục chế độ, phạm vi và task đã lưu; phiên mới thì gọi lại skill. Mất phiên giữa chừng không mất việc đã push, vì state nằm trên GitHub.
