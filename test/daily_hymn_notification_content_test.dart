import 'package:betamezmur/features/settings/daily_hymn_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DailyHymnNotificationService.buildNotificationContent', () {
    test('uses exact Oromo morning title and hymn-title-only body', () {
      final content = DailyHymnNotificationService.buildNotificationContent(
        isMorning: true,
        isOromo: true,
        hymnTitle: 'Faarfannaa Gooftaa',
      );

      expect(content.title, 'Faarfannaa Ganama');
      expect(content.body, 'Faarfannaa Gooftaa');
      expect(content.body, isNot(contains('Lakkoofsa')));
      expect(content.body, isNot(contains('12')));
    });

    test('uses exact Oromo evening title and hymn-title-only body', () {
      final content = DailyHymnNotificationService.buildNotificationContent(
        isMorning: false,
        isOromo: true,
        hymnTitle: 'Galata Waaqaa',
      );

      expect(content.title, 'Faarfannaa Galgalaa');
      expect(content.body, 'Galata Waaqaa');
      expect(content.body, isNot(contains('Lakkoofsa')));
      expect(content.body, isNot(contains('7')));
    });

    test('uses exact Amharic morning title and hymn-title-only body', () {
      final content = DailyHymnNotificationService.buildNotificationContent(
        isMorning: true,
        isOromo: false,
        hymnTitle: 'የጠዋት ምስጋና',
      );

      expect(content.title, 'የጠዋት መዝሙር');
      expect(content.body, 'የጠዋት ምስጋና');
      expect(content.body, isNot(contains('መዝሙር ቁጥር')));
      expect(content.body, isNot(contains('12')));
      expect(content.body, isNot(contains('\n')));
    });

    test('uses exact Amharic evening title and hymn-title-only body', () {
      final content = DailyHymnNotificationService.buildNotificationContent(
        isMorning: false,
        isOromo: false,
        hymnTitle: 'የማታ ምስጋና',
      );

      expect(content.title, 'የማታ መዝሙር');
      expect(content.body, 'የማታ ምስጋና');
      expect(content.body, isNot(contains('መዝሙር ቁጥር')));
      expect(content.body, isNot(contains('3')));
    });

    test('does not append lyrics or descriptions to body', () {
      const hymnTitle = 'Title Only';
      final content = DailyHymnNotificationService.buildNotificationContent(
        isMorning: true,
        isOromo: true,
        hymnTitle: hymnTitle,
      );

      expect(content.body, equals(hymnTitle));
      expect(content.body, isNot(contains('lyrics')));
      expect(content.body, isNot(contains('description')));
    });
  });
}
