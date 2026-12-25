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

  /// Tiêu đề khi màn Cài đặt chưa có mục, US-36 thay bằng danh sách thật
  ///
  /// In vi, this message translates to:
  /// **'Chưa có mục cài đặt nào'**
  String get settingsEmptyTitle;

  /// Mô tả khi màn Cài đặt chưa có mục
  ///
  /// In vi, this message translates to:
  /// **'Các tuỳ chọn cho bài nghe mới sẽ hiện ở đây.'**
  String get settingsEmptyMessage;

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
