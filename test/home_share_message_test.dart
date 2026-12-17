import 'package:flutter_test/flutter_test.dart';
import 'package:betamezmur/features/home/presentation/home_share_message.dart';

void main() {
  const url =
      'https://github.com/juniorbek21/BetaMezmur-Releases/releases/latest';

  test('buildShareMessage keeps Afaan Oromoo text and hides raw URL', () {
    final message = buildShareMessage(isOromo: true, downloadUrl: url);

    expect(message, contains('BetaMezmur \u2014'));
    expect(
      message,
      contains('Appii faarfannaa Ortodoksii Tewaahidoo Itoophiyaa'),
    );
    expect(message, contains("qophaa'e"));
    expect(
      message,
      contains('APKwwan meeshaalee biroof mijatanis as irraa buufadhaa.'),
    );
    expect(message, isNot(contains('https://')));
    expect(message, isNot(contains('<a ')));
    expect(message, isNot(contains('](')));
  });

  test('buildShareMessage keeps Amharic text and hides raw URL', () {
    final message = buildShareMessage(isOromo: false, downloadUrl: url);

    expect(
      message,
      contains(
        'BetaMezmur \u2014 \u12E8\u12A2\u1275\u12EE\u1335\u12EB \u12A6\u122D\u1276\u12F6\u12AD\u1235 \u1270\u12CB\u1215\u12F6 \u1264\u1270 \u12AD\u122D\u1235\u1272\u12EB\u1295',
      ),
    );
    expect(
      message,
      contains(
        '\u12A8\u12DA\u1205 \u121B\u12CD\u1228\u12F5 \u12ED\u127D\u120B\u1209\u1362',
      ),
    );
    expect(message, isNot(contains('https://')));
    expect(message, isNot(contains('\u00E2\u20AC\u201D')));
  });

}