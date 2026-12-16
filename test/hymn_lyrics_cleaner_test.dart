import 'package:flutter_test/flutter_test.dart';
import 'package:betamezmur/features/mezmur/domain/hymn_lyrics_cleaner.dart';

void main() {
  group('cleanHymnLyrics', () {
    test('removes plain URLs but preserves surrounding lyrics', () {
      const input = 'Jesus is my Lord https://example.com';
      expect(cleanHymnLyrics(input), 'Jesus is my Lord');
    });

    test('preserves displayed text inside HTML links', () {
      const input = '<p><a href="https://example.com">Jesus is my Lord</a></p>';
      expect(cleanHymnLyrics(input), 'Jesus is my Lord');
    });

    test('preserves text before and after an HTML link', () {
      const input =
          'Praise <a href="https://example.com">the Lord</a> forever';
      expect(cleanHymnLyrics(input), 'Praise the Lord forever');
    });

    test('preserves lyric lines and stanza spacing', () {
      const input =
          'Jesus is my Lord https://example.com\n'
          'He guides me every day.\n'
          '\n'
          'His love will never fail.\n'
          'He stays with me always.';

      const expected =
          'Jesus is my Lord\n'
          'He guides me every day.\n'
          '\n'
          'His love will never fail.\n'
          'He stays with me always.';

      expect(cleanHymnLyrics(input), expected);
    });
  });
}
