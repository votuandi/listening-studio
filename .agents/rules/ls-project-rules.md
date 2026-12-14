---
trigger: always_on
description: "Project contract for Listening Studio: authority order, where rules live, explicit-only runners."
---

# Listening Studio: quy tắc dự án

- Thứ tự thẩm quyền: yêu cầu hiện tại của chủ dự án, rồi `AGENTS.md`, rồi `docs/agents/rules.md`, rồi playbook. Skill bên ngoài (kể cả `flutter-*`, `dart-*`) chỉ là tham khảo.
- Trước khi viết hoặc review mã, đọc `docs/agents/rules.md` một lần mỗi phiên.
- Một story một nhánh, một PR. Chỉ đọc đúng tệp `docs/stories/US-XX.md` đang làm.
- Các skill `setup-repo`, `run-story-next`, `run-story-auto`, `regression-ios` chỉ chạy khi chủ dự án gọi đích danh. Một yêu cầu viết mã thông thường không cho phép tự merge, tự chạy hết backlog hay gửi store.
- Kiểm tra chạy qua `python3 scripts/agents/workflow.py run-check`; không ghi một kiểm tra chưa chạy là đạt.
- Không commit token, keystore, tệp ký, file model đã tải về. Không gửi nội dung bài nghe, transcript hay file âm thanh ra ngoài máy, kể cả trong log báo lỗi.
