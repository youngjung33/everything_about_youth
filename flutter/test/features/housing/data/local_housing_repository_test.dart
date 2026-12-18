import 'package:everything_about_youth/core/local/catalog_cache.dart';
import 'package:everything_about_youth/core/local/catalog_fetcher.dart';
import 'package:everything_about_youth/features/housing/data/local/housing_board_fetch.dart';
import 'package:everything_about_youth/features/housing/data/local/local_housing_repository.dart';
import 'package:everything_about_youth/features/housing/domain/applicant_profile.dart';
import 'package:everything_about_youth/features/housing/domain/failures.dart';
import 'package:everything_about_youth/features/housing/domain/housing_filters.dart';
import 'package:everything_about_youth/features/housing/domain/repositories/saved_notice_local_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemorySaved implements SavedNoticeLocalStore {
  List<String> _ids = [];
  @override
  List<String> get current => _ids;
  @override
  bool get isLoaded => true;
  @override
  Future<List<String>> load() async => _ids;
  @override
  Future<void> replace(List<String> ids) async => _ids = [...ids];
}

void main() {
  test('없는 공고는 실패한다', () async {
    final repo = LocalHousingRepository(saved: _MemorySaved(), fetcher: MemoryCatalogFetcher({}));
    await expectLater(repo.getNotice('missing', profile: ApplicantProfile.empty), throwsA(isA<HousingNoticeNotFound>()));
  });

  test('게시판을 못 가져오면 기관 주소만 남긴다', () async {
    final fetcher = MemoryCatalogFetcher({}, failHosts: {'www.i-sh.co.kr', 'www.ih.co.kr', 'www.gh.or.kr'});
    final repo = LocalHousingRepository(saved: _MemorySaved(), fetcher: fetcher);
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items, isNotEmpty);
    expect(page.items.every((item) => item.url != null && item.url!.startsWith('https://')), isTrue);
    expect(page.items.any((item) => item.id == 'local_lh_portal'), isTrue);
    expect(fetcher.requested.any((uri) => uri.host.contains('data.go.kr') || uri.host.contains('odcloud')), isFalse);
    expect(fetcher.requested.any((uri) => uri.host.contains('apply.lh.or.kr') || uri.host.contains('myhome.go.kr')), isFalse);
  });

  test('GH robots 가 막으면 게시판을 가져오지 않는다', () async {
    const ghHtml = '<a href="announcement-of-salerental001.do?mode=view&articleNo=99">경기 행복주택</a>';
    final fetcher = MemoryCatalogFetcher({
      'https://www.gh.or.kr/robots.txt': 'User-agent: *\nDisallow: /',
      HousingBoardFetch.ghList: ghHtml,
    });
    final repo = LocalHousingRepository(saved: _MemorySaved(), fetcher: fetcher);
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_gh_99'), isFalse);
    expect(fetcher.requested.any((uri) => uri.toString() == HousingBoardFetch.ghList), isFalse);
  });

  test('다음 가져오기가 실패하면 직전 공고와 주소 항목을 함께 보여 준다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cache = CatalogCache(prefs, 'eay.local.housing.v1');
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    final first = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
      }),
      cache: cache,
    );
    await first.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);

    final second = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({}, failHosts: {'www.i-sh.co.kr', 'www.ih.co.kr', 'www.gh.or.kr'}),
      cache: cache,
    );
    final page = await second.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_sh_123'), isTrue);
    expect(page.items.any((item) => item.id == 'local_lh_portal'), isTrue);
  });

  test('SH 목록을 가져오면 공고와 주소 항목을 함께 보여 준다', () async {
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    final fetcher = MemoryCatalogFetcher({
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
    });
    final repo = LocalHousingRepository(saved: _MemorySaved(), fetcher: fetcher);
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_sh_123'), isTrue);
    expect(page.items.any((item) => item.id == 'local_lh_portal'), isTrue);
  });
}
