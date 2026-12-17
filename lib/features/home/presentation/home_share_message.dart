const String betaMezmurReleaseUrl =
    'https://github.com/juniorbek21/BetaMezmur-Releases/releases/latest';

const String _oromoShareMessage =
    "BetaMezmur \u2014 Appii faarfannaa Ortodoksii Tewaahidoo Itoophiyaa Afaan Oromoo fi Afaan Amaaraatiin dubbisuuf qophaa'e.\n\nBilbila Android ammayyaa baay'eedhaaf ARM64 APK buufachuun ni gorfama.\n\nAPKwwan meeshaalee biroof mijatanis as irraa buufadhaa.";

const String _amharicShareMessage =
    'BetaMezmur \u2014 \u12E8\u12A2\u1275\u12EE\u1335\u12EB \u12A6\u122D\u1276\u12F6\u12AD\u1235 \u1270\u12CB\u1215\u12F6 \u1264\u1270 \u12AD\u122D\u1235\u1272\u12EB\u1295 \u1218\u12DD\u1219\u122B\u1275\u1295 \u1260\u12A0\u121B\u122D\u129B \u12A5\u1293 \u1260\u12A0\u134B\u1295 \u12A6\u122E\u121E \u1208\u121B\u1295\u1260\u1265 \u12E8\u1270\u12D8\u130B\u1300 \u1218\u1270\u130D\u1260\u122A\u12EB \u1290\u12CD\u1362\n\n\u1208\u12A0\u1265\u12DB\u129B\u12CE\u1279 \u12D8\u1218\u1293\u12CA \u12E8Android \u1235\u120D\u12AE\u127D ARM64 APK \u1295 \u1218\u132B\u1295 \u12ED\u1218\u12A8\u122B\u120D\u1362\n\n\u1208\u120C\u120E\u127D \u1218\u1233\u122A\u12EB\u12CE\u127D \u12E8\u121A\u1235\u121B\u1219 APK \u1235\u122A\u1276\u127D\u1295\u121D \u12A8\u12DA\u1205 \u121B\u12CD\u1228\u12F5 \u12ED\u127D\u120B\u1209\u1362';

const String _oromoLinkText = 'as irraa buufadhaa';
const String _amharicLinkText =
    '\u12A8\u12DA\u1205 \u121B\u12CD\u1228\u12F5 \u12ED\u127D\u120B\u1209\u1362';

String buildShareMessage({required bool isOromo, required String downloadUrl}) {
  // downloadUrl is the canonical destination. The plain-text share body keeps the
  // raw URL hidden; HTML sharing is handled separately for supported apps.
  return isOromo ? _oromoShareMessage : _amharicShareMessage;
}

String buildShareHtmlMessage({required bool isOromo, required String downloadUrl}) {
  final message = buildShareMessage(isOromo: isOromo, downloadUrl: downloadUrl);
  final linkText = isOromo ? _oromoLinkText : _amharicLinkText;
  final escapedUrl = _escapeHtmlAttribute(downloadUrl);
  final htmlBody = _escapeHtml(message).replaceFirst(
    _escapeHtml(linkText),
    '<a href="$escapedUrl">${_escapeHtml(linkText)}</a>',
  );
  return htmlBody.replaceAll('\n', '<br>');
}

String _escapeHtml(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}

String _escapeHtmlAttribute(String value) {
  return _escapeHtml(value);
}
