import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('vi')];

  /// Nhãn tab đầu tiên ở thanh điều hướng dưới
  ///
  /// In vi, this message translates to:
  /// **'Thư viện'**
  String get navLibrary;

  /// Nhãn tab thứ hai ở thanh điều hướng dưới
  ///
  /// In vi, this message translates to:
  /// **'Giọng đọc'**
  String get navVoices;

  /// Nhãn tab thứ ba ở thanh điều hướng dưới
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt'**
  String get navSettings;

  /// Dòng nhỏ phía trên tiêu đề màn Thư viện
  ///
  /// In vi, this message translates to:
  /// **'Chào mừng bạn,'**
  String get libraryGreeting;

  /// Tiêu đề màn Thư viện
  ///
  /// In vi, this message translates to:
  /// **'Thư viện bài nghe'**
  String get libraryTitle;

  /// Tiêu đề khi thư viện chưa có bài
  ///
  /// In vi, this message translates to:
  /// **'Chưa có bài nghe nào'**
  String get libraryEmptyTitle;

  /// Mô tả khi thư viện chưa có bài
  ///
  /// In vi, this message translates to:
  /// **'Tạo đoạn văn hoặc hội thoại đầu tiên.'**
  String get libraryEmptyMessage;

  /// Tiêu đề màn Giọng đọc
  ///
  /// In vi, this message translates to:
  /// **'Giọng đọc'**
  String get voicesTitle;

  /// Tiêu đề khi chưa tải gói giọng
  ///
  /// In vi, this message translates to:
  /// **'Chưa có giọng đọc nào'**
  String get voicesEmptyTitle;

  /// Mô tả khi chưa tải gói giọng
  ///
  /// In vi, this message translates to:
  /// **'Các giọng đọc sẽ hiện ở đây sau khi bạn tải gói giọng.'**
  String get voicesEmptyMessage;

  /// Tiêu đề màn Cài đặt
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt'**
  String get settingsTitle;

  /// Nút huỷ mặc định trong hộp thoại xác nhận
  ///
  /// In vi, this message translates to:
  /// **'Huỷ'**
  String get actionCancel;

  /// Nhãn trợ năng của nút đóng bảng trượt
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get actionClose;

  /// Nút lưu trong hộp thoại có ô nhập
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get actionSave;

  /// Nút thử lại khi một màn không tải được
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get actionRetry;

  /// Nút ở tab Cài đặt, chỉ có ở bản dev
  ///
  /// In vi, this message translates to:
  /// **'Xem component'**
  String get devComponentsOpen;

  /// Tiêu đề trang /dev/components, chỉ có ở bản dev
  ///
  /// In vi, this message translates to:
  /// **'Component dùng chung'**
  String get devComponentsTitle;

  /// Nhóm trong trang component
  ///
  /// In vi, this message translates to:
  /// **'Kiểu nút'**
  String get devButtonVariants;

  /// Nhóm trong trang component
  ///
  /// In vi, this message translates to:
  /// **'Cỡ nút'**
  String get devButtonSizes;

  /// Nhóm trong trang component
  ///
  /// In vi, this message translates to:
  /// **'Ô nhập'**
  String get devTextFields;

  /// Nhóm trong trang component
  ///
  /// In vi, this message translates to:
  /// **'Bảng trượt, hộp thoại, thông báo'**
  String get devOverlays;

  /// Nhóm trong trang component
  ///
  /// In vi, this message translates to:
  /// **'Trạng thái rỗng'**
  String get devEmptyState;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Nút chính'**
  String get devVariantPrimary;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Nút phụ nổi bật'**
  String get devVariantSecondary;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Nút thành công'**
  String get devVariantSuccess;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Nút nguy hiểm'**
  String get devVariantDanger;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Nút viền'**
  String get devVariantOutline;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Nút nền nhạt'**
  String get devVariantSoft;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Nút chữ'**
  String get devVariantGhost;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Nút bị tắt'**
  String get devButtonDisabled;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Cỡ lớn'**
  String get devSizeLarge;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Cỡ thường'**
  String get devSizeRegular;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Cỡ vừa'**
  String get devSizeMedium;

  /// Mẫu nút
  ///
  /// In vi, this message translates to:
  /// **'Cỡ nhỏ'**
  String get devSizeSmall;

  /// Mẫu ô nhập
  ///
  /// In vi, this message translates to:
  /// **'Ô thường'**
  String get devFieldNormal;

  /// Mẫu ô nhập
  ///
  /// In vi, this message translates to:
  /// **'Ô có lỗi'**
  String get devFieldError;

  /// Mẫu ô nhập
  ///
  /// In vi, this message translates to:
  /// **'Ô bị tắt'**
  String get devFieldDisabled;

  /// Mẫu ô nhập
  ///
  /// In vi, this message translates to:
  /// **'Ô nhiều dòng'**
  String get devFieldMultiline;

  /// Chữ gợi ý trong ô mẫu
  ///
  /// In vi, this message translates to:
  /// **'Nhập nội dung'**
  String get devFieldHint;

  /// Mẫu ô nhập
  ///
  /// In vi, this message translates to:
  /// **'Dòng giải thích dưới ô'**
  String get devFieldHelper;

  /// Lỗi mẫu
  ///
  /// In vi, this message translates to:
  /// **'Không được để trống'**
  String get devFieldErrorText;

  /// Nút mở mẫu
  ///
  /// In vi, this message translates to:
  /// **'Mở bảng trượt'**
  String get devOpenSheet;

  /// Nút mở mẫu
  ///
  /// In vi, this message translates to:
  /// **'Mở hộp thoại xác nhận'**
  String get devOpenConfirm;

  /// Nút mở mẫu
  ///
  /// In vi, this message translates to:
  /// **'Mở hộp thoại xoá'**
  String get devOpenDestructive;

  /// Nút mở mẫu
  ///
  /// In vi, this message translates to:
  /// **'Hiện thông báo'**
  String get devOpenToast;

  /// Nút mở mẫu
  ///
  /// In vi, this message translates to:
  /// **'Hiện thông báo có nút'**
  String get devOpenToastAction;

  /// Tiêu đề dùng trong các mẫu
  ///
  /// In vi, this message translates to:
  /// **'Tiêu đề mẫu'**
  String get devSampleTitle;

  /// Nội dung dùng trong các mẫu
  ///
  /// In vi, this message translates to:
  /// **'Nội dung mẫu để xem chữ, màu và khoảng cách.'**
  String get devSampleMessage;

  /// Nút dùng trong các mẫu
  ///
  /// In vi, this message translates to:
  /// **'Đồng ý'**
  String get devSampleConfirm;

  /// Nội dung thông báo mẫu
  ///
  /// In vi, this message translates to:
  /// **'Đây là thông báo mẫu'**
  String get devSampleToast;

  /// Nút ở tab Cài đặt, chỉ có ở bản dev
  ///
  /// In vi, this message translates to:
  /// **'Xem database'**
  String get devDatabaseOpen;

  /// Tiêu đề trang /dev/db, chỉ có ở bản dev
  ///
  /// In vi, this message translates to:
  /// **'Database'**
  String get devDatabaseTitle;

  /// Số bản ghi của một bảng
  ///
  /// In vi, this message translates to:
  /// **'{count} bản ghi'**
  String devDatabaseRows(int count);

  /// Nút thêm một đoạn văn và một hội thoại mẫu
  ///
  /// In vi, this message translates to:
  /// **'Seed dữ liệu mẫu'**
  String get devDatabaseSeed;

  /// Thông báo sau khi thêm dữ liệu mẫu
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm 1 đoạn văn và 1 hội thoại'**
  String get devDatabaseSeeded;

  /// Thông báo khi thêm dữ liệu mẫu bị lỗi
  ///
  /// In vi, this message translates to:
  /// **'Không thêm được dữ liệu mẫu'**
  String get devDatabaseSeedFailed;

  /// Tiêu đề khi mở hoặc đọc database bị lỗi
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được database'**
  String get devDatabaseErrorTitle;

  /// Hướng dẫn khi mở hoặc đọc database bị lỗi
  ///
  /// In vi, this message translates to:
  /// **'Thử lại hoặc cài lại bản dev.'**
  String get devDatabaseErrorMessage;

  /// Nút bỏ qua phần giới thiệu để tới màn chọn gói giọng
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua'**
  String get onboardingSkip;

  /// Nút sang bước giới thiệu tiếp theo
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get onboardingNext;

  /// Nhãn trợ năng của dãy chấm chỉ bước
  ///
  /// In vi, this message translates to:
  /// **'Bước {step} trên {total}'**
  String onboardingStep(int step, int total);

  /// Tiêu đề màn giới thiệu 1
  ///
  /// In vi, this message translates to:
  /// **'Tạo bài nghe tiếng Anh trong 1 phút'**
  String get onboardingCreateTitle;

  /// Mô tả màn giới thiệu 1
  ///
  /// In vi, this message translates to:
  /// **'Gõ hoặc import đoạn văn, hội thoại 2–4 người. App đọc bằng giọng AI chạy ngay trên máy, không cần mạng.'**
  String get onboardingCreateMessage;

  /// Tiêu đề màn giới thiệu 2
  ///
  /// In vi, this message translates to:
  /// **'Đúng cấu trúc đề thi của bạn'**
  String get onboardingExamTitle;

  /// Mô tả màn giới thiệu 2
  ///
  /// In vi, this message translates to:
  /// **'Chỉnh tốc độ, khoảng nghỉ và số lần phát, rồi xuất file âm thanh kèm transcript để dùng trên lớp.'**
  String get onboardingExamMessage;

  /// Câu thoại trong hình minh hoạ, giữ tiếng Anh
  ///
  /// In vi, this message translates to:
  /// **'Good morning! How can I help you?'**
  String get onboardingSampleLineA;

  /// Câu thoại trong hình minh hoạ, giữ tiếng Anh
  ///
  /// In vi, this message translates to:
  /// **'I\'d like to book a room, please.'**
  String get onboardingSampleLineB;

  /// Thẻ trong hình minh hoạ màn giới thiệu 2
  ///
  /// In vi, this message translates to:
  /// **'Phát 2 lần'**
  String get onboardingSampleRepeat;

  /// Thẻ trong hình minh hoạ màn giới thiệu 2
  ///
  /// In vi, this message translates to:
  /// **'Nghỉ 5 giây giữa các câu'**
  String get onboardingSamplePause;

  /// Thẻ trong hình minh hoạ màn giới thiệu 2
  ///
  /// In vi, this message translates to:
  /// **'MP3 và transcript'**
  String get onboardingSampleExport;

  /// Nút mở màn chọn gói khi chưa có giọng
  ///
  /// In vi, this message translates to:
  /// **'Tải giọng đọc'**
  String get voicesDownload;

  /// Gói đang dùng và số giọng
  ///
  /// In vi, this message translates to:
  /// **'Gói {pack} · {count} giọng · offline'**
  String voicesSubtitle(String pack, int count);

  /// Nhãn ô nhập câu nghe thử
  ///
  /// In vi, this message translates to:
  /// **'Câu thử'**
  String get voicesSampleLabel;

  /// Câu tiếng Anh điền sẵn trong ô Câu thử
  ///
  /// In vi, this message translates to:
  /// **'Hello, I\'m Emma. Welcome to today\'s listening lesson.'**
  String get voicesSampleText;

  /// Chip bỏ mọi bộ lọc giọng
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get voicesFilterAll;

  /// Chip lọc giọng Anh-Mỹ
  ///
  /// In vi, this message translates to:
  /// **'Mỹ'**
  String get voicesFilterUs;

  /// Chip lọc giọng Anh-Anh
  ///
  /// In vi, this message translates to:
  /// **'Anh'**
  String get voicesFilterUk;

  /// Giới tính của giọng, dùng cho cả chip lọc
  ///
  /// In vi, this message translates to:
  /// **'Nữ'**
  String get voicesFemale;

  /// Giới tính của giọng, dùng cho cả chip lọc
  ///
  /// In vi, this message translates to:
  /// **'Nam'**
  String get voicesMale;

  /// Tiêu đề nhóm giọng có ★
  ///
  /// In vi, this message translates to:
  /// **'Yêu thích'**
  String get voicesFavorites;

  /// Tiêu đề nhóm giọng Anh-Anh
  ///
  /// In vi, this message translates to:
  /// **'Anh-Anh (UK)'**
  String get voicesGroupUk;

  /// Tiêu đề nhóm giọng Anh-Mỹ
  ///
  /// In vi, this message translates to:
  /// **'Anh-Mỹ (US)'**
  String get voicesGroupUs;

  /// Vùng của giọng, đứng sau giới tính
  ///
  /// In vi, this message translates to:
  /// **'Anh-Anh'**
  String get voicesAccentUk;

  /// Vùng của giọng, đứng sau giới tính
  ///
  /// In vi, this message translates to:
  /// **'Anh-Mỹ'**
  String get voicesAccentUs;

  /// Dòng phụ dưới tên giọng
  ///
  /// In vi, this message translates to:
  /// **'{gender} · {accent}'**
  String voicesVoiceDetail(String gender, String accent);

  /// Khi bộ lọc loại hết các giọng của gói
  ///
  /// In vi, this message translates to:
  /// **'Không có giọng nào khớp bộ lọc'**
  String get voicesNoMatch;

  /// Nhãn nút ★
  ///
  /// In vi, this message translates to:
  /// **'Yêu thích {name}'**
  String voicesFavorite(String name);

  /// Nhãn nút nghe thử
  ///
  /// In vi, this message translates to:
  /// **'Nghe {name}'**
  String voicesPlay(String name);

  /// Nhãn nút dừng khi đang tạo hoặc đang phát
  ///
  /// In vi, this message translates to:
  /// **'Dừng {name}'**
  String voicesStop(String name);

  /// Lỗi khi trình phát không phát được câu thử
  ///
  /// In vi, this message translates to:
  /// **'Không phát được giọng đọc, thử lại'**
  String get voicesPlayFailed;

  /// Bấm nghe một câu của bài khi máy chưa có gói giọng nào
  ///
  /// In vi, this message translates to:
  /// **'Chưa có giọng đọc. Hãy tải gói giọng ở tab Giọng đọc.'**
  String get previewNoPack;

  /// Bấm nghe một câu của bài khi người đọc chưa có giọng
  ///
  /// In vi, this message translates to:
  /// **'Chưa gán xong giọng, thử lại sau giây lát'**
  String get previewNoVoice;

  /// Nhãn nút nghe một lượt thoại
  ///
  /// In vi, this message translates to:
  /// **'Nghe lượt {number}'**
  String previewPlayTurn(int number);

  /// Nhãn nút dừng khi lượt thoại đang tạo hoặc đang phát
  ///
  /// In vi, this message translates to:
  /// **'Dừng lượt {number}'**
  String previewStopTurn(int number);

  /// Nhãn nút nghe một câu của đoạn văn
  ///
  /// In vi, this message translates to:
  /// **'Nghe câu {number}'**
  String previewPlaySentence(int number);

  /// Nhãn nút dừng khi câu đang tạo hoặc đang phát
  ///
  /// In vi, this message translates to:
  /// **'Dừng câu {number}'**
  String previewStopSentence(int number);

  /// Tiêu đề màn chọn gói giọng
  ///
  /// In vi, this message translates to:
  /// **'Chọn gói giọng đọc'**
  String get voicePackTitle;

  /// Dòng dưới tiêu đề màn chọn gói khi mở từ Thư viện
  ///
  /// In vi, this message translates to:
  /// **'Có thể đổi sau trong Cài đặt'**
  String get voicePackSubtitle;

  /// Dòng dưới tiêu đề màn chọn gói trong lần mở đầu
  ///
  /// In vi, this message translates to:
  /// **'Bước 3/3 · có thể đổi sau trong Cài đặt'**
  String get voicePackSubtitleOnboarding;

  /// Tên gói giọng Kokoro
  ///
  /// In vi, this message translates to:
  /// **'Chuẩn'**
  String get voicePackStandard;

  /// Mô tả gói Chuẩn
  ///
  /// In vi, this message translates to:
  /// **'Giọng tự nhiên, rõ chữ. Hợp cho đề thi Cambridge, IELTS.'**
  String get voicePackStandardMessage;

  /// Tên gói giọng Kitten
  ///
  /// In vi, this message translates to:
  /// **'Nhẹ'**
  String get voicePackLight;

  /// Mô tả gói Nhẹ
  ///
  /// In vi, this message translates to:
  /// **'Tải nhanh, chạy mượt trên máy RAM thấp.'**
  String get voicePackLightMessage;

  /// Dung lượng gói giọng
  ///
  /// In vi, this message translates to:
  /// **'~{size} MB'**
  String voicePackSize(int size);

  /// Số giọng trong gói
  ///
  /// In vi, this message translates to:
  /// **'{count} giọng'**
  String voicePackVoices(int count);

  /// Gói chỉ có giọng Anh-Mỹ
  ///
  /// In vi, this message translates to:
  /// **'Mỹ'**
  String get voicePackAccentUs;

  /// Gói có giọng Anh-Mỹ và Anh-Anh
  ///
  /// In vi, this message translates to:
  /// **'Mỹ + Anh'**
  String get voicePackAccentBoth;

  /// Nhãn trên gói Nhẹ khi máy có ít RAM
  ///
  /// In vi, this message translates to:
  /// **'Đề xuất cho máy của bạn'**
  String get voicePackRecommended;

  /// Nút phát câu mẫu của gói giọng
  ///
  /// In vi, this message translates to:
  /// **'Nghe mẫu'**
  String get voicePackPlaySample;

  /// Nút dừng câu mẫu đang phát
  ///
  /// In vi, this message translates to:
  /// **'Dừng'**
  String get voicePackStopSample;

  /// Thông báo khi phát câu mẫu bị lỗi
  ///
  /// In vi, this message translates to:
  /// **'Không phát được câu mẫu'**
  String get voicePackSampleFailed;

  /// Phần in đậm của ô thông tin mạng
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng Wi-Fi.'**
  String get voicePackWifiTitle;

  /// Phần in đậm của ô thông tin mạng
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng dữ liệu di động.'**
  String get voicePackMobileTitle;

  /// Phần in đậm của ô thông tin mạng
  ///
  /// In vi, this message translates to:
  /// **'Chưa có mạng.'**
  String get voicePackOfflineTitle;

  /// Nội dung ô thông tin mạng
  ///
  /// In vi, this message translates to:
  /// **'Gói giọng chỉ tải một lần, sau đó app chạy hoàn toàn offline.'**
  String get voicePackNetworkMessage;

  /// Nút tải gói đang chọn
  ///
  /// In vi, this message translates to:
  /// **'Tải gói {pack} · {size} MB'**
  String voicePackDownload(String pack, int size);

  /// Nút bỏ qua bước tải gói giọng
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get voicePackLater;

  /// Tiêu đề cảnh báo khi tải bằng dữ liệu di động
  ///
  /// In vi, this message translates to:
  /// **'Tải khoảng {size}MB qua 4G?'**
  String voicePackMobileDialogTitle(int size);

  /// Nội dung cảnh báo khi tải bằng dữ liệu di động
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang dùng dữ liệu di động. Có thể chờ Wi-Fi để tải miễn phí.'**
  String get voicePackMobileDialogMessage;

  /// Nút chờ có Wi-Fi rồi mới tải
  ///
  /// In vi, this message translates to:
  /// **'Chờ Wi-Fi'**
  String get voicePackMobileDialogWait;

  /// Nút tải luôn bằng dữ liệu di động
  ///
  /// In vi, this message translates to:
  /// **'Tải ngay'**
  String get voicePackMobileDialogNow;

  /// Banner ở Thư viện khi chưa có gói giọng
  ///
  /// In vi, this message translates to:
  /// **'Chưa có giọng đọc'**
  String get voicePackMissing;

  /// Hành động trong banner chưa có giọng đọc
  ///
  /// In vi, this message translates to:
  /// **'Tải ngay'**
  String get voicePackMissingAction;

  /// Chip ở Thư viện khi đã chọn tải nhưng chưa bắt đầu
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ tải gói {pack}'**
  String voicePackQueued(String pack);

  /// Chip ở Thư viện khi chờ Wi-Fi
  ///
  /// In vi, this message translates to:
  /// **'Chờ Wi-Fi để tải gói {pack}'**
  String voicePackQueuedWifi(String pack);

  /// Chip tiến trình tải ở Thư viện
  ///
  /// In vi, this message translates to:
  /// **'Đang tải giọng đọc {percent}%'**
  String voicePackDownloading(int percent);

  /// Chip ở Thư viện khi chưa có mạng
  ///
  /// In vi, this message translates to:
  /// **'Chờ mạng để tải gói {pack}'**
  String voicePackQueuedNetwork(String pack);

  /// Dòng phụ của thẻ tiến trình tải
  ///
  /// In vi, this message translates to:
  /// **'Gói {pack} · {received} / {total} MB'**
  String voicePackDownloadedSize(String pack, int received, int total);

  /// Dòng phụ của thẻ tiến trình khi chưa biết dung lượng
  ///
  /// In vi, this message translates to:
  /// **'Gói {pack}'**
  String voicePackDownloadName(String pack);

  /// Thời gian tải còn lại
  ///
  /// In vi, this message translates to:
  /// **'còn khoảng {minutes} phút'**
  String voicePackMinutesLeft(int minutes);

  /// Thời gian tải còn lại khi gần xong
  ///
  /// In vi, this message translates to:
  /// **'còn dưới 1 phút'**
  String get voicePackLessThanMinuteLeft;

  /// Lý do tạm dừng khi máy chỉ có dữ liệu di động
  ///
  /// In vi, this message translates to:
  /// **'cần Wi-Fi'**
  String get voicePackNeedsWifi;

  /// Tiêu đề thẻ tải khi mất mạng
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng – chờ mạng'**
  String get voicePackPausedNetwork;

  /// Tiêu đề thẻ tải khi giáo viên bấm tạm dừng
  ///
  /// In vi, this message translates to:
  /// **'Đã tạm dừng tải'**
  String get voicePackPaused;

  /// Nhãn nút tạm dừng
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng tải'**
  String get voicePackPause;

  /// Nhãn nút tải tiếp
  ///
  /// In vi, this message translates to:
  /// **'Tải tiếp'**
  String get voicePackResume;

  /// Tiêu đề thẻ khi đang kiểm và giải nén gói
  ///
  /// In vi, this message translates to:
  /// **'Đang cài giọng đọc'**
  String get voicePackInstalling;

  /// Nút tải lại sau khi lỗi
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get voicePackRetry;

  /// Lỗi khi tệp tải về sai SHA256
  ///
  /// In vi, this message translates to:
  /// **'File tải về bị hỏng, thử lại'**
  String get voicePackCorrupted;

  /// Lỗi khi máy không đủ dung lượng trống
  ///
  /// In vi, this message translates to:
  /// **'Máy thiếu chỗ. Cần thêm {size} MB trống để tải gói {pack}.'**
  String voicePackNotEnoughSpace(int size, String pack);

  /// Lỗi khi không kết nối được máy chủ
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải được giọng đọc. Kiểm tra mạng rồi thử lại.'**
  String get voicePackConnectionFailed;

  /// Lỗi khi bản build còn địa chỉ manifest giữ chỗ hoặc không phải https
  ///
  /// In vi, this message translates to:
  /// **'Bản app này chưa có nơi tải giọng đọc. Hãy cập nhật app.'**
  String get voicePackNotConfigured;

  /// Lỗi khi không ghi được gói vào máy
  ///
  /// In vi, this message translates to:
  /// **'Không cài được giọng đọc, thử lại'**
  String get voicePackInstallFailed;

  /// Thông báo khi tải và cài xong gói giọng
  ///
  /// In vi, this message translates to:
  /// **'Đã sẵn sàng {count} giọng đọc'**
  String voicePackReady(int count);

  /// Tiêu đề thông báo hệ thống khi đang tải
  ///
  /// In vi, this message translates to:
  /// **'Listening Studio đang tải giọng đọc'**
  String get voicePackNotification;

  /// Mô tả khi thư viện chưa có bài và đang tải giọng
  ///
  /// In vi, this message translates to:
  /// **'Tạo bài nghe đầu tiên. Bạn có thể soạn đoạn văn hoặc hội thoại ngay trong lúc giọng đọc đang tải.'**
  String get libraryEmptyDownloadingMessage;

  /// Nút mở mẫu
  ///
  /// In vi, this message translates to:
  /// **'Mở hộp thoại hai lựa chọn'**
  String get devOpenChoice;

  /// Nút dùng trong các mẫu
  ///
  /// In vi, this message translates to:
  /// **'Lựa chọn khác'**
  String get devSampleSecondary;

  /// Nút ở tab Cài đặt và tiêu đề trang /dev/textprep, chỉ có ở bản dev
  ///
  /// In vi, this message translates to:
  /// **'Thử chuẩn hoá văn bản'**
  String get devTextPrepOpen;

  /// Nhãn ô nhập ở trang /dev/textprep
  ///
  /// In vi, this message translates to:
  /// **'Văn bản tiếng Anh'**
  String get devTextPrepInput;

  /// Nhãn nút nghe thử một câu
  ///
  /// In vi, this message translates to:
  /// **'Nghe câu {index}'**
  String devTextPrepPlay(int index);

  /// Nút ở tab Cài đặt, chỉ có ở bản dev
  ///
  /// In vi, this message translates to:
  /// **'Thử giọng đọc'**
  String get devTtsOpen;

  /// Tiêu đề trang /dev/tts, chỉ có ở bản dev
  ///
  /// In vi, this message translates to:
  /// **'Thử giọng đọc'**
  String get devTtsTitle;

  /// Nhãn ô nhập ở trang /dev/tts
  ///
  /// In vi, this message translates to:
  /// **'Câu tiếng Anh'**
  String get devTtsText;

  /// Nhãn ô chọn giọng ở trang /dev/tts
  ///
  /// In vi, this message translates to:
  /// **'Giọng'**
  String get devTtsVoice;

  /// Nút sinh và phát câu đã nhập
  ///
  /// In vi, this message translates to:
  /// **'Đọc'**
  String get devTtsSpeak;

  /// Nút Đọc khi đang sinh giọng
  ///
  /// In vi, this message translates to:
  /// **'Đang tạo…'**
  String get devTtsSpeaking;

  /// Số đo sau khi đọc một câu
  ///
  /// In vi, this message translates to:
  /// **'Tạo trong {elapsed} ms, dài {duration} ms, RTF {rtf}'**
  String devTtsMetrics(int elapsed, int duration, String rtf);

  /// Lỗi khi trình phát không mở được câu vừa tạo
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo xong nhưng không phát được'**
  String get devTtsPlayFailed;

  /// Nút sinh liên tục nhiều câu
  ///
  /// In vi, this message translates to:
  /// **'Stress test {count} câu'**
  String devTtsStress(int count);

  /// Tiến độ stress test
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo {done}/{count} câu'**
  String devTtsStressProgress(int done, int count);

  /// Stress test chạy hết
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo đủ {count} câu'**
  String devTtsStressDone(int count);

  /// Stress test bị huỷ trước câu index
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ ở câu {index}/{count}'**
  String devTtsCancelled(int index, int count);

  /// Dòng kéo thả được trong lúc stress test
  ///
  /// In vi, this message translates to:
  /// **'Câu {index}'**
  String devTtsRow(int index);

  /// Lỗi khi văn bản rỗng hoặc chỉ có ký hiệu
  ///
  /// In vi, this message translates to:
  /// **'Chưa có chữ nào để đọc'**
  String get ttsNothingToRead;

  /// Lỗi khi câu có từ không có cách đọc
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được: {words}'**
  String ttsUnreadableWords(String words);

  /// Câu vẫn được đọc nhưng có từ đọc đoán hoặc không đọc được
  ///
  /// In vi, this message translates to:
  /// **'Từ lạ, hãy nghe lại: {words}'**
  String ttsUnknownWords(String words);

  /// Lỗi khi câu vượt giới hạn của model
  ///
  /// In vi, this message translates to:
  /// **'Câu quá dài, hãy tách thành nhiều câu'**
  String get ttsTextTooLong;

  /// Lỗi khi gói giọng chưa tải về
  ///
  /// In vi, this message translates to:
  /// **'Chưa cài gói có giọng này'**
  String get ttsVoiceUnavailable;

  /// Tác vụ đọc bị huỷ
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ'**
  String get ttsCancelled;

  /// Lỗi khi model không nạp hoặc không chạy được
  ///
  /// In vi, this message translates to:
  /// **'Không tạo được giọng đọc, thử lại'**
  String get ttsFailed;

  /// Tiêu đề màn quản lý gói và mục ở Cài đặt
  ///
  /// In vi, this message translates to:
  /// **'Gói giọng đọc'**
  String get packsTitle;

  /// Dòng phụ của packsTitle
  ///
  /// In vi, this message translates to:
  /// **'Tải, cập nhật hoặc xoá model'**
  String get packsSubtitle;

  /// Thẻ dung lượng
  ///
  /// In vi, this message translates to:
  /// **'Dung lượng app đang dùng'**
  String get packsStorageTitle;

  /// Dung lượng đo từ đĩa
  ///
  /// In vi, this message translates to:
  /// **'{size} MB'**
  String packsSizeMb(int size);

  /// Chú thích của thanh dung lượng
  ///
  /// In vi, this message translates to:
  /// **'Giọng đọc {size} MB'**
  String packsStorageVoices(int size);

  /// Chú thích của thanh dung lượng
  ///
  /// In vi, this message translates to:
  /// **'Cache audio {size} MB'**
  String packsStorageCache(int size);

  /// Nhãn của gói đang dùng để đọc
  ///
  /// In vi, this message translates to:
  /// **'Mặc định'**
  String get packsDefault;

  /// Trong dòng chi tiết của gói chưa có trên máy
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải'**
  String get packsNotInstalled;

  /// Phiên bản gói đã cài
  ///
  /// In vi, this message translates to:
  /// **'Bản {version}'**
  String packsVersion(String version);

  /// Nút tải gói chưa có
  ///
  /// In vi, this message translates to:
  /// **'Tải'**
  String get packsDownload;

  /// Nút của gói đã cài mà chưa phải mặc định
  ///
  /// In vi, this message translates to:
  /// **'Đặt làm mặc định'**
  String get packsSetDefault;

  /// Hộp thoại đổi gói mặc định
  ///
  /// In vi, this message translates to:
  /// **'Đặt gói {pack} làm mặc định?'**
  String packsSetDefaultDialogTitle(String pack);

  /// Hộp thoại đổi gói mặc định
  ///
  /// In vi, this message translates to:
  /// **'Bài nghe đã gán giọng của gói {from} sẽ được đọc bằng giọng tương đương của gói {to}. Giọng đã gán vẫn được giữ: đổi lại gói {from} là về đúng giọng cũ.'**
  String packsSetDefaultDialogMessage(String from, String to);

  /// Nút xác nhận đổi gói mặc định
  ///
  /// In vi, this message translates to:
  /// **'Đổi gói'**
  String get packsSetDefaultConfirm;

  /// Máy chủ có phiên bản mới hơn bản đang cài
  ///
  /// In vi, this message translates to:
  /// **'Có bản mới {version}'**
  String packsUpdateAvailable(String version);

  /// Nút tải phiên bản mới của gói
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật'**
  String get packsUpdate;

  /// Nút xoá gói và nút xác nhận
  ///
  /// In vi, this message translates to:
  /// **'Xoá gói'**
  String get packsDelete;

  /// Hộp thoại xoá gói
  ///
  /// In vi, this message translates to:
  /// **'Xoá gói {pack}?'**
  String packsDeleteDialogTitle(String pack);

  /// Xoá gói không phải mặc định
  ///
  /// In vi, this message translates to:
  /// **'Muốn dùng lại gói này thì phải tải lại.'**
  String get packsDeleteMessage;

  /// Xoá gói mặc định khi còn gói khác
  ///
  /// In vi, this message translates to:
  /// **'Đây là gói mặc định. App sẽ chuyển sang gói {other}, bài nghe đã gán giọng của gói {pack} được đọc bằng giọng tương đương. Giọng đã gán vẫn được giữ cho khi bạn dùng lại gói {pack}.'**
  String packsDeleteDefaultMessage(String other, String pack);

  /// Xoá gói cuối cùng
  ///
  /// In vi, this message translates to:
  /// **'Đây là gói duy nhất trên máy. Chưa tải lại thì không nghe thử và không tạo bài nghe được. Nếu bạn cài gói khác, bài nghe được đọc bằng giọng tương đương; giọng đã gán vẫn được giữ.'**
  String get packsDeleteLastMessage;

  /// Thông báo lỗi
  ///
  /// In vi, this message translates to:
  /// **'Không xoá được gói, thử lại'**
  String get packsDeleteFailed;

  /// Nút khi chưa đo xong dung lượng
  ///
  /// In vi, this message translates to:
  /// **'Xoá cache audio'**
  String get cacheClear;

  /// Nút xoá cache
  ///
  /// In vi, this message translates to:
  /// **'Xoá cache audio ({size} MB)'**
  String cacheClearSize(int size);

  /// Hộp thoại xoá cache
  ///
  /// In vi, this message translates to:
  /// **'Xoá cache audio?'**
  String get cacheClearDialogTitle;

  /// Hộp thoại xoá cache
  ///
  /// In vi, this message translates to:
  /// **'Các câu đã tạo phải tạo lại khi bạn mở bài nghe. Bài nghe và file đã lưu ra máy vẫn giữ nguyên.'**
  String get cacheClearDialogMessage;

  /// Nút xác nhận xoá cache
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get cacheClearConfirm;

  /// Thông báo lỗi
  ///
  /// In vi, this message translates to:
  /// **'Không xoá được cache audio, thử lại'**
  String get cacheClearFailed;

  /// Nút ở Thư viện trống
  ///
  /// In vi, this message translates to:
  /// **'Tạo bài nghe đầu tiên'**
  String get libraryCreateFirst;

  /// Tiêu đề đặt sẵn cho bài mới, ví dụ Bài nghe 14/12 – 1
  ///
  /// In vi, this message translates to:
  /// **'Bài nghe {date} – {number}'**
  String libraryDefaultTitle(String date, int number);

  /// Lỗi khi ghi bài mới vào máy
  ///
  /// In vi, this message translates to:
  /// **'Không tạo được bài nghe, thử lại'**
  String get libraryCreateFailed;

  /// Tiêu đề khi không đọc được dữ liệu
  ///
  /// In vi, this message translates to:
  /// **'Không mở được thư viện'**
  String get libraryErrorTitle;

  /// Mô tả khi không đọc được dữ liệu, dùng cả ở màn soạn
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được dữ liệu trên máy. Hãy thử lại.'**
  String get libraryErrorMessage;

  /// Gợi ý trong ô tìm theo tiêu đề
  ///
  /// In vi, this message translates to:
  /// **'Tìm bài nghe…'**
  String get librarySearchHint;

  /// Nhãn nút xoá chữ trong ô tìm
  ///
  /// In vi, this message translates to:
  /// **'Xoá từ khoá'**
  String get librarySearchClear;

  /// Chip hiện mọi loại bài
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get libraryFilterAll;

  /// Loại bài một người đọc
  ///
  /// In vi, this message translates to:
  /// **'Đoạn văn'**
  String get projectTypePassage;

  /// Loại bài nhiều nhân vật
  ///
  /// In vi, this message translates to:
  /// **'Hội thoại'**
  String get projectTypeDialogue;

  /// Số bài đang hiện
  ///
  /// In vi, this message translates to:
  /// **'{count} bài nghe'**
  String libraryCount(int count);

  /// Nhãn trợ năng của nút sắp xếp
  ///
  /// In vi, this message translates to:
  /// **'Sắp xếp: {order}'**
  String librarySortLabel(String order);

  /// Thứ tự: sửa gần nhất nằm trên
  ///
  /// In vi, this message translates to:
  /// **'Mới sửa'**
  String get librarySortEdited;

  /// Thứ tự: theo tiêu đề
  ///
  /// In vi, this message translates to:
  /// **'Tên A–Z'**
  String get librarySortTitle;

  /// Thứ tự: tạo gần nhất nằm trên
  ///
  /// In vi, this message translates to:
  /// **'Mới tạo'**
  String get librarySortCreated;

  /// Khi từ khoá hoặc bộ lọc loại hết các bài
  ///
  /// In vi, this message translates to:
  /// **'Không có bài nghe nào khớp'**
  String get libraryNoMatch;

  /// Dòng phụ trên thẻ đoạn văn, thời lượng là ước tính
  ///
  /// In vi, this message translates to:
  /// **'Đoạn văn · {words} từ · ~{duration}'**
  String libraryPassageDetail(int words, String duration);

  /// Dòng phụ trên thẻ hội thoại, thời lượng là ước tính
  ///
  /// In vi, this message translates to:
  /// **'Hội thoại · {characters} nhân vật · ~{duration}'**
  String libraryDialogueDetail(int characters, String duration);

  /// Sửa chưa tới một phút trước
  ///
  /// In vi, this message translates to:
  /// **'Sửa vừa xong'**
  String get libraryEditedNow;

  /// Sửa trong vòng một giờ
  ///
  /// In vi, this message translates to:
  /// **'Sửa {minutes} phút trước'**
  String libraryEditedMinutes(int minutes);

  /// Sửa trong ngày hôm nay
  ///
  /// In vi, this message translates to:
  /// **'Sửa {hours} giờ trước'**
  String libraryEditedHours(int hours);

  /// Sửa vào ngày hôm qua
  ///
  /// In vi, this message translates to:
  /// **'Sửa hôm qua'**
  String get libraryEditedYesterday;

  /// Sửa trước hôm qua, date dạng 12/12 hoặc 12/12/2025
  ///
  /// In vi, this message translates to:
  /// **'Sửa {date}'**
  String libraryEditedOn(String date);

  /// Trạng thái: bài chưa có âm thanh
  ///
  /// In vi, this message translates to:
  /// **'Chưa tạo audio'**
  String get audioStatusNotCreated;

  /// Trạng thái: âm thanh khớp với nội dung
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo'**
  String get audioStatusReady;

  /// Nút nghe trên thẻ bài
  ///
  /// In vi, this message translates to:
  /// **'Nghe {title}'**
  String libraryPlay(String title);

  /// Trạng thái: nội dung đã sửa sau khi tạo âm thanh
  ///
  /// In vi, this message translates to:
  /// **'Cần tạo lại'**
  String get audioStatusStale;

  /// Tiêu đề bảng chọn loại bài, cũng là nhãn nút ＋
  ///
  /// In vi, this message translates to:
  /// **'Tạo bài nghe mới'**
  String get newProjectTitle;

  /// Dòng phụ của bảng chọn loại bài
  ///
  /// In vi, this message translates to:
  /// **'Chọn loại bài nghe'**
  String get newProjectSubtitle;

  /// Mô tả lựa chọn Đoạn văn
  ///
  /// In vi, this message translates to:
  /// **'Một người đọc. Gõ tay hoặc import .txt, .docx'**
  String get newProjectPassageDescription;

  /// Mô tả lựa chọn Hội thoại
  ///
  /// In vi, this message translates to:
  /// **'2–4 nhân vật. Thêm từng lượt hoặc import Excel'**
  String get newProjectDialogueDescription;

  /// Tiêu đề màn soạn đoạn văn
  ///
  /// In vi, this message translates to:
  /// **'Soạn đoạn văn'**
  String get editorPassageTitle;

  /// Tiêu đề màn soạn hội thoại
  ///
  /// In vi, this message translates to:
  /// **'Soạn hội thoại'**
  String get editorDialogueTitle;

  /// Nhãn ô tiêu đề bài
  ///
  /// In vi, this message translates to:
  /// **'Tiêu đề'**
  String get editorTitleLabel;

  /// Lỗi khi xoá hết tiêu đề
  ///
  /// In vi, this message translates to:
  /// **'Tiêu đề không được để trống'**
  String get editorTitleEmpty;

  /// Lỗi khi ghi tiêu đề vào máy
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được tiêu đề, hãy sửa lại'**
  String get editorTitleNotSaved;

  /// Chữ trên nút + ở dải chip nhân vật
  ///
  /// In vi, this message translates to:
  /// **'Nhân vật'**
  String get characterAdd;

  /// Nhãn trợ năng của nút + Nhân vật
  ///
  /// In vi, this message translates to:
  /// **'Thêm nhân vật'**
  String get characterAddTooltip;

  /// Mục trong bảng của một nhân vật
  ///
  /// In vi, this message translates to:
  /// **'Đổi tên'**
  String get characterRename;

  /// Mục trong bảng của một nhân vật, cũng là nút xác nhận xoá
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get characterDelete;

  /// Vì sao mục Xoá bị tắt
  ///
  /// In vi, this message translates to:
  /// **'Hội thoại cần ít nhất {min} nhân vật'**
  String characterDeleteMinimum(int min);

  /// Tiêu đề hộp thoại đổi tên
  ///
  /// In vi, this message translates to:
  /// **'Đổi tên nhân vật'**
  String get characterRenameTitle;

  /// Nhãn ô nhập tên
  ///
  /// In vi, this message translates to:
  /// **'Tên nhân vật'**
  String get characterNameLabel;

  /// Số ký tự đã gõ, dưới ô nhập tên
  ///
  /// In vi, this message translates to:
  /// **'{count}/{max} ký tự'**
  String characterNameLength(int count, int max);

  /// Lỗi khi xoá hết tên
  ///
  /// In vi, this message translates to:
  /// **'Tên không được để trống'**
  String get characterNameEmpty;

  /// Lỗi khi tên quá dài
  ///
  /// In vi, this message translates to:
  /// **'Tên dài tối đa {max} ký tự'**
  String characterNameTooLong(int max);

  /// Lỗi khi trùng tên, không phân biệt hoa thường
  ///
  /// In vi, this message translates to:
  /// **'Đã có nhân vật tên này'**
  String get characterNameDuplicate;

  /// Tiêu đề hộp thoại xoá nhân vật
  ///
  /// In vi, this message translates to:
  /// **'Xoá nhân vật {name}?'**
  String characterDeleteTitle(String name);

  /// Hộp thoại xoá nhân vật còn lượt thoại, theo sau là danh sách lựa chọn
  ///
  /// In vi, this message translates to:
  /// **'{name} đang có {count} lượt thoại. Chuyển các lượt này cho:'**
  String characterDeleteTurns(String name, int count);

  /// Lựa chọn xoá cả lượt thoại của nhân vật
  ///
  /// In vi, this message translates to:
  /// **'Xoá luôn {count} lượt'**
  String characterDeleteTurnsToo(int count);

  /// Hộp thoại xoá nhân vật chưa có lượt thoại
  ///
  /// In vi, this message translates to:
  /// **'{name} chưa có lượt thoại nào.'**
  String characterDeleteNoTurns(String name);

  /// Lỗi khi thêm, đổi tên hoặc xoá nhân vật
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được thay đổi, hãy thử lại'**
  String get characterNotSaved;

  /// Số thứ tự của lượt thoại trên bong bóng
  ///
  /// In vi, this message translates to:
  /// **'#{number}'**
  String dialogueTurnNumber(int number);

  /// Mục bong bóng thoại ở trang component
  ///
  /// In vi, this message translates to:
  /// **'Nhân vật và lượt thoại'**
  String get devDialogue;

  /// Chỗ của các lượt thoại khi hội thoại còn trống
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lượt thoại nào. Gõ lời thoại ở ô bên dưới rồi bấm Thêm.'**
  String get dialogueEmpty;

  /// Tổng số lượt thoại của bài
  ///
  /// In vi, this message translates to:
  /// **'{count} lượt'**
  String dialogueTurnCount(int count);

  /// Nhãn trên thanh soạn, theo sau là nút chọn người nói
  ///
  /// In vi, this message translates to:
  /// **'Lượt tiếp theo:'**
  String get dialogueNextTurn;

  /// Nhãn trên thanh soạn khi đang sửa một lượt, theo sau là nút chọn người nói
  ///
  /// In vi, this message translates to:
  /// **'Sửa lượt {number}:'**
  String dialogueEditTurn(int number);

  /// Nhãn trợ năng của nút chọn người nói
  ///
  /// In vi, this message translates to:
  /// **'Chọn người nói'**
  String get dialogueSpeaker;

  /// Nhãn trợ năng của ô nhập lời thoại
  ///
  /// In vi, this message translates to:
  /// **'Lời thoại'**
  String get dialogueLineLabel;

  /// Gợi ý trong ô nhập lời thoại
  ///
  /// In vi, this message translates to:
  /// **'Nhập lời thoại…'**
  String get dialogueLineHint;

  /// Lỗi khi xoá hết chữ của một lượt đang sửa
  ///
  /// In vi, this message translates to:
  /// **'Lời thoại không được để trống'**
  String get dialogueLineEmpty;

  /// Nhãn nút Thêm ở thanh soạn
  ///
  /// In vi, this message translates to:
  /// **'Thêm lượt thoại'**
  String get dialogueAdd;

  /// Nhãn nút đóng phần sửa một lượt
  ///
  /// In vi, this message translates to:
  /// **'Sửa xong'**
  String get dialogueEditDone;

  /// Nhãn trợ năng của tay cầm ≡
  ///
  /// In vi, this message translates to:
  /// **'Kéo để đổi thứ tự lượt {number}'**
  String dialogueMove(int number);

  /// Hành động cho trình đọc màn hình, thay cho vuốt trái
  ///
  /// In vi, this message translates to:
  /// **'Xoá lượt'**
  String get dialogueDelete;

  /// Thông báo ngắn sau khi xoá một lượt, kèm nút Hoàn tác
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá'**
  String get dialogueDeleted;

  /// Lỗi khi thêm, xoá, đổi chỗ hoặc đổi người nói của một lượt
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được lượt thoại, hãy thử lại'**
  String get dialogueNotSaved;

  /// Nhãn trợ năng của khung soạn
  ///
  /// In vi, this message translates to:
  /// **'Nội dung đoạn văn'**
  String get editorBodyLabel;

  /// Gợi ý trong khung soạn khi còn trống
  ///
  /// In vi, this message translates to:
  /// **'Gõ hoặc dán đoạn văn tiếng Anh. Để một dòng trống giữa hai đoạn.'**
  String get editorBodyHint;

  /// Số đoạn và số câu của bài
  ///
  /// In vi, this message translates to:
  /// **'{paragraphs} đoạn · {sentences} câu'**
  String editorSentenceCount(int paragraphs, int sentences);

  /// Số từ của bài
  ///
  /// In vi, this message translates to:
  /// **'{words} từ'**
  String editorWordCount(int words);

  /// Thời lượng ước tính, ví dụ ~0:34
  ///
  /// In vi, this message translates to:
  /// **'~{duration}'**
  String editorDuration(String duration);

  /// Cảnh báo khi bài quá dài, cũng là tooltip của nút Tạo âm thanh
  ///
  /// In vi, this message translates to:
  /// **'Mỗi bài tối đa {max} từ. Hãy bớt {excess} từ để tạo được âm thanh.'**
  String editorTooLong(int max, int excess);

  /// Mọi chữ đã nằm trong máy
  ///
  /// In vi, this message translates to:
  /// **'Đã tự lưu'**
  String get editorSaved;

  /// Có chữ chưa ghi vào máy
  ///
  /// In vi, this message translates to:
  /// **'Đang lưu…'**
  String get editorSaving;

  /// Lỗi ghi vào máy, cũng là tiêu đề hộp thoại khi rời màn
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được nội dung'**
  String get editorNotSaved;

  /// Hộp thoại khi rời màn soạn mà không lưu được
  ///
  /// In vi, this message translates to:
  /// **'Máy có thể đã hết chỗ trống. Nếu rời đi, phần vừa sửa có thể bị mất.'**
  String get editorLeaveMessage;

  /// Nút rời màn soạn dù chưa lưu
  ///
  /// In vi, this message translates to:
  /// **'Vẫn rời đi'**
  String get editorLeave;

  /// Nút bỏ thay đổi vừa gõ
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get editorUndo;

  /// Nút lấy lại thay đổi vừa hoàn tác
  ///
  /// In vi, this message translates to:
  /// **'Làm lại'**
  String get editorRedo;

  /// Nhãn nút ⋮ ở màn soạn
  ///
  /// In vi, this message translates to:
  /// **'Lựa chọn khác'**
  String get editorMenu;

  /// Nút chính ở màn soạn
  ///
  /// In vi, this message translates to:
  /// **'Tạo âm thanh'**
  String get editorCreateAudio;

  /// Tooltip khi nút Tạo âm thanh bị tắt vì bài trống
  ///
  /// In vi, this message translates to:
  /// **'Hãy nhập nội dung trước khi tạo âm thanh'**
  String get editorCreateEmpty;

  /// Mục trong menu ⋮ và tiêu đề màn xem các câu đã tách
  ///
  /// In vi, this message translates to:
  /// **'Xem trước dạng câu'**
  String get sentencePreviewTitle;

  /// Dòng dưới một câu có số, giờ, viết tắt trong Xem trước dạng câu
  ///
  /// In vi, this message translates to:
  /// **'Đọc là: {spoken}'**
  String sentencePreviewSpoken(String spoken);

  /// Tiêu đề một nhóm câu
  ///
  /// In vi, this message translates to:
  /// **'Đoạn {number}'**
  String sentencePreviewParagraph(int number);

  /// Tiêu đề khi không đọc được bài
  ///
  /// In vi, this message translates to:
  /// **'Không mở được bài nghe'**
  String get editorErrorTitle;

  /// Tiêu đề khi mở bài đã bị xoá
  ///
  /// In vi, this message translates to:
  /// **'Bài nghe không còn'**
  String get editorMissingTitle;

  /// Mô tả khi mở bài đã bị xoá
  ///
  /// In vi, this message translates to:
  /// **'Bài này đã bị xoá khỏi thư viện.'**
  String get editorMissingMessage;

  /// Mục trong menu ⋮ ở màn soạn đoạn văn
  ///
  /// In vi, this message translates to:
  /// **'Import file'**
  String get importFile;

  /// Dòng trạng thái ở màn soạn khi đang chọn và đọc file
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc file…'**
  String get importReading;

  /// Thông báo ngắn khi import xong
  ///
  /// In vi, this message translates to:
  /// **'Đã import {words} từ'**
  String importDone(int words);

  /// Tiêu đề hộp thoại khi import vào bài đã có chữ
  ///
  /// In vi, this message translates to:
  /// **'Bài đang có nội dung'**
  String get importChoiceTitle;

  /// Nội dung hộp thoại khi import vào bài đã có chữ
  ///
  /// In vi, this message translates to:
  /// **'File {name} có {words} từ. Bạn muốn đưa vào thế nào?'**
  String importChoiceMessage(String name, int words);

  /// Nút đưa nội dung file vào sau nội dung đang có
  ///
  /// In vi, this message translates to:
  /// **'Chèn vào cuối'**
  String get importAppend;

  /// Nút bỏ nội dung đang có, dùng nội dung file
  ///
  /// In vi, this message translates to:
  /// **'Thay thế nội dung'**
  String get importReplace;

  /// Lỗi import
  ///
  /// In vi, this message translates to:
  /// **'File lớn hơn {megabytes} MB nên không import được. Hãy chia thành file nhỏ hơn.'**
  String importTooLarge(int megabytes);

  /// Lỗi import
  ///
  /// In vi, this message translates to:
  /// **'File có {words} từ, mỗi bài tối đa {max} từ. Hãy chia thành nhiều file.'**
  String importTooLong(int words, int max);

  /// Lỗi import
  ///
  /// In vi, this message translates to:
  /// **'File này không có chữ nào'**
  String get importEmpty;

  /// Lỗi import khi file hỏng, không phải văn bản hoặc không có quyền đọc. Cũng là tiêu đề hộp thoại khi file có mật khẩu
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được file này'**
  String get importUnreadable;

  /// Nội dung hộp thoại khi import file có mật khẩu
  ///
  /// In vi, this message translates to:
  /// **'File này được đặt mật khẩu. Hãy bỏ mật khẩu rồi thử lại.'**
  String get importPasswordProtected;

  /// Tiêu đề hộp thoại khi import file Word 97–2003
  ///
  /// In vi, this message translates to:
  /// **'Chưa hỗ trợ file .doc'**
  String get importDocTitle;

  /// Nội dung hộp thoại khi import file Word 97–2003
  ///
  /// In vi, this message translates to:
  /// **'Định dạng .doc cũ chưa được hỗ trợ. Mở file trong Word/WPS → Lưu thành → .docx rồi import lại.'**
  String get importDocMessage;

  /// Tiêu đề hộp thoại khi import file Excel 97–2003
  ///
  /// In vi, this message translates to:
  /// **'Chưa hỗ trợ file .xls'**
  String get importXlsTitle;

  /// Nội dung hộp thoại khi import file Excel 97–2003
  ///
  /// In vi, this message translates to:
  /// **'Định dạng .xls cũ chưa được hỗ trợ. Mở file trong Excel/WPS → Lưu thành → .xlsx hoặc .csv rồi import lại.'**
  String get importXlsMessage;

  /// Nút mở bảng hướng dẫn chuyển định dạng file
  ///
  /// In vi, this message translates to:
  /// **'Xem hướng dẫn'**
  String get importGuideOpen;

  /// Tiêu đề bảng hướng dẫn
  ///
  /// In vi, this message translates to:
  /// **'Chuyển file .doc sang .docx'**
  String get importGuideDocTitle;

  /// Tiêu đề bảng hướng dẫn
  ///
  /// In vi, this message translates to:
  /// **'Chuyển file .xls sang .xlsx hoặc .csv'**
  String get importGuideXlsTitle;

  /// Bước 1 khi chuyển .doc
  ///
  /// In vi, this message translates to:
  /// **'Mở file trong Word hoặc WPS.'**
  String get importGuideDocStep1;

  /// Bước 1 khi chuyển .xls
  ///
  /// In vi, this message translates to:
  /// **'Mở file trong Excel hoặc WPS.'**
  String get importGuideXlsStep1;

  /// Bước 2, kèm tên mục ở bản tiếng Anh của Word và Excel
  ///
  /// In vi, this message translates to:
  /// **'Chọn Tệp → Lưu thành (File → Save As).'**
  String get importGuideStep2;

  /// Bước 3 khi chuyển .doc
  ///
  /// In vi, this message translates to:
  /// **'Chọn loại tệp .docx, bấm Lưu rồi import lại file mới.'**
  String get importGuideDocStep3;

  /// Bước 3 khi chuyển .xls
  ///
  /// In vi, this message translates to:
  /// **'Chọn loại tệp .xlsx hoặc .csv, bấm Lưu rồi import lại file mới.'**
  String get importGuideXlsStep3;

  /// Tên file trong hình minh hoạ
  ///
  /// In vi, this message translates to:
  /// **'de-thi.doc'**
  String get importGuideDocSample;

  /// Tên file trong hình minh hoạ
  ///
  /// In vi, this message translates to:
  /// **'de-thi.xls'**
  String get importGuideXlsSample;

  /// Mục menu và nút trong hình minh hoạ
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get importGuideSave;

  /// Mục menu được chọn trong hình minh hoạ
  ///
  /// In vi, this message translates to:
  /// **'Lưu thành'**
  String get importGuideSaveAs;

  /// Nhãn ô chọn trong hình minh hoạ
  ///
  /// In vi, this message translates to:
  /// **'Loại tệp'**
  String get importGuideFileType;

  /// Lỗi import bảng tính
  ///
  /// In vi, this message translates to:
  /// **'File có hơn {max} dòng nên không import được. Hãy chia thành nhiều file.'**
  String importTooManyRows(int max);

  /// Mục trong menu ⋮ ở màn soạn hội thoại
  ///
  /// In vi, this message translates to:
  /// **'Import Excel/CSV'**
  String get importSpreadsheet;

  /// Nội dung hộp thoại khi import vào hội thoại đã có lượt thoại
  ///
  /// In vi, this message translates to:
  /// **'Bạn muốn đưa lời thoại trong file {name} vào thế nào?'**
  String importDialogueChoiceMessage(String name);

  /// Thông báo ngắn khi import hội thoại xong
  ///
  /// In vi, this message translates to:
  /// **'Đã import {turns} lượt'**
  String importDialogueDone(int turns);

  /// Tiêu đề màn xem trước
  ///
  /// In vi, this message translates to:
  /// **'Xem trước import'**
  String get importPreviewTitle;

  /// Tên file và tên sheet, dưới tiêu đề màn xem trước
  ///
  /// In vi, this message translates to:
  /// **'{name} · {sheet}'**
  String importPreviewSource(String name, String sheet);

  /// Dưới số lượt thoại sẽ được import
  ///
  /// In vi, this message translates to:
  /// **'lượt hợp lệ'**
  String get importPreviewTurns;

  /// Dưới số nhân vật tìm thấy
  ///
  /// In vi, this message translates to:
  /// **'nhân vật'**
  String get importPreviewCharacters;

  /// Dưới số dòng không được import
  ///
  /// In vi, this message translates to:
  /// **'dòng bỏ qua'**
  String get importPreviewSkipped;

  /// Nhãn công tắc
  ///
  /// In vi, this message translates to:
  /// **'Dòng đầu là tiêu đề'**
  String get importPreviewHeader;

  /// Nhãn chọn sheet
  ///
  /// In vi, this message translates to:
  /// **'Sheet'**
  String get importPreviewSheet;

  /// Tiêu đề danh sách dòng
  ///
  /// In vi, this message translates to:
  /// **'Xem trước {count} dòng'**
  String importPreviewRows(int count);

  /// Nhãn trợ năng của số dòng
  ///
  /// In vi, this message translates to:
  /// **'Dòng {number}'**
  String importPreviewRowNumber(int number);

  /// Nút xác nhận import
  ///
  /// In vi, this message translates to:
  /// **'Import {turns} lượt'**
  String importPreviewSubmit(int turns);

  /// Lý do một dòng bị bỏ qua, đứng sau tên nhân vật
  ///
  /// In vi, this message translates to:
  /// **'lời thoại trống, dòng này sẽ bị bỏ qua'**
  String get importRowEmptyLine;

  /// Lý do một dòng bị bỏ qua khi cả hai ô đều trống
  ///
  /// In vi, this message translates to:
  /// **'Dòng trống, sẽ bị bỏ qua'**
  String get importRowBlank;

  /// Lý do bị bỏ qua khi ô tên trống mà phía trên không có tên nào
  ///
  /// In vi, this message translates to:
  /// **'Chưa có tên nhân vật, dòng này sẽ bị bỏ qua'**
  String get importRowNoSpeaker;

  /// Lý do bị bỏ qua, đứng sau tên nhân vật mà giáo viên đã bỏ
  ///
  /// In vi, this message translates to:
  /// **'đã bỏ nhân vật, dòng này sẽ bị bỏ qua'**
  String get importRowRemoved;

  /// Tiêu đề danh sách tên ở màn xem trước
  ///
  /// In vi, this message translates to:
  /// **'Nhân vật tìm thấy'**
  String get importNamesTitle;

  /// Hướng dẫn dưới tiêu đề danh sách tên
  ///
  /// In vi, this message translates to:
  /// **'Chọn các tên cùng một người rồi bấm Gộp.'**
  String get importNamesHint;

  /// Vì sao chưa import được
  ///
  /// In vi, this message translates to:
  /// **'Tối đa {max} nhân vật. Đang có {count} tên, hãy gộp hoặc bỏ bớt.'**
  String importNamesTooMany(int max, int count);

  /// Vì sao chưa import được
  ///
  /// In vi, this message translates to:
  /// **'Tên nhân vật dài tối đa {max} ký tự. Hãy sửa file, hoặc gộp hay bỏ tên quá dài. Cột A phải là tên nhân vật, cột B là lời thoại.'**
  String importNamesTooLong(int max);

  /// Số lượt của một tên trong file
  ///
  /// In vi, this message translates to:
  /// **'{count} lượt'**
  String importNamesTurns(int count);

  /// Dòng phụ của tên đã có trong bài khi chèn vào cuối
  ///
  /// In vi, this message translates to:
  /// **'Đang có trong bài · {count} lượt trong file'**
  String importNamesInProject(int count);

  /// Cuối danh sách tên khi quá dài
  ///
  /// In vi, this message translates to:
  /// **'và {count} tên khác'**
  String importNamesMore(int count);

  /// Nút gộp các tên đang chọn thành một nhân vật
  ///
  /// In vi, this message translates to:
  /// **'Gộp'**
  String get importNamesMerge;

  /// Nút bỏ các tên đang chọn cùng lời thoại của họ
  ///
  /// In vi, this message translates to:
  /// **'Bỏ'**
  String get importNamesRemove;

  /// Nút huỷ mọi lần gộp và bỏ
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại'**
  String get importNamesReset;

  /// Vì sao chưa import được
  ///
  /// In vi, this message translates to:
  /// **'Không có lời thoại nào. Cột A phải là tên nhân vật, cột B là lời thoại.'**
  String get importNoTurns;

  /// Dòng ngăn trước hai nút tạo bài từ file
  ///
  /// In vi, this message translates to:
  /// **'hoặc bắt đầu từ file'**
  String get newProjectFromFile;

  /// Nút tạo đoạn văn từ file
  ///
  /// In vi, this message translates to:
  /// **'.docx / .txt'**
  String get newProjectPassageFile;

  /// Nút tạo hội thoại từ file
  ///
  /// In vi, this message translates to:
  /// **'.xlsx / .csv'**
  String get newProjectDialogueFile;

  /// Mục trong menu ⋮ ở màn soạn hội thoại và ở màn xem trước import
  ///
  /// In vi, this message translates to:
  /// **'Tải file mẫu'**
  String get templateDownload;

  /// Dòng phụ dưới Tải file mẫu ở màn xem trước
  ///
  /// In vi, this message translates to:
  /// **'File Excel có sẵn ví dụ và hướng dẫn'**
  String get templateDownloadHint;

  /// Thông báo ngắn khi không ghi hay không chia sẻ được file mẫu
  ///
  /// In vi, this message translates to:
  /// **'Không tạo được file mẫu. Hãy kiểm tra dung lượng trống rồi thử lại.'**
  String get templateFailed;

  /// Tên sheet đầu của file mẫu, tối đa 31 ký tự
  ///
  /// In vi, this message translates to:
  /// **'Hội thoại'**
  String get templateSheet;

  /// Tiêu đề cột A của file mẫu. Phải có trong header_labels.dart để import nhận ra
  ///
  /// In vi, this message translates to:
  /// **'Nhân vật'**
  String get templateSpeaker;

  /// Tiêu đề cột B của file mẫu. Phải có trong header_labels.dart để import nhận ra
  ///
  /// In vi, this message translates to:
  /// **'Lời thoại'**
  String get templateLine;

  /// Tên sheet thứ hai của file mẫu, tối đa 31 ký tự
  ///
  /// In vi, this message translates to:
  /// **'Hướng dẫn'**
  String get templateGuideSheet;

  /// Sheet Hướng dẫn của file mẫu: dòng đầu là tiêu đề, mỗi dòng là một ô
  ///
  /// In vi, this message translates to:
  /// **'Cách điền file hội thoại\n1. Mở sheet “Hội thoại”. Mỗi dòng là một lượt thoại.\n2. Cột A là tên nhân vật, cột B là lời thoại. Giữ nguyên dòng tiêu đề.\n3. Xoá 6 dòng ví dụ rồi nhập bài của bạn.\n4. Mỗi bài có {minCharacters}–{maxCharacters} nhân vật, tên dài tối đa {maxName} ký tự.\n5. Để trống ô tên nếu người ở dòng trên nói tiếp.\n6. Dòng không có lời thoại sẽ bị bỏ qua.\n7. Mỗi bài tối đa {maxWords} từ.\n8. Lời thoại dùng được tag [pause 3], {spell}, {digits} và {say}.\n9. Lưu file dạng .xlsx, gửi vào điện thoại, rồi trong app mở bài hội thoại và chọn ⋮ → Import Excel/CSV.'**
  String templateGuide(
    int minCharacters,
    int maxCharacters,
    int maxName,
    int maxWords,
    String spell,
    String digits,
    String say,
  );

  /// Tiêu đề bảng gán giọng của hội thoại
  ///
  /// In vi, this message translates to:
  /// **'Nhân vật & giọng'**
  String get castVoicesTitle;

  /// Tooltip nút micro trên thanh tiêu đề màn soạn hội thoại
  ///
  /// In vi, this message translates to:
  /// **'Nhân vật và giọng'**
  String get castVoicesOpen;

  /// Dòng phụ của bảng gán giọng
  ///
  /// In vi, this message translates to:
  /// **'{title} · {count} nhân vật'**
  String castVoicesSubtitle(String title, int count);

  /// Nhãn của lựa chọn Mỹ / Anh / Trộn
  ///
  /// In vi, this message translates to:
  /// **'Accent cho cả bài'**
  String get castVoicesAccent;

  /// Trộn giọng Mỹ và Anh trong một bài
  ///
  /// In vi, this message translates to:
  /// **'Trộn'**
  String get castVoicesMixed;

  /// Nhãn trên danh sách nhân vật
  ///
  /// In vi, this message translates to:
  /// **'Giọng từng nhân vật'**
  String get castVoicesEach;

  /// Dòng giải thích dưới danh sách nhân vật
  ///
  /// In vi, this message translates to:
  /// **'App tự gán xen kẽ nữ/nam, không trùng giọng.'**
  String get castVoicesHint;

  /// Lý do nút Anh và Trộn bị tắt
  ///
  /// In vi, this message translates to:
  /// **'Gói {pack} chỉ có giọng Mỹ.'**
  String castVoicesOneAccent(String pack);

  /// Khi đổi vùng mà không còn giọng cùng giới
  ///
  /// In vi, this message translates to:
  /// **'Gói {pack} không đủ giọng {accent} khác nhau nên có người giữ giọng khác vùng.'**
  String castVoicesNotEnough(String pack, String accent);

  /// Tên dòng giọng của đoạn văn
  ///
  /// In vi, this message translates to:
  /// **'Người đọc'**
  String get castVoicesNarrator;

  /// Thẻ giọng ở màn soạn đoạn văn
  ///
  /// In vi, this message translates to:
  /// **'Người đọc: {voice}'**
  String castVoicesNarratorVoice(String voice);

  /// Tooltip nút đổi giọng
  ///
  /// In vi, this message translates to:
  /// **'Đổi giọng của {name}'**
  String castVoicesChange(String name);

  /// Giọng đã gán khi gói đang dùng phải đọc bằng giọng khác
  ///
  /// In vi, this message translates to:
  /// **'Đã gán {voice} (gói {pack})'**
  String castVoicesAssigned(String voice, String pack);

  /// Người đọc chưa được gán giọng
  ///
  /// In vi, this message translates to:
  /// **'Chưa có giọng'**
  String get castVoicesNone;

  /// Nút đóng bảng gán giọng
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get castVoicesDone;

  /// Tiêu đề bảng chọn giọng
  ///
  /// In vi, this message translates to:
  /// **'Chọn giọng cho {name}'**
  String voicePickerTitle(String name);

  /// Dòng phụ của bảng chọn giọng
  ///
  /// In vi, this message translates to:
  /// **'Nghe thử bằng câu đầu tiên của {name}'**
  String voicePickerFirstLine(String name);

  /// Dòng phụ của bảng chọn giọng cho đoạn văn
  ///
  /// In vi, this message translates to:
  /// **'Nghe thử bằng câu đầu tiên của bài'**
  String get voicePickerPassageLine;

  /// Dòng phụ khi chưa có câu nào
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lời để đọc, nghe thử bằng câu mẫu'**
  String get voicePickerSample;

  /// Nút xác nhận giọng
  ///
  /// In vi, this message translates to:
  /// **'Chọn {voice}'**
  String voicePickerChoose(String voice);

  /// Giọng đã có nhân vật khác dùng nên không chọn được
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng cho {name}'**
  String voicePickerTaken(String name);

  /// Tiêu đề màn tiến trình
  ///
  /// In vi, this message translates to:
  /// **'Đang tạo bài nghe'**
  String get renderTitle;

  /// Tên bài, vùng giọng và tốc độ đọc dưới tiêu đề màn tiến trình
  ///
  /// In vi, this message translates to:
  /// **'{title} · {accent} · {speed}x'**
  String renderSubtitle(String title, String accent, String speed);

  /// Câu đang xử lý trong tổng số câu
  ///
  /// In vi, this message translates to:
  /// **'Câu {current}/{total}'**
  String renderSentenceCount(int current, int total);

  /// Trình đọc màn hình đọc vòng tiến độ
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo {percent} phần trăm'**
  String renderPercentLabel(int percent);

  /// Chưa đọc xong câu nào nên chưa ước tính được
  ///
  /// In vi, this message translates to:
  /// **'Đang ước tính thời gian còn lại'**
  String get renderEstimating;

  /// Thời gian còn lại, từ 1 phút trở lên
  ///
  /// In vi, this message translates to:
  /// **'Còn khoảng {minutes} phút'**
  String renderMinutesLeft(int minutes);

  /// Thời gian còn lại dưới 1 phút
  ///
  /// In vi, this message translates to:
  /// **'Còn chưa đến 1 phút'**
  String get renderLessThanMinuteLeft;

  /// Số câu phải đọc lại khi tạo lại bài đã có âm thanh, các câu khác giữ nguyên
  ///
  /// In vi, this message translates to:
  /// **'Tạo lại {count} câu'**
  String renderRegenerating(int count);

  /// Người nói của câu đang xử lý
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc · {name}'**
  String renderReading(String name);

  /// Bước 1 của việc tạo bài
  ///
  /// In vi, this message translates to:
  /// **'Chuẩn hoá văn bản'**
  String get renderStagePreparing;

  /// Bước 2 của việc tạo bài
  ///
  /// In vi, this message translates to:
  /// **'Sinh giọng đọc từng câu'**
  String get renderStageReading;

  /// Bước 3 của việc tạo bài
  ///
  /// In vi, this message translates to:
  /// **'Ghép các câu và lưu bài'**
  String get renderStageSaving;

  /// Trình đọc màn hình đọc một bước đã xong
  ///
  /// In vi, this message translates to:
  /// **'{stage}, đã xong'**
  String renderStageDone(String stage);

  /// Gợi ý ở màn tiến trình trên Android
  ///
  /// In vi, this message translates to:
  /// **'Bạn có thể khoá màn hình. App vẫn tạo tiếp và báo khi xong.'**
  String get renderBackgroundHint;

  /// Gợi ý ở màn tiến trình trên iOS
  ///
  /// In vi, this message translates to:
  /// **'Rời app quá 30 giây thì việc tạo tạm dừng, mở lại app sẽ chạy tiếp.'**
  String get renderBackgroundHintIos;

  /// Bài nằm trong hàng đợi
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ tới lượt'**
  String get renderWaitingTitle;

  /// Giải thích hàng đợi
  ///
  /// In vi, this message translates to:
  /// **'Bài khác đang được tạo. Bài này sẽ tự bắt đầu ngay sau đó.'**
  String get renderWaitingMessage;

  /// Nút dừng ở màn tiến trình
  ///
  /// In vi, this message translates to:
  /// **'Dừng tạo'**
  String get renderStop;

  /// Tiêu đề hộp thoại dừng
  ///
  /// In vi, this message translates to:
  /// **'Dừng tạo bài nghe?'**
  String get renderStopTitle;

  /// Nội dung hộp thoại dừng
  ///
  /// In vi, this message translates to:
  /// **'Phần đã tạo ({done}/{total} câu) được giữ lại. Lần sau chỉ tạo tiếp phần còn thiếu.'**
  String renderStopMessage(int done, int total);

  /// Nút xác nhận dừng
  ///
  /// In vi, this message translates to:
  /// **'Dừng'**
  String get renderStopConfirm;

  /// Nút đóng hộp thoại dừng
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục tạo'**
  String get renderStopCancel;

  /// Tiêu đề khi tạo hỏng
  ///
  /// In vi, this message translates to:
  /// **'Chưa tạo được bài nghe'**
  String get renderFailedTitle;

  /// Câu hỏng trong đoạn văn
  ///
  /// In vi, this message translates to:
  /// **'Câu {number} (đoạn {paragraph}) không đọc được, đã thử lại một lần.'**
  String renderFailedPassageSentence(int number, int paragraph);

  /// Câu hỏng trong hội thoại
  ///
  /// In vi, this message translates to:
  /// **'Câu {number} (lượt {turn}) không đọc được, đã thử lại một lần.'**
  String renderFailedTurnSentence(int number, int turn);

  /// Nội dung một câu của bài
  ///
  /// In vi, this message translates to:
  /// **'“{text}”'**
  String renderQuote(String text);

  /// Tạo hỏng vì không có giọng
  ///
  /// In vi, this message translates to:
  /// **'Gói giọng đọc chưa có trên máy hoặc vừa bị xoá. Hãy chọn gói giọng rồi tạo lại.'**
  String get renderFailedNoVoice;

  /// Tạo hỏng vì hết dung lượng
  ///
  /// In vi, this message translates to:
  /// **'Máy không đủ chỗ để lưu bài nghe. Hãy dọn bớt rồi thử lại, bài nghe cũ vẫn còn.'**
  String get renderFailedSpace;

  /// Tạo hỏng vì không ghi được
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được bài nghe. Hãy thử lại, bài nghe cũ vẫn còn.'**
  String get renderFailedSave;

  /// Nút rời màn tiến trình khi tạo hỏng
  ///
  /// In vi, this message translates to:
  /// **'Quay lại sửa bài'**
  String get renderBackToEditor;

  /// Thông báo của hệ thống khi đang tạo
  ///
  /// In vi, this message translates to:
  /// **'Đang tạo: {title} – {percent}%'**
  String renderNotification(String title, int percent);

  /// Báo tạo xong khi giáo viên không ở màn tiến trình
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo xong: {title}'**
  String renderDoneNotice(String title);

  /// Báo tạo hỏng khi giáo viên không ở màn tiến trình
  ///
  /// In vi, this message translates to:
  /// **'Chưa tạo được: {title}'**
  String renderFailedNotice(String title);

  /// Nút trong thông báo tạo xong
  ///
  /// In vi, this message translates to:
  /// **'Mở'**
  String get renderOpen;

  /// Nút trong thông báo tạo hỏng
  ///
  /// In vi, this message translates to:
  /// **'Xem'**
  String get renderView;

  /// Dòng dưới tiêu đề ở trình phát của đoạn văn
  ///
  /// In vi, this message translates to:
  /// **'Đoạn văn · {duration}'**
  String playerPassageDetail(String duration);

  /// Dòng dưới tiêu đề ở trình phát của hội thoại
  ///
  /// In vi, this message translates to:
  /// **'{characters} nhân vật · {duration}'**
  String playerDialogueDetail(int characters, String duration);

  /// Nút phát, cả ở màn hình khoá
  ///
  /// In vi, this message translates to:
  /// **'Phát'**
  String get playerPlay;

  /// Nút tạm dừng, cả ở màn hình khoá
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng'**
  String get playerPause;

  /// Nút tua lùi, cả ở màn hình khoá
  ///
  /// In vi, this message translates to:
  /// **'Lùi 5 giây'**
  String get playerBack;

  /// Nút tua tới, cả ở màn hình khoá
  ///
  /// In vi, this message translates to:
  /// **'Tới 5 giây'**
  String get playerForward;

  /// Nhãn đọc màn hình của thanh tua
  ///
  /// In vi, this message translates to:
  /// **'Vị trí trong bài'**
  String get playerSeek;

  /// Tốc độ nghe, ví dụ 0.75x
  ///
  /// In vi, this message translates to:
  /// **'{speed}x'**
  String playerSpeed(String speed);

  /// Nhãn đọc màn hình của nút tốc độ
  ///
  /// In vi, this message translates to:
  /// **'Tốc độ nghe {speed}x'**
  String playerSpeedLabel(String speed);

  /// Tiêu đề danh sách câu ở trình phát
  ///
  /// In vi, this message translates to:
  /// **'Transcript'**
  String get playerTranscript;

  /// Tên nhân vật đứng trước câu, có khoảng trắng ở cuối
  ///
  /// In vi, this message translates to:
  /// **'{name}: '**
  String playerSpeaker(String name);

  /// Thay cho tên khi nhân vật bị xoá sau lúc tạo bài nghe
  ///
  /// In vi, this message translates to:
  /// **'Nhân vật đã xoá'**
  String get playerDeletedSpeaker;

  /// Tên loại thông báo trong cài đặt Android
  ///
  /// In vi, this message translates to:
  /// **'Phát bài nghe'**
  String get playerNotificationChannel;

  /// Lỗi khi phát
  ///
  /// In vi, this message translates to:
  /// **'Không phát được bài nghe, thử lại'**
  String get playerFailed;

  /// Mở trình phát khi chưa tạo hoặc mất tệp
  ///
  /// In vi, this message translates to:
  /// **'Chưa có bài nghe'**
  String get playerMissingTitle;

  /// Hướng dẫn khi chưa có bài nghe
  ///
  /// In vi, this message translates to:
  /// **'Mở bài ở màn soạn rồi bấm Tạo âm thanh.'**
  String get playerMissingMessage;

  /// Đứng trước danh sách câu có từ đọc đoán
  ///
  /// In vi, this message translates to:
  /// **'Từ lạ, hãy nghe lại:'**
  String get playerUnknownWords;

  /// Từ lạ của một câu
  ///
  /// In vi, this message translates to:
  /// **'Câu {number}: {words}'**
  String playerUnknownSentence(int number, String words);

  /// Mẫu nút viền đỏ ở trang dev
  ///
  /// In vi, this message translates to:
  /// **'Dừng'**
  String get devVariantDangerOutline;

  /// Trạng thái: chỉ khoảng nghỉ hoặc cấu trúc bài thi đã đổi sau khi tạo, không phải đọc lại câu nào
  ///
  /// In vi, this message translates to:
  /// **'Chỉ cần ghép lại'**
  String get audioStatusNeedsMix;

  /// Tiêu đề bảng tuỳ chỉnh và nhãn nút ⚙ ở màn soạn
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt bài nghe'**
  String get lessonSettingsTitle;

  /// Dưới tiêu đề bảng tuỳ chỉnh, ví dụ 5:40
  ///
  /// In vi, this message translates to:
  /// **'Thời lượng ước tính: {duration}'**
  String lessonSettingsDuration(String duration);

  /// Nhịp đọc cho trình độ A2
  ///
  /// In vi, this message translates to:
  /// **'A2 chậm'**
  String get lessonPresetA2;

  /// Nhịp đọc cho trình độ B1
  ///
  /// In vi, this message translates to:
  /// **'B1 chuẩn'**
  String get lessonPresetB1;

  /// Nhịp đọc cho trình độ B2 trở lên
  ///
  /// In vi, this message translates to:
  /// **'B2+ tự nhiên'**
  String get lessonPresetB2;

  /// Thanh trượt tốc độ đọc của cả bài
  ///
  /// In vi, this message translates to:
  /// **'Tốc độ đọc'**
  String get lessonSpeed;

  /// Giá trị tốc độ đọc, ví dụ 0.85x
  ///
  /// In vi, this message translates to:
  /// **'{speed}x'**
  String lessonSpeedValue(String speed);

  /// Thanh trượt khoảng nghỉ
  ///
  /// In vi, this message translates to:
  /// **'Nghỉ giữa các câu'**
  String get lessonSentencePause;

  /// Thanh trượt khoảng nghỉ của hội thoại
  ///
  /// In vi, this message translates to:
  /// **'Nghỉ giữa các lượt'**
  String get lessonTurnPause;

  /// Thanh trượt khoảng nghỉ của đoạn văn
  ///
  /// In vi, this message translates to:
  /// **'Nghỉ giữa các đoạn'**
  String get lessonParagraphPause;

  /// Thanh trượt khoảng lặng trước câu đầu và sau câu cuối
  ///
  /// In vi, this message translates to:
  /// **'Nghỉ đầu và cuối bài'**
  String get lessonEdgePause;

  /// Giá trị khoảng nghỉ, ví dụ 0.6 s
  ///
  /// In vi, this message translates to:
  /// **'{seconds} s'**
  String lessonPauseValue(String seconds);

  /// Giá trị khoảng nghỉ cho trình đọc màn hình
  ///
  /// In vi, this message translates to:
  /// **'{seconds} giây'**
  String lessonPauseLabel(String seconds);

  /// Đầu mục tốc độ của nhân vật
  ///
  /// In vi, this message translates to:
  /// **'Tốc độ riêng từng nhân vật'**
  String get lessonCharacterSpeeds;

  /// Giải thích giới hạn tốc độ của nhân vật
  ///
  /// In vi, this message translates to:
  /// **'Lệch tối đa 0.15x so với tốc độ đọc của bài.'**
  String get lessonCharacterSpeedsHint;

  /// Nhân vật không có tốc độ riêng
  ///
  /// In vi, this message translates to:
  /// **'Tốc độ chung'**
  String get lessonSpeedCommon;

  /// Nhân vật đọc chậm hơn tốc độ chung
  ///
  /// In vi, this message translates to:
  /// **'Chậm hơn {speed}x'**
  String lessonSpeedSlower(String speed);

  /// Nhân vật đọc nhanh hơn tốc độ chung
  ///
  /// In vi, this message translates to:
  /// **'Nhanh hơn {speed}x'**
  String lessonSpeedFaster(String speed);

  /// Nhãn nút trừ
  ///
  /// In vi, this message translates to:
  /// **'Cho {name} đọc chậm lại'**
  String lessonSlowDown(String name);

  /// Nhãn nút cộng
  ///
  /// In vi, this message translates to:
  /// **'Cho {name} đọc nhanh lên'**
  String lessonSpeedUp(String name);

  /// Bảng tuỳ chỉnh: chưa đổi gì so với lần tạo gần nhất
  ///
  /// In vi, this message translates to:
  /// **'Âm thanh đã tạo vẫn khớp'**
  String get lessonAudioReady;

  /// Bảng tuỳ chỉnh: chỉ khoảng nghỉ hoặc cấu trúc bài thi khác lần tạo gần nhất
  ///
  /// In vi, this message translates to:
  /// **'Chỉ cần ghép lại, không phải đọc lại'**
  String get lessonAudioNeedsMix;

  /// Bảng tuỳ chỉnh: có câu phải đọc lại
  ///
  /// In vi, this message translates to:
  /// **'Cần tạo lại âm thanh'**
  String get lessonAudioStale;

  /// Nút lưu tuỳ chỉnh này vào Cài đặt chung
  ///
  /// In vi, this message translates to:
  /// **'Đặt làm mặc định cho bài mới'**
  String get lessonSetDefault;

  /// Thay cho nút khi tuỳ chỉnh này đã là mặc định
  ///
  /// In vi, this message translates to:
  /// **'Đang là mặc định cho bài mới'**
  String get lessonIsDefault;

  /// Lỗi khi lưu mặc định
  ///
  /// In vi, this message translates to:
  /// **'Không đặt được mặc định, thử lại'**
  String get lessonDefaultNotSaved;

  /// Nút đóng bảng tuỳ chỉnh
  ///
  /// In vi, this message translates to:
  /// **'Áp dụng'**
  String get lessonSettingsApply;

  /// Lỗi khi lưu tuỳ chỉnh
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được cài đặt bài nghe'**
  String get lessonSettingsNotSaved;

  /// Nút chèn [pause N] ở thanh tag
  ///
  /// In vi, this message translates to:
  /// **'Nghỉ'**
  String get tagPause;

  /// Tooltip nút Nghỉ
  ///
  /// In vi, this message translates to:
  /// **'Chèn khoảng nghỉ [pause 2]'**
  String get tagPauseHint;

  /// Nút bọc {spell:} ở thanh tag
  ///
  /// In vi, this message translates to:
  /// **'Đánh vần'**
  String get tagSpell;

  /// Tooltip nút Đánh vần
  ///
  /// In vi, this message translates to:
  /// **'Đọc từng chữ cái, ví dụ {example}'**
  String tagSpellHint(String example);

  /// Nút bọc {digits:} ở thanh tag
  ///
  /// In vi, this message translates to:
  /// **'Đọc số'**
  String get tagDigits;

  /// Tooltip nút Đọc số
  ///
  /// In vi, this message translates to:
  /// **'Đọc từng chữ số, ví dụ {example}'**
  String tagDigitsHint(String example);

  /// Nút bọc {say:} ở thanh tag
  ///
  /// In vi, this message translates to:
  /// **'Đọc khác'**
  String get tagSay;

  /// Tooltip nút Đọc khác
  ///
  /// In vi, this message translates to:
  /// **'Hiện một chữ, đọc chữ khác, ví dụ {example}'**
  String tagSayHint(String example);

  /// Bấm nút tag khi đoạn chọn không bọc được
  ///
  /// In vi, this message translates to:
  /// **'Hãy chọn chữ trên một dòng và không chứa tag khác'**
  String get tagCannotWrap;

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Tag thiếu dấu ] ở cuối, ví dụ [pause 3]'**
  String get tagProblemUnclosedPause;

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Tag thiếu dấu {brace} ở cuối. Tag phải đóng trên cùng một dòng.'**
  String tagProblemUnclosed(String brace);

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Không đặt tag này trong tag khác được'**
  String get tagProblemNested;

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Tag thiếu dấu hai chấm. Viết đúng là {example}'**
  String tagProblemColon(String example);

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Tag chưa có chữ để đọc'**
  String get tagProblemEmpty;

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Tag dài quá {max} ký tự. Hãy chia thành nhiều tag.'**
  String tagProblemTooLong(int max);

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Ghi số giây muốn nghỉ, ví dụ [pause 3] hoặc [pause 1.5]'**
  String get tagProblemPauseSeconds;

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Các khoảng nghỉ trong một câu cộng lại tối đa {max} giây'**
  String tagProblemPauseTotal(int max);

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Khoảng nghỉ phải từ 0.1 đến {max} giây'**
  String tagProblemPauseRange(int max);

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đánh vần được chữ cái Latinh và chữ số'**
  String get tagProblemSpell;

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Tag đọc số chỉ nhận chữ số, khoảng trắng và dấu + - . , ( )'**
  String get tagProblemDigits;

  /// Giải thích tag sai
  ///
  /// In vi, this message translates to:
  /// **'Viết chữ hiển thị, dấu |, rồi chữ để đọc, ví dụ {example}'**
  String tagProblemSay(String example);

  /// Nút Tạo âm thanh khi bài có tag sai, chạm để tới chỗ sai
  ///
  /// In vi, this message translates to:
  /// **'Có {count} lỗi tag – xem'**
  String editorTagProblems(int count);

  /// Tạo hỏng vì tag sai cú pháp
  ///
  /// In vi, this message translates to:
  /// **'Bài có {count} lỗi tag. Sửa các tag gạch chân đỏ rồi tạo lại.'**
  String renderFailedTags(int count);

  /// Lỗi khi nghe thử câu có tag sai cú pháp
  ///
  /// In vi, this message translates to:
  /// **'Có {count} lỗi tag, hãy sửa rồi nghe lại'**
  String ttsTagProblems(int count);

  /// Đầu mục tuỳ chọn đọc tag trong Cài đặt bài nghe
  ///
  /// In vi, this message translates to:
  /// **'Cách đọc tag'**
  String get lessonTags;

  /// Công tắc đọc double L
  ///
  /// In vi, this message translates to:
  /// **'Gộp chữ cái lặp khi đánh vần'**
  String get lessonDoubleLetters;

  /// Ví dụ của công tắc
  ///
  /// In vi, this message translates to:
  /// **'WALLACE đọc là W, A, double L, A, C, E'**
  String get lessonDoubleLettersHint;

  /// Công tắc đọc double seven
  ///
  /// In vi, this message translates to:
  /// **'Gộp chữ số lặp khi đọc số'**
  String get lessonDoubleDigits;

  /// Ví dụ của công tắc
  ///
  /// In vi, this message translates to:
  /// **'077 đọc là oh, double seven'**
  String get lessonDoubleDigitsHint;

  /// Ví dụ của công tắc khi số 0 đọc là zero
  ///
  /// In vi, this message translates to:
  /// **'077 đọc là zero, double seven'**
  String get lessonDoubleDigitsZeroHint;

  /// Công tắc đọc số 0
  ///
  /// In vi, this message translates to:
  /// **'Đọc số 0 là “oh”'**
  String get lessonZeroAsOh;

  /// Giải thích của công tắc
  ///
  /// In vi, this message translates to:
  /// **'Tắt thì đọc là “zero”'**
  String get lessonZeroAsOhHint;

  /// Tên người đọc các câu dẫn, dùng cho giọng, transcript và màn tiến trình
  ///
  /// In vi, this message translates to:
  /// **'Người dẫn'**
  String get announcer;

  /// Nhóm trong bảng tuỳ chỉnh, có công tắc bật tắt
  ///
  /// In vi, this message translates to:
  /// **'Cấu trúc bài thi'**
  String get examTitle;

  /// Giải thích dưới công tắc Cấu trúc bài thi
  ///
  /// In vi, this message translates to:
  /// **'Beep, câu dẫn, thời gian đọc câu hỏi và phát lại'**
  String get examHint;

  /// Bộ đếm số lần phát bài
  ///
  /// In vi, this message translates to:
  /// **'Số lần phát'**
  String get examPlays;

  /// Số lần phát đang chọn
  ///
  /// In vi, this message translates to:
  /// **'{plays} lần'**
  String examPlaysValue(int plays);

  /// Tooltip nút trừ
  ///
  /// In vi, this message translates to:
  /// **'Bớt một lần phát'**
  String get examPlaysLess;

  /// Tooltip nút cộng
  ///
  /// In vi, this message translates to:
  /// **'Thêm một lần phát'**
  String get examPlaysMore;

  /// Thanh trượt số giây im lặng trước bài
  ///
  /// In vi, this message translates to:
  /// **'Thời gian đọc câu hỏi'**
  String get examQuestionTime;

  /// Số giây đọc câu hỏi, 0 là không có
  ///
  /// In vi, this message translates to:
  /// **'{seconds} giây'**
  String examQuestionTimeValue(int seconds);

  /// Công tắc tiếng beep
  ///
  /// In vi, this message translates to:
  /// **'Beep đầu và cuối bài'**
  String get examBeep;

  /// Dòng chọn giọng đọc câu dẫn
  ///
  /// In vi, this message translates to:
  /// **'Giọng người dẫn'**
  String get examVoice;

  /// Ô sửa câu dẫn đầu bài
  ///
  /// In vi, this message translates to:
  /// **'Câu giới thiệu'**
  String get examIntro;

  /// Ô sửa câu dẫn trước khoảng lặng đọc câu hỏi
  ///
  /// In vi, this message translates to:
  /// **'Câu báo thời gian đọc câu hỏi'**
  String get examQuestion;

  /// Ô sửa câu dẫn giữa hai lần phát
  ///
  /// In vi, this message translates to:
  /// **'Câu báo nghe lại'**
  String get examAgain;

  /// Dưới mỗi ô câu dẫn
  ///
  /// In vi, this message translates to:
  /// **'Để trống thì bỏ câu này'**
  String get examEmptyHint;

  /// Nút bỏ phần đã sửa của một câu dẫn
  ///
  /// In vi, this message translates to:
  /// **'Dùng câu mẫu'**
  String get examUseTemplate;

  /// Dòng phụ của bảng chọn giọng cho người dẫn
  ///
  /// In vi, this message translates to:
  /// **'Nghe thử bằng câu dẫn của bài'**
  String get examVoiceLine;

  /// Câu dẫn đầu bài hỏng khi tạo
  ///
  /// In vi, this message translates to:
  /// **'Câu giới thiệu không đọc được, đã thử lại một lần.'**
  String get renderFailedIntro;

  /// Câu dẫn trước thời gian đọc câu hỏi hỏng khi tạo
  ///
  /// In vi, this message translates to:
  /// **'Câu báo thời gian đọc câu hỏi không đọc được, đã thử lại một lần.'**
  String get renderFailedQuestion;

  /// Câu dẫn giữa hai lần phát hỏng khi tạo
  ///
  /// In vi, this message translates to:
  /// **'Câu báo nghe lại không đọc được, đã thử lại một lần.'**
  String get renderFailedAgain;

  /// Dòng dưới tiêu đề ở trình phát khi đoạn văn phát nhiều lần
  ///
  /// In vi, this message translates to:
  /// **'Đoạn văn · phát {plays} lần · {duration}'**
  String playerPassagePlaysDetail(int plays, String duration);

  /// Dòng dưới tiêu đề ở trình phát khi hội thoại phát nhiều lần
  ///
  /// In vi, this message translates to:
  /// **'{characters} nhân vật · phát {plays} lần · {duration}'**
  String playerDialoguePlaysDetail(int characters, int plays, String duration);

  /// Nhãn chỗ bắt đầu mỗi lần phát trên thanh tua
  ///
  /// In vi, this message translates to:
  /// **'Lần {number}'**
  String playerPlayNumber(int number);

  /// Trình đọc màn hình đọc nhãn lần phát
  ///
  /// In vi, this message translates to:
  /// **'Lần {number}, bắt đầu ở {time}'**
  String playerPlayNumberLabel(int number, String time);

  /// Trình đọc màn hình đọc vị trí trong bài phát nhiều lần
  ///
  /// In vi, this message translates to:
  /// **'{time}, lần {number}'**
  String playerSeekValue(String time, int number);

  /// Từ lạ của câu dẫn
  ///
  /// In vi, this message translates to:
  /// **'Câu dẫn: {words}'**
  String playerUnknownAnnouncement(String words);

  /// Dòng nhắc dưới ô câu báo thời gian đọc câu hỏi khi giáo viên tự viết câu
  ///
  /// In vi, this message translates to:
  /// **'Sau câu này máy im lặng {seconds} giây. Hãy kiểm lại thời gian trong câu bạn tự viết.'**
  String examOwnQuestion(int seconds);

  /// Tên màn và mục trong Cài đặt
  ///
  /// In vi, this message translates to:
  /// **'Từ điển phát âm'**
  String get dictionaryTitle;

  /// Dòng phụ của mục trong Cài đặt
  ///
  /// In vi, this message translates to:
  /// **'Sửa cách đọc tên riêng và từ khó'**
  String get dictionarySubtitle;

  /// Dưới tiêu đề màn
  ///
  /// In vi, this message translates to:
  /// **'Áp dụng cho mọi bài nghe'**
  String get dictionaryScope;

  /// Gợi ý trong ô tìm
  ///
  /// In vi, this message translates to:
  /// **'Tìm từ…'**
  String get dictionarySearch;

  /// Khung mẹo
  ///
  /// In vi, this message translates to:
  /// **'Mẹo: ở màn soạn, giữ một từ rồi chọn “Sửa cách đọc” để thêm nhanh.'**
  String get dictionaryTip;

  /// Nút ở đáy màn
  ///
  /// In vi, this message translates to:
  /// **'Thêm từ'**
  String get dictionaryAdd;

  /// Trình đọc màn hình đọc một mục
  ///
  /// In vi, this message translates to:
  /// **'{word}, đọc thành {reading}'**
  String dictionaryEntry(String word, String reading);

  /// Nút nghe thử
  ///
  /// In vi, this message translates to:
  /// **'Nghe cách đọc của {word}'**
  String dictionaryPlay(String word);

  /// Nút nghe thử khi đang nghe
  ///
  /// In vi, this message translates to:
  /// **'Dừng nghe {word}'**
  String dictionaryStop(String word);

  /// Nút sửa một mục
  ///
  /// In vi, this message translates to:
  /// **'Sửa {word}'**
  String dictionaryEdit(String word);

  /// Từ điển trống
  ///
  /// In vi, this message translates to:
  /// **'Chưa có từ nào'**
  String get dictionaryEmptyTitle;

  /// Từ điển trống
  ///
  /// In vi, this message translates to:
  /// **'Thêm tên riêng hoặc từ bị đọc sai, ví dụ Nguyen đọc thành Win.'**
  String get dictionaryEmptyMessage;

  /// Tìm không ra
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy từ nào'**
  String get dictionaryNoMatchTitle;

  /// Tìm không ra
  ///
  /// In vi, this message translates to:
  /// **'Thử gõ ngắn hơn, hoặc thêm từ mới.'**
  String get dictionaryNoMatchMessage;

  /// Lỗi đọc từ máy
  ///
  /// In vi, this message translates to:
  /// **'Không mở được từ điển'**
  String get dictionaryNotLoaded;

  /// Lỗi đọc từ máy
  ///
  /// In vi, this message translates to:
  /// **'Hãy đóng màn này rồi mở lại.'**
  String get dictionaryNotLoadedMessage;

  /// Mục trong menu khi chọn chữ ở màn soạn
  ///
  /// In vi, this message translates to:
  /// **'Sửa cách đọc'**
  String get dictionaryFixReading;

  /// Tiêu đề hộp thoại
  ///
  /// In vi, this message translates to:
  /// **'Thêm cách đọc'**
  String get dictionaryAddTitle;

  /// Tiêu đề hộp thoại
  ///
  /// In vi, this message translates to:
  /// **'Sửa cách đọc'**
  String get dictionaryEditTitle;

  /// Ô nhập, cũng là tiêu đề cột trong tệp .csv
  ///
  /// In vi, this message translates to:
  /// **'Từ gốc'**
  String get dictionaryWord;

  /// Ô nhập, cũng là tiêu đề cột trong tệp .csv
  ///
  /// In vi, this message translates to:
  /// **'Đọc thành'**
  String get dictionaryReading;

  /// Gợi ý trong ô Đọc thành
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: Win'**
  String get dictionaryReadingHint;

  /// Nút nghe trong hộp thoại
  ///
  /// In vi, this message translates to:
  /// **'Nghe thử cách đọc'**
  String get dictionaryPlayTyped;

  /// Nút nghe trong hộp thoại khi đang nghe
  ///
  /// In vi, this message translates to:
  /// **'Dừng nghe thử'**
  String get dictionaryStopTyped;

  /// Cạnh nút nghe trong hộp thoại
  ///
  /// In vi, this message translates to:
  /// **'Viết theo cách đọc tiếng Anh rồi nghe thử'**
  String get dictionaryPlayHint;

  /// Công tắc, cũng là tiêu đề cột trong tệp .csv
  ///
  /// In vi, this message translates to:
  /// **'Phân biệt hoa thường'**
  String get dictionaryMatchCase;

  /// Giải thích công tắc
  ///
  /// In vi, this message translates to:
  /// **'Bật để “US” không khớp với “us”'**
  String get dictionaryMatchCaseHint;

  /// Trùng từ gốc
  ///
  /// In vi, this message translates to:
  /// **'Từ này đã có trong từ điển: {word} → {reading}'**
  String dictionaryDuplicate(String word, String reading);

  /// Lỗi dưới ô nhập
  ///
  /// In vi, this message translates to:
  /// **'Tối đa {max} ký tự'**
  String dictionaryTooLong(int max);

  /// Lỗi dưới ô nhập
  ///
  /// In vi, this message translates to:
  /// **'Phải có chữ hoặc số, và không có ngoặc vuông hay ngoặc nhọn'**
  String get dictionaryUnusable;

  /// Lỗi ghi vào máy
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được từ điển, thử lại'**
  String get dictionaryNotSaved;

  /// Nút trong hộp thoại sửa
  ///
  /// In vi, this message translates to:
  /// **'Xoá khỏi từ điển'**
  String get dictionaryDeleteEntry;

  /// Nút xác nhận xoá
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get dictionaryDelete;

  /// Hộp thoại xác nhận
  ///
  /// In vi, this message translates to:
  /// **'Xoá “{word}”?'**
  String dictionaryDeleteTitle(String word);

  /// Hộp thoại xác nhận
  ///
  /// In vi, this message translates to:
  /// **'Các câu có từ này sẽ được đọc như bình thường khi tạo lại.'**
  String get dictionaryDeleteMessage;

  /// Thông báo sau khi thêm
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, =0{Đã thêm vào từ điển} other{Đã thêm vào từ điển · {count} câu cần tạo lại}}'**
  String dictionaryAdded(int count);

  /// Thông báo sau khi sửa
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, =0{Đã sửa cách đọc} other{Đã sửa cách đọc · {count} câu cần tạo lại}}'**
  String dictionaryUpdated(int count);

  /// Thông báo sau khi xoá
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, =0{Đã xoá khỏi từ điển} other{Đã xoá khỏi từ điển · {count} câu cần tạo lại}}'**
  String dictionaryDeleted(int count);

  /// Nút ba chấm
  ///
  /// In vi, this message translates to:
  /// **'Import / Export CSV'**
  String get dictionaryFileMenu;

  /// Mục trong menu
  ///
  /// In vi, this message translates to:
  /// **'Import từ file CSV'**
  String get dictionaryImportCsv;

  /// Mục trong menu
  ///
  /// In vi, this message translates to:
  /// **'Export ra file CSV'**
  String get dictionaryExportCsv;

  /// Ô của cột Phân biệt hoa thường trong tệp .csv
  ///
  /// In vi, this message translates to:
  /// **'có'**
  String get dictionaryCsvYes;

  /// Lỗi export
  ///
  /// In vi, this message translates to:
  /// **'Không tạo được file CSV, thử lại'**
  String get dictionaryExportFailed;

  /// Nút khi không có từ trùng
  ///
  /// In vi, this message translates to:
  /// **'Import'**
  String get dictionaryImport;

  /// Tiêu đề hộp thoại import
  ///
  /// In vi, this message translates to:
  /// **'Import {count} từ?'**
  String dictionaryImportTitle(int count);

  /// Hộp thoại import
  ///
  /// In vi, this message translates to:
  /// **'{count} từ đã có trong từ điển với cách đọc khác.'**
  String dictionaryImportConflicts(int count);

  /// Bỏ qua từ trùng
  ///
  /// In vi, this message translates to:
  /// **'Giữ cách đọc đang có'**
  String get dictionaryImportKeep;

  /// Thay từ trùng
  ///
  /// In vi, this message translates to:
  /// **'Ghi đè bằng file'**
  String get dictionaryImportOverwrite;

  /// Các dòng hỏng của tệp
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua dòng thiếu chữ hoặc không dùng được: {lines}.'**
  String dictionaryImportBroken(String lines);

  /// Các dòng lặp của tệp
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua dòng lặp lại từ ở phía trên: {lines}.'**
  String dictionaryImportRepeated(String lines);

  /// Tiêu đề hộp thoại khi mọi dòng đều hỏng
  ///
  /// In vi, this message translates to:
  /// **'File không có từ nào dùng được'**
  String get dictionaryImportNothing;

  /// Thông báo sau khi import
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, =0{Đã import {words} từ} other{Đã import {words} từ · {count} câu cần tạo lại}}'**
  String dictionaryImported(int words, int count);

  /// Lỗi khi thêm từ
  ///
  /// In vi, this message translates to:
  /// **'Từ điển đã đủ {max} từ, hãy xoá bớt trước khi thêm'**
  String dictionaryFull(int max);

  /// Thông báo khi import mà không có gì để ghi
  ///
  /// In vi, this message translates to:
  /// **'Mọi từ trong file đã có sẵn trong từ điển'**
  String get dictionaryImportedNone;

  /// Tiêu đề hộp thoại
  ///
  /// In vi, this message translates to:
  /// **'File có quá nhiều từ'**
  String get dictionaryImportTooMany;

  /// Hộp thoại
  ///
  /// In vi, this message translates to:
  /// **'Từ điển chứa tối đa {max} từ, import file này thì thành {count} từ. Chưa có từ nào được thêm.'**
  String dictionaryImportTooManyMessage(int max, int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
