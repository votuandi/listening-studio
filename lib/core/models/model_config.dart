/// Nơi đặt `manifest.json`. Địa chỉ dưới đây là giá trị giữ chỗ, chờ chủ dự án
/// chốt nơi host model; đổi khi build bằng
/// `--dart-define=MODEL_MANIFEST_URL=https://…/manifest.json`. Còn giá trị này thì
/// app báo lỗi thay vì tải; chỉ bản debug nhận http.
///
/// Định dạng manifest và cách đóng gói model: `docs/model-manifest.md`.
const modelManifestUrl = String.fromEnvironment(
  'MODEL_MANIFEST_URL',
  defaultValue: 'https://models.listening-studio.invalid/manifest.json',
);
