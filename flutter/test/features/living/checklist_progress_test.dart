import 'package:everything_about_youth/core/security/cipher_key_store.dart';
import 'package:everything_about_youth/core/security/field_cipher.dart';
import 'package:everything_about_youth/features/living/data/checklist_progress_prefs.dart';
import 'package:everything_about_youth/features/living/domain/checklist_progress.dart';
import 'package:everything_about_youth/features/living/domain/repositories/checklist_progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

ChecklistProgress _progress(Set<int> done, int total) => ChecklistProgress(doneOrders: done, total: total);

void main() {
  group('체크리스트 진행', () {
    test('단계 수가 0 이하이면 체크를 거절한다', () {
      expect(() => ChecklistProgress.empty.toggle(1, total: 0), throwsArgumentError);
    });

    test('잘못된 저장 형식은 읽지 않는다', () {
      expect(ChecklistProgress.fromJson(null), isNull);
      expect(ChecklistProgress.fromJson({'total': 0, 'done': [1]}), isNull);
      expect(ChecklistProgress.fromJson({'total': 3, 'done': 'x'}), isNull);
      expect(ChecklistProgress.fromJson({'total': 3, 'done': []}), isNull);
      expect(ChecklistProgress.fromJson({'total': 3, 'done': ['1']}), isNull);
    });

    test('사라진 단계 번호는 끝낸 수에 넣지 않고, 저장된 단계 수를 넘지 않는다', () {
      final progress = _progress({1, 2, 9}, 2);
      expect(progress.doneAmong([1, 3]), 1);
      expect(progress.doneCount, 2);
    });

    test('같은 단계를 두 번 누르면 체크가 풀린다', () {
      final once = ChecklistProgress.empty.toggle(2, total: 3);
      expect(once.doneOrders, {2});
      expect(once.total, 3);
      expect(once.toggle(2, total: 3).isEmpty, isTrue);
    });

    test('저장했다 읽으면 같은 진행이다', () {
      final progress = _progress({3, 1}, 4);
      expect(ChecklistProgress.fromJson(progress.toJson()), progress);
      expect(progress.toJson()['done'], [1, 3]);
    });
  });

  group('체크리스트 저장소', () {
    late SharedPreferences prefs;
    late FieldCipher cipher;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      cipher = AesGcmFieldCipher(MemoryCipherKeyStore());
    });

    test('다른 키로 암호화된 값은 읽지 못하고 지운다', () async {
      await ChecklistProgressPrefs(prefs, cipher).put('b1', _progress({1}, 2));
      expect(await ChecklistProgressPrefs(prefs, AesGcmFieldCipher(MemoryCipherKeyStore())).load(), isEmpty);
      expect(prefs.getString(ChecklistProgressPrefs.storageKey), isNull);
    });

    test('깨진 JSON 이나 빈 id 는 버린다', () {
      expect(parseChecklistProgress('nope'), isEmpty);
      expect(parseChecklistProgress('{"": {"total": 2, "done": [1]}}'), isEmpty);
    });

    test('가이드 id 가 비어 있으면 거절한다', () async {
      await expectLater(ChecklistProgressPrefs(prefs, cipher).put('', null), throwsArgumentError);
      await expectLater(MemoryChecklistProgressStore().put('', null), throwsArgumentError);
    });

    test('상한을 넘으면 가장 적게 끝낸 가이드부터 버리고 방금 쓴 가이드는 남긴다', () {
      final many = {
        for (var i = 0; i < ChecklistProgressStore.maxCount; i++) 'g$i': _progress(i == 0 ? {1} : {1, 2}, 3),
      };
      final next = withChecklistProgress(many, 'new', _progress({1}, 3));
      expect(next.length, ChecklistProgressStore.maxCount);
      expect(next.containsKey('g0'), isFalse);
      expect(next.containsKey('new'), isTrue);
    });

    test('체크를 모두 풀면 기록을 지우고, 마지막이면 키도 지운다', () async {
      final store = ChecklistProgressPrefs(prefs, cipher);
      await store.put('b1', _progress({1}, 2));
      await store.put('b1', ChecklistProgress.empty);
      expect(prefs.getString(ChecklistProgressPrefs.storageKey), isNull);
    });

    test('읽기 전에 쓰거나 동시에 써도 다른 가이드 기록이 남고, 암호화해서 둔다', () async {
      await ChecklistProgressPrefs(prefs, cipher).put('old', _progress({1}, 2));
      final store = ChecklistProgressPrefs(prefs, cipher);
      await Future.wait([store.put('a', _progress({1}, 3)), store.put('secret-guide', _progress({2}, 3))]);
      final raw = prefs.getString(ChecklistProgressPrefs.storageKey)!;
      expect(raw, isNot(contains('secret-guide')));
      expect((await ChecklistProgressPrefs(prefs, cipher).load()).keys, unorderedEquals(['old', 'a', 'secret-guide']));
    });
  });
}
