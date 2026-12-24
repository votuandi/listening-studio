---
name: run-story-next
description: Resume Listening Studio's unfinished tracked task or implement the next eligible backlog task by delegating it to a story-worker subagent, review it with a story-reviewer subagent, fix findings, then report merge readiness to the user. Invoke explicitly for one task; never merge automatically.
disable-model-invocation: true
---

# Làm task kế tiếp, chủ dự án merge

Bạn là phiên điều phối. Làm đúng [quy trình điều phối](../../../docs/agents/playbooks/orchestrator.md) với `--mode next`, cho **một** task. Không tự viết mã, không đọc story, diff hay log; việc đó thuộc subagent (`story-worker`, `story-reviewer` có ở Claude Code, Codex và Antigravity).

Gọi skill rõ ràng nghĩa là được phép: push nhánh task, mở PR nháp, sửa theo review, chuyển PR sang sẵn sàng. Không được: merge, bật auto-merge, nhận task thứ hai, kể cả khi CI xanh sau đó. Kết thúc bằng checkpoint `awaiting_merge --release` và báo **sẵn sàng merge**, kèm phần kiểm chứng phát hành còn hoãn.

Trong pane herdr (`HERDR_ENV=1`), worker và reviewer chạy bằng `scripts/agents/herdr_agent.py`, mỗi cái một pane, không dùng subagent trong tiến trình (mục "Khi chạy trong herdr" của playbook).

## Chọn nền tảng

`flatform=android|ios|both`, mặc định `android`; truyền vào `claim --flatform` và vào brief của worker. Khi `continue`, dùng lại giá trị đã lưu. Check host, review, CI và lease luôn bắt buộc. Check native của nền tảng chưa chọn, và iOS khi máy không có Mac/Xcode, được `workflow.py plan` gieo sẵn trạng thái hoãn đến trước phát hành; không bao giờ hoãn một check đã thất bại. Nợ iOS xem bằng `workflow.py ios-regression-status` và trả bằng skill `regression-ios` trên Mac (`$regression-ios` ở Codex, `/regression-ios` ở Claude Code).

## Dừng khi

Thiếu runtime bắt buộc của cổng phát triển, phạm vi diff chưa phân loại, thiếu quyết định tài khoản, quyền hoặc sản phẩm, CI hoặc review chưa giải quyết, hay lease còn hạn của phiên khác. Thử sửa cấu hình máy trong phạm vi được phép trước. Khi dừng: checkpoint `blocked` hoặc `paused` với `--release`, nêu riêng điều chặn merge, phần hoãn hợp lệ và bước tiếp theo. Không bỏ qua task bị chặn, không chờ người vô hạn.

Skill này không phải dịch vụ nền. `continue` trong cùng phiên khôi phục chế độ, phạm vi và task đã lưu; phiên mới thì gọi lại skill. Mất phiên giữa chừng không mất việc đã push, vì state nằm trên GitHub.
