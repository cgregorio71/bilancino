import 'dart:io' show Platform;
import 'package:package_info_plus/package_info_plus.dart';

class AppConst {
  static const userAgentAppName = "Bilancino";

  /// Fork Bilancino: pagina esterna per le donazioni (link PayPal.me).
  /// Vuota = la sezione donazioni della pagina «Supporta» non compare.
  static const donationUrl = "https://www.paypal.me/CristianoGregorio822";
  static const platformNameAndroid = "Android";
  static const platformNameIOS = "iOS";
  // Fork Bilancino: contatto per le segnalazioni (pubblico nell'app).
  static const reportErrorEmail = "krikkio@katamail.com";
  // Fork Bilancino: repo del fork (codice, segnalazioni, User-Agent verso
  // Open Food Facts). Traduzioni e wiki restano quelli di upstream.
  static const sourceCodeUrl = "https://github.com/cgregorio71/bilancino";

  // Support page links (#1536). Every one opens outside the app.
  static const appStoreUrl = "https://apps.apple.com/app/id6451490901";

  /// The App Store's write-a-review form. iOS only: Play has no documented
  /// review-form link, so Android opens [playStoreUrl] instead (#1531).
  static const appStoreReviewUrl = "$appStoreUrl?action=write-review";
  static const playStoreUrl =
      "https://play.google.com/store/apps/details?id=com.cdle.bilancino";
  static const translateUrl =
      "https://hosted.weblate.org/engage/opennutritracker/";
  static const newIssueUrl = "$sourceCodeUrl/issues/new/choose";
  static const contributingUrl = "$sourceCodeUrl/blob/main/CONTRIBUTING.md";

  static Future<String> getVersionNumber() async {
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    return packageInfo.version;
  }

  static String getPlatformName() {
    if (Platform.isAndroid) {
      return platformNameAndroid;
    } else if (Platform.isIOS) {
      return platformNameIOS;
    } else {
      return "";
    }
  }

  static Future<String> getUserAgentString() async {
    final versionNumber = await getVersionNumber();
    final platformVersion = getPlatformName();
    return '$userAgentAppName - $platformVersion - Version $versionNumber - $sourceCodeUrl';
  }
}
