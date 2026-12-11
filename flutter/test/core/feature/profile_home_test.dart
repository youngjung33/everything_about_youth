import 'package:everything_about_youth/core/feature/profile_home.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('profileHomeLabel', () {
    test('비어 있지 않거나 이름이 없으면 빈 문자열이다', () {
      expect(profileHomeLabel(section: '임대주택', empty: false), '');
      expect(profileHomeLabel(section: '', empty: true), '');
      expect(profileHomeLabel(section: '  ', empty: true), '');
    });

    test('성공 시 안내 문구를 만든다', () {
      expect(
        profileHomeLabel(section: '일자리', empty: true),
        '일자리 · 내 조건 입력하면 가능 여부를 볼 수 있어요',
      );
    });
  });
}
