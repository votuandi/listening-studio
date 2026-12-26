# Phiên điều phối

`run-story-next` và `run-story-auto` chạy theo một mô hình: phiên bạn gọi skill là **phiên điều phối**. Nó giữ lease, giao từng task cho subagent, đọc kết quả ngắn, rồi quyết định bước tiếp. Mã, diff, log và tài liệu story chỉ nằm trong ngữ cảnh của subagent; subagent xong việc thì đóng.

| Vai | Ở đâu | Làm gì |
| --- | --- | --- |
| Điều phối | Phiên chính | `status`, `claim`, giao việc, lưu review, chờ CI, `gate`, `merge`, báo cáo |
| `story-worker` | Subagent, một cái mỗi task | Đọc story, viết test và mã, chạy check qua helper, push, checkpoint |
| `story-reviewer` | Subagent, một cái mỗi vòng review | Review chỉ đọc; từ vòng 2 chỉ xem phần sửa |

Cả Claude Code, Codex và Antigravity đều có hai subagent này (`.claude/agents/`, `.codex/agents/`, `.agents/agents/`). Subagent không tạo subagent khác, nên điều phối là bên gọi reviewer.

## Điều phối được và không được đọc

Được: kết quả `--brief` của `workflow.py`, kết quả của worker và reviewer, mã thoát của lệnh chờ CI.

Không: story, mockup, playbook theo lĩnh vực, diff, log test, `rules.md`, `evidence-contract.md`. Cần chi tiết thì hỏi subagent hoặc giao một subagent mới. Đọc `story-runner.md` chỉ khi khôi phục một tình huống lạ (PR đóng mà chưa merge, state không khớp nhánh). Đọc `github-bridge.md` chỉ khi không có `gh`.

## Vòng làm một task

1. **Nhận task.** `workflow.py status --brief`. Chưa có OWNER của phiên này thì `new-owner`. Rồi `claim --mode next|auto --owner OWNER --flatform F --brief`. Gặp `scope_complete` thì báo cáo và dừng.
2. **Giao worker.** Tạo `story-worker` với brief dưới đây, chế độ `implement`. Task đang dở (có nhánh hoặc PR) thì vẫn giao worker và ghi rõ nhánh, PR, phase để worker tiếp tục thay vì làm lại.
3. **Đọc kết quả.** `blocked`: chạy `checkpoint --owner OWNER --patch <tệp có phase blocked, pending, next_action> --release --brief`, báo cáo, dừng. `ready_for_review`: sang bước 4.
4. **Review.** Tạo `story-reviewer` mới với story, AC, base, head, vòng 1. Trong lúc chờ, CI đã chạy trên PR nháp.
5. **Sửa.** `verdict: blocking` thì gửi các phát hiện cho **chính worker đó** (còn ngữ cảnh mã) ở chế độ `fix`. Có head mới thì tạo reviewer mới cho vòng tiếp, kèm phát hiện cũ và head cũ. Tối đa `max_review_rounds` vòng (mặc định 3); quá số vòng thì dừng như bước 3.
6. **Ghi review.** `verdict: passed` thì ghi patch `{"phase": "ci", "review": {"head_sha": HEAD, "status": "passed", "kind": "independent", "blocking_findings": []}}` qua `checkpoint --brief`, rồi `gh pr ready <PR>`.
7. **Chờ CI** bằng một lệnh chạy nền, không hỏi lại nhiều lần. CI có thể lâu gần bằng lease 30 phút (hàng đợi, build APK), nên lệnh tự gia hạn lease: `( while sleep 600; do python3 scripts/agents/workflow.py heartbeat --owner OWNER --brief > /dev/null 2>&1; done ) & hb=$!; gh pr checks <PR> --watch --interval 30 > /dev/null 2>&1; rc=$?; kill $hb; echo $rc`. Mã khác 0: xem `gh pr checks <PR>` một lần, giao worker sửa nếu là lỗi mã, quay lại bước 4.
8. **Kết thúc task.** Chạy `workflow.py gate`.
   - `next`: gate đạt thì `checkpoint` với `phase: awaiting_merge --release`, báo PR sẵn sàng cho chủ dự án merge, dừng.
   - `auto`: `workflow.py merge --owner OWNER`. Merge được xác nhận thì quay lại bước 1. Gate chưa đạt thì làm theo lý do (thường là nhánh cũ hơn `main`: giao worker rebase rồi quay lại bước 4).
9. **Đóng subagent** khi task kết thúc hoặc dừng: Codex dùng lệnh đóng agent thread; Claude Code và Antigravity không gửi tiếp cho subagent đó. Không giữ worker của task trước khi sang task mới.

## Brief cho worker

```text
mode: implement | fix
task: <task-id> — <tiêu đề checkbox>
story: US-XX  ac: 1,2,4,9 (hoặc all)
branch: agent/<task-id>  base: <base-sha>  pr: <số | none>  phase: <phase hiện tại>
owner: <OWNER>  flatform: android
env: <tuỳ máy: lệnh chuẩn bị máy ảo cho check native; máy WSL có `listening-android` thì ghi `listening-android start`; bỏ dòng nếu không cần>
findings: <chỉ ở chế độ fix: dán nguyên mục findings của reviewer>
```

## Khi chạy trong herdr

Kiểm `echo $HERDR_ENV` trước khi giao worker đầu tiên. Khi `HERDR_ENV=1`, không dùng công cụ tạo subagent trong tiến trình (Agent/Task) cho worker hay reviewer: chủ dự án không thấy chúng, và `/clear` ở phiên điều phối làm mất dấu chúng.

Khi `HERDR_ENV=1` (phiên điều phối đang ở trong một pane herdr), worker và reviewer chạy thành phiên riêng trong pane riêng thay cho subagent trong tiến trình, để chủ dự án thấy và attach được từ danh sách agent của herdr. Vòng làm task giữ nguyên; chỉ cách giao việc và nhận kết quả đổi theo bảng dưới. Không có herdr thì dùng subagent như trên.

```bash
W=.agents/workflow-cache/<task-id>
H() { python3 scripts/agents/herdr_agent.py "$@"; }   # hàm, chạy được cả bash và zsh
```

| Bước | Lệnh |
| --- | --- |
| 2. Giao worker | Ghi brief vào `$W/worker-brief.txt`, rồi `H spawn --name ls-worker-<us> --role worker --brief-file $W/worker-brief.txt --result-file $W/worker-result.md` |
| 3. Đọc kết quả | `H wait --name ls-worker-<us> --result-file $W/worker-result.md`, chạy nền (worker có thể quá 10 phút); thông báo kết thúc mang kết quả |
| 4. Review vòng N | `spawn --name ls-review-<us>-rN --role reviewer ... --result-file $W/review-rN.md`, rồi `wait` như trên |
| 5. Sửa | Ghi brief `fix` vào `$W/fix-rN.txt`, `H send --name ls-worker-<us> --text-file $W/fix-rN.txt --result-file $W/worker-result-rN.md`, rồi `wait` |
| 9. Đóng | `H close --name <tên>` cho reviewer khi có verdict, cho worker khi task kết thúc hoặc dừng |

- `<us>` viết thường, ví dụ `us-24`. Helper chỉ đóng pane có tên bắt đầu bằng `ls-`, tức pane do runner tạo.
- Agent chạy với `--agent story-worker|story-reviewer --permission-mode auto` (Claude Code); Codex (`--kind codex`) và Google Antigravity (`--kind agy`) nhận lời dặn đọc tệp vai của mình.
- **Reviewer** (chủ dự án, 2026-12-26): gọi `--kind codex` trước; Codex hết hạn mức hoặc không chạy được thì `--kind agy`; cuối cùng mới `--kind claude`. Mỗi lần review thử lại từ Codex. Đổi loại giữa chừng thì đóng pane cũ, dùng lại đúng brief. Verdict chỉ tính khi tệp kết quả ghi đúng head.
- `wait` trả mã 0 và nội dung tệp kết quả, hoặc JSON: `blocked_ui` (mã 2: agent đang chờ duyệt hay hỏi; điều phối đọc câu hỏi trong pane và tự trả lời theo phương án mình đề xuất; chỉ hỏi chủ dự án các việc trong mục "Hỏi chủ dự án trước khi" của `AGENTS.md`), `no_result` (mã 4: agent dừng mà chưa ghi tệp; `send` nhắc ghi tệp một lần, lặp lại thì dừng như bước 3), `timeout` (mã 3).
- Ngoài lúc trả lời câu hỏi hoặc tìm lý do agent dừng, điều phối không đọc pane của agent (`agent read`); chỉ đọc tệp kết quả, đúng như quy tắc đọc ở trên.
- Đặt tiêu đề pane điều phối theo bước đang chạy: `herdr pane report-metadata "$HERDR_PANE_ID" --source ls-runner --title "US-24 <tên> · <bước>"`.

## Lease khi subagent chạy lâu

Lease 30 phút. Worker gia hạn qua mỗi `checkpoint` và `heartbeat` trước lệnh dài. Điều phối chạy `heartbeat --brief` trước khi giao việc, sau khi nhận kết quả, và trước `merge`. Mất lease (lệnh báo không còn lease) thì dừng ghi, chạy `status --brief`, không giành lại khi lease của phiên khác còn hạn.

## Lần lượt, không song song giữa các task

Mỗi lúc chỉ một task đang làm. State chỉ có một task active với một lease, backlog được xếp theo phụ thuộc, các story cùng sửa router, schema Drift và `lib/l10n/app_vi.arb`, và chỉ có một máy ảo cho integration test. Song song giữa task sẽ tốn thêm token cho xung đột và rebase. Những chỗ song song được giữ lại:

- Review và CI chạy cùng lúc (bước 4 và 7).
- Trong worker: chạy check host cùng lúc với build native khi máy đủ tài nguyên.

## Tham số

- `flatform=android|ios|both`, mặc định `android`, lưu cùng task và dùng lại khi `continue`.
- `max_tasks=N` (chỉ `auto`): dừng sạch sau N task đã merge. Bỏ trống là chạy hết phạm vi `release_scope`.

## Báo cáo cuối

Tối đa 10 dòng: các task đã merge (PR, head), task đang dừng và lý do, nợ kiểm chứng phát hành mới (iOS, máy thật), việc cần chủ dự án làm. Không dán kết quả của subagent nguyên văn.

Câu hỏi mở trong backlog không phải lý do dừng: worker dùng phương án đề xuất trong tài liệu và giá trị giữ chỗ theo `AGENTS.md`. Chỉ dừng khi một AC của task cần quyết định đó mới kiểm được.

## Không bao giờ

Merge bằng quyền admin, force-push `main`, bật auto-merge trễ, gửi store, tiêu tiền, đổi AC, ghi một check chưa chạy là đạt, giành lease còn hạn của phiên khác, hay sang bản phát hành ngoài `release_scope` khi chủ dự án chưa đổi nó.
