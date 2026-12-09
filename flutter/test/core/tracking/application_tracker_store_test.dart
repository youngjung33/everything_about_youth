import 'package:everything_about_youth/core/security/cipher_key_store.dart';
import 'package:everything_about_youth/core/security/field_cipher.dart';
import 'package:everything_about_youth/core/tracking/application_record.dart';
import 'package:everything_about_youth/core/tracking/application_tracker_notifier.dart';
import 'package:everything_about_youth/core/tracking/application_tracker_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'eay.testApplications.v1';
const _context = 'test.applications';

ApplicationRecord _record(ApplicationStage stage, String on, {String? result}) =>
    ApplicationRecord(stage: stage, updatedOn: on, resultDate: result);

PrefsApplicationTrackerStore _store(SharedPreferences prefs, FieldCipher cipher) =>
    PrefsApplicationTrackerStore(prefs, cipher, storageKey: _key, cipherContext: _context);

final _storeProvider = Provider<ApplicationTrackerStore>((ref) => MemoryApplicationTrackerStore());

class _Tracker extends ApplicationTrackerNotifier {
  @override
  ApplicationTrackerStore get store => ref.read(_storeProvider);

  @override
  DateTime now() => DateTime(2026, 12, 9);
}

final _trackerProvider = NotifierProvider<_Tracker, Map<String, ApplicationRecord>>(_Tracker.new);

void main() {
  late SharedPreferences prefs;
  late FieldCipher cipher;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    cipher = AesGcmFieldCipher(MemoryCipherKeyStore());
  });

  group('신청 기록 저장소', () {
    test('저장된 값이 없으면 빈 기록이다', () async {
      expect(await _store(prefs, cipher).load(), isEmpty);
    });

    test('다른 키로 암호화된 값은 읽지 못하고 지운다', () async {
      await _store(prefs, cipher).put('n1', _record(ApplicationStage.applied, '2026-12-01'));
      final other = _store(prefs, AesGcmFieldCipher(MemoryCipherKeyStore()));
      expect(await other.load(), isEmpty);
      expect(prefs.getString(_key), isNull);
    });

    test('평문이나 깨진 JSON 은 읽지 않는다', () async {
      await prefs.setString(_key, '{"n1":{"stage":"applied","updatedOn":"2026-12-01"}}');
      expect(await _store(prefs, cipher).load(), isEmpty);
      expect(parseApplicationRecords('not json'), isEmpty);
      expect(parseApplicationRecords('[1,2]'), isEmpty);
      expect(
        parseApplicationRecords('{"": {"stage":"applied","updatedOn":"2026-12-01"}, "n2": {"stage":"x"}}'),
        isEmpty,
      );
    });

    test('id 가 비어 있으면 거절한다', () async {
      await expectLater(_store(prefs, cipher).put('', null), throwsArgumentError);
      await expectLater(MemoryApplicationTrackerStore().put('', null), throwsArgumentError);
    });

    test('읽기 전에 써도 이미 저장된 다른 항목 기록이 남는다', () async {
      await _store(prefs, cipher).put('old', _record(ApplicationStage.selected, '2026-11-01'));
      final fresh = _store(prefs, cipher);
      await fresh.put('new', _record(ApplicationStage.applied, '2026-12-01'));
      expect((await _store(prefs, cipher).load()).keys, unorderedEquals(['old', 'new']));
    });

    test('동시에 써도 앞선 기록이 사라지지 않는다', () async {
      final store = _store(prefs, cipher);
      await Future.wait([
        store.put('a', _record(ApplicationStage.applied, '2026-12-01')),
        store.put('b', _record(ApplicationStage.applied, '2026-12-01')),
        store.put('c', _record(ApplicationStage.rejected, '2026-12-01')),
      ]);
      expect((await _store(prefs, cipher).load()).keys, unorderedEquals(['a', 'b', 'c']));
    });

    test('상한을 넘으면 오래 바꾼 기록부터 버리고 방금 쓴 기록은 남긴다', () async {
      final many = <String, ApplicationRecord>{
        for (var i = 0; i < ApplicationTrackerStore.maxCount; i++)
          'id$i': _record(ApplicationStage.applied, i == 0 ? '2026-01-01' : '2026-06-01'),
      };
      final next = withApplicationRecord(many, 'latest', _record(ApplicationStage.applied, '2025-01-01'));
      expect(next.length, ApplicationTrackerStore.maxCount);
      expect(next.containsKey('id0'), isFalse);
      expect(next.containsKey('latest'), isTrue);
    });

    test('기록을 지우면 마지막 하나일 때 키도 지운다', () async {
      final store = _store(prefs, cipher);
      await store.put('n1', _record(ApplicationStage.applied, '2026-12-01'));
      await store.put('n1', null);
      expect(prefs.getString(_key), isNull);
      expect(await _store(prefs, cipher).load(), isEmpty);
    });

    test('암호화해서 저장하고 다시 읽는다', () async {
      final record = _record(ApplicationStage.applied, '2026-12-01', result: '2026-12-24');
      await _store(prefs, cipher).put('notice-secret-id', record);
      final raw = prefs.getString(_key)!;
      expect(raw, isNot(contains('notice-secret-id')));
      expect(AesGcmFieldCipher.looksEncrypted(raw), isTrue);
      expect(await _store(prefs, cipher).load(), {'notice-secret-id': record});
    });
  });

  group('신청 기록 상태', () {
    ProviderContainer container([Map<String, ApplicationRecord> initial = const {}]) {
      final c = ProviderContainer(
        overrides: [_storeProvider.overrideWithValue(MemoryApplicationTrackerStore(initial))],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('발표일 형식이 틀리면 거절하고 기록을 바꾸지 않는다', () async {
      final c = container();
      final tracker = c.read(_trackerProvider.notifier);
      await expectLater(tracker.mark('n1', ApplicationStage.applied, resultDate: '12/20'), throwsArgumentError);
      await expectLater(tracker.setResultDate('n1', '2026-02-30'), throwsArgumentError);
      expect(c.read(_trackerProvider), isEmpty);
    });

    test('기록이 없으면 발표일만 바꾸거나 지우는 것은 아무 일도 하지 않는다', () async {
      final c = container();
      final tracker = c.read(_trackerProvider.notifier);
      await tracker.setResultDate('n1', '2026-12-20');
      await tracker.forget('n1');
      expect(c.read(_trackerProvider), isEmpty);
    });

    test('신청 완료로 바꾸면 오늘 날짜와 발표일을 남기고, 결과로 바꿔도 발표일을 유지한다', () async {
      final c = container();
      final tracker = c.read(_trackerProvider.notifier);
      await tracker.mark('n1', ApplicationStage.applied, resultDate: '2026-12-20');
      expect(c.read(_trackerProvider)['n1'], _record(ApplicationStage.applied, '2026-12-09', result: '2026-12-20'));

      await tracker.mark('n1', ApplicationStage.selected);
      expect(c.read(_trackerProvider)['n1']!.stage, ApplicationStage.selected);
      expect(c.read(_trackerProvider)['n1']!.resultDate, '2026-12-20');

      await tracker.setResultDate('n1', null);
      expect(c.read(_trackerProvider)['n1']!.resultDate, isNull);

      await tracker.mark('n1', null);
      expect(c.read(_trackerProvider), isEmpty);
    });

    test('관심에서 빼면 기록을 지운다', () async {
      final c = container({'n1': _record(ApplicationStage.applied, '2026-12-01')});
      await c.read(_trackerProvider.notifier).forget('n1');
      expect(c.read(_trackerProvider), isEmpty);
    });
  });
}
