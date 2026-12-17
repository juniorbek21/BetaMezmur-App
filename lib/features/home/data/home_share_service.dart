import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class HomeShareService {
  const HomeShareService._();

  static const MethodChannel _channel = MethodChannel('betamezmur/share');

  static Future<ShareApkResult> shareApp({required bool isOromo}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return ShareApkResult.failure(
        isOromo
            ? 'APK qooduun Android qofarratti ni hojjetama.'
            : 'APK ማጋራት በAndroid ብቻ ይሰራል።',
      );
    }

    try {
      await _channel.invokeMethod<bool>('shareApk');
      return const ShareApkResult.success();
    } on PlatformException catch (e) {
      return ShareApkResult.failure(_messageForCode(e.code, isOromo: isOromo));
    } catch (_) {
      return ShareApkResult.failure(
        isOromo
            ? 'APK qooduun hin milkoofne. Mee irra deebi\'ii yaali.'
            : 'APK ማጋራት አልተሳካም። እባክዎ እንደገና ይሞክሩ።',
      );
    }
  }

  @visibleForTesting
  static String messageForCode(String code, {required bool isOromo}) =>
      _messageForCode(code, isOromo: isOromo);

  static String _messageForCode(String code, {required bool isOromo}) {
    switch (code) {
      case 'SPLIT_APK_UNSUPPORTED':
        return isOromo
            ? 'Appiin kun akka split APKtti fe\'ameera. APK ARM64 guutuu fi qofaatti qooduun hin danda\'amu.'
            : 'ይህ መተግበሪያ እንደ split APK ተጭኗል። ሙሉ እና ብቻውን የሚጫን ARM64 APK ማጋራት አይቻልም።';
      case 'ARM64_APK_UNAVAILABLE':
        return isOromo
            ? 'APK ARM64 qofaatti qoodamuu danda\'u hin argamne.'
            : 'ብቻውን ሊጋራ የሚችል ARM64 APK አልተገኘም።';
      case 'APK_NOT_FOUND':
        return isOromo
            ? 'Faayiliin APK hin argamne.'
            : 'የAPK ፋይሉ አልተገኘም።';
      case 'NO_APP':
        return isOromo
            ? 'Appiin faayila kana qoodu hin argamne.'
            : 'ይህን ፋይል የሚያጋራ መተግበሪያ አልተገኘም።';
      default:
        return isOromo
            ? 'APK qooduun hin milkoofne. Mee irra deebi\'ii yaali.'
            : 'APK ማጋራት አልተሳካም። እባክዎ እንደገና ይሞክሩ።';
    }
  }
}

class ShareApkResult {
  const ShareApkResult._({required this.ok, this.message});

  const ShareApkResult.success() : this._(ok: true);
  const ShareApkResult.failure(String message) : this._(ok: false, message: message);

  final bool ok;
  final String? message;
}
