import 'package:everything_about_youth/core/recent/recent_home.dart';
import 'package:everything_about_youth/core/recent/recent_views_store.dart';
import 'package:everything_about_youth/core/security/cipher_key_store.dart';
import 'package:everything_about_youth/core/security/field_cipher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'eay.testRecent.v1';
const _context = 'test.recent';

PrefsRecentViewsStore _store(SharedPreferences prefs, FieldCipher cipher) =>
    PrefsRecentViewsStore(prefs, cipher, storageKey: _key, cipherContext: _context);

void main() {
  late SharedPreferences prefs;
  late FieldCipher cipher;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    cipher = AesGcmFieldCipher(MemoryCipherKeyStore());
  });

  group('recentHomeLabel', () {
    test('건수가 없거나 이름이 없으면 빈 문자열이다', () {
      expect(recentHomeLabel(section: '임대주택', count: 0), '');
      expect(recentHomeLabel(section: '', count: 2), '');
    });

    test('성공 시 건수 문구를 만든다', () {
      expect(recentHomeLabel(section: '임대주택', count: 2), '임대주택 · 최근 본 2건');
    });
  });

  group('최근 본 저장소', () {
    test('저장된 값이 없으면 빈 목록이다', () async {
      expect(await _store(prefs, cipher).load(), isEmpty);
    });

    test('id 나 제목이 비어 있으면 거절한다', () async {
      await expectLater(_store(prefs, cipher).touch('', '제목'), throwsArgumentError);
      await expectLater(_store(prefs, cipher).touch('n1', '  '), throwsArgumentError);
      await expectLater(MemoryRecentViewsStore().touch('', 't'), throwsArgumentError);
    });

    test('평문이나 깨진 JSON 은 읽지 않는다', () async {
      await prefs.setString(_key, '[{"id":"n1","title":"공고"}]');
      expect(await _store(prefs, cipher).load(), isEmpty);
      expect(parseRecentViews('not json'), isEmpty);
      expect(parseRecentViews('{}'), isEmpty);
      expect(parseRecentViews('[{"id":"","title":"x"},{"title":"y"}]'), isEmpty);
    });

    test('같은 id 는 맨 앞으로 올리고 제목을 바꾼다', () async {
      final store = MemoryRecentViewsStore();
      await store.touch('a', 'A');
      await store.touch('b', 'B');
      await store.touch('a', 'A2');
      expect(store.current.map((e) => '${e.id}:${e.title}'), ['a:A2', 'b:B']);
    });

    test('상한을 넘으면 오래된 것을 버린다', () async {
      final store = MemoryRecentViewsStore();
      for (var i = 0; i < RecentViewsStore.maxCount + 3; i++) {
        await store.touch('n$i', '제목$i');
      }
      expect(store.current, hasLength(RecentViewsStore.maxCount));
      expect(store.current.first.id, 'n${RecentViewsStore.maxCount + 2}');
      expect(store.current.any((e) => e.id == 'n0'), isFalse);
    });

    test('성공 시 암호화해 두고 다시 읽는다', () async {
      final store = _store(prefs, cipher);
      await store.touch('n1', '첫 공고');
      await store.touch('n2', '둘째');
      final loaded = await _store(prefs, cipher).load();
      expect(loaded.map((e) => e.id), ['n2', 'n1']);
      expect(loaded.first.title, '둘째');
    });
  });
}
