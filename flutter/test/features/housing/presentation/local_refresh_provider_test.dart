import 'dart:convert';

import 'package:everything_about_youth/core/local/catalog_fetcher.dart';
import 'package:everything_about_youth/core/providers/core_providers.dart';
import 'package:everything_about_youth/core/security/cipher_key_store.dart';
import 'package:everything_about_youth/core/security/field_cipher.dart';
import 'package:everything_about_youth/features/housing/data/local/housing_board_fetch.dart';
import 'package:everything_about_youth/features/housing/data/saved_notice_store.dart';
import 'package:everything_about_youth/features/housing/housing_container.dart';
import 'package:everything_about_youth/features/housing/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _lh(String id) => '''
<table><tbody><tr><td>1</td><td>매입임대</td>
<td><a href="javascript:" data-id1="$id" data-id2="03" data-id3="13" data-id4="26" class="wrtancInfoBtn"><span>청년매입임대 입주자 모집공고 $id</span></a></td>
<td>서울특별시</td><td></td><td>2026.12.31</td><td>2099.01.13</td><td>공고중</td><td>1</td></tr></tbody></table>''';

Future<(ProviderContainer, HousingContainer)> _make(CatalogFetcher fetcher, {Duration? age, List<String> saved = const []}) async {
  SharedPreferences.setMockInitialValues({
    if (age != null)
      'eay.local.housing.v1': jsonEncode({
        'version': 2,
        'savedAt': DateTime.now().toUtc().subtract(age).toIso8601String(),
        'items': [
          {'id': 'local_sh_1', 'title': '행복주택', 'sido': '서울', 'url': 'https://example.com', 'applicationEnd': '2099-01-01'},
        ],
      }),
  });
  final prefs = await SharedPreferences.getInstance();
  final cipher = AesGcmFieldCipher(MemoryCipherKeyStore());
  if (saved.isNotEmpty) await SavedNoticeStore(prefs, cipher).replace(saved);
  final housing = HousingContainer.local(prefs: prefs, cipher: cipher, fetcher: fetcher);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      housingContainerProvider.overrideWithValue(housing),
      sharedPreferencesProvider.overrideWithValue(prefs),
      fieldCipherProvider.overrideWithValue(cipher),
    ],
  );
  addTearDown(container.dispose);
  return (container, housing);
}

Future<List<String>> _ids(ProviderContainer c) async => [for (final n in (await c.read(noticeListProvider.future)).items) n.id];

void main() {
  group('로컬 새로고침', () {
    test('로컬에서 찾지 못한 관심 id 는 기기에 남는다', () async {
      final (c, housing) = await _make(MemoryCatalogFetcher({}), saved: ['local_lh_404']);
      await c.read(savedNoticeListProvider.future);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(housing.savedNoticeLocalStore.current, ['local_lh_404']);
    });

    test('새로고침이 실패해도 보던 목록을 유지한다', () async {
      final (c, _) = await _make(MemoryCatalogFetcher({}), age: Duration.zero);
      c.listen(noticeListProvider, (_, _) {});
      await _ids(c);
      await c.read(noticeListProvider.notifier).reload();
      expect(await _ids(c), contains('local_sh_1'));
    });

    test('뒤에서 받은 공고가 목록에 반영된다', () async {
      final (c, housing) = await _make(MemoryCatalogFetcher({HousingBoardFetch.lhList: _lh('100')}), age: const Duration(hours: 1));
      c.listen(noticeListProvider, (_, _) {});
      final updated = housing.refreshable!.updates.first;
      expect(await _ids(c), contains('local_sh_1'));
      await updated;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(await _ids(c), contains('local_lh_100'));
    });

    test('당겨서 새로고침하면 다시 수집한다', () async {
      final (c, _) = await _make(MemoryCatalogFetcher({HousingBoardFetch.lhList: _lh('200')}), age: Duration.zero);
      c.listen(noticeListProvider, (_, _) {});
      expect(await _ids(c), isNot(contains('local_lh_200')));
      await c.read(noticeListProvider.notifier).reload();
      expect([for (final n in c.read(noticeListProvider).value!.items) n.id], contains('local_lh_200'));
    });
  });
}
