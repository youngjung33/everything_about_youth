import 'dart:convert';

import 'package:everything_about_youth/core/local/board_text.dart';
import 'package:everything_about_youth/core/local/catalog_cache.dart';
import 'package:everything_about_youth/core/local/catalog_fetcher.dart';
import 'package:everything_about_youth/features/housing/data/local/housing_board_fetch.dart';
import 'package:everything_about_youth/features/housing/data/local/local_housing_repository.dart';
import 'package:everything_about_youth/features/housing/data/local/local_regions.dart';
import 'package:everything_about_youth/features/housing/data/local/supply_details.dart';
import 'package:everything_about_youth/features/housing/domain/applicant_profile.dart';
import 'package:everything_about_youth/features/housing/domain/eligibility/evaluate.dart';
import 'package:everything_about_youth/features/housing/domain/eligibility/standards.dart';
import 'package:everything_about_youth/features/housing/domain/failures.dart';
import 'package:everything_about_youth/features/housing/domain/housing_filters.dart';
import 'package:everything_about_youth/features/housing/domain/notice.dart';
import 'package:everything_about_youth/features/housing/domain/repositories/saved_notice_local_store.dart';
import 'package:everything_about_youth/features/housing/domain/use_cases/get_notice_detail.dart';
import 'package:everything_about_youth/features/housing/domain/use_cases/load_saved_notice_summaries.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemorySaved implements SavedNoticeLocalStore {
  _MemorySaved([this._ids = const []]);
  List<String> _ids;
  @override
  List<String> get current => _ids;
  @override
  bool get isLoaded => true;
  @override
  Future<List<String>> load() async => _ids;
  @override
  Future<void> replace(List<String> ids) async => _ids = [...ids];
}

class _BrokenCache extends CatalogCache {
  _BrokenCache(SharedPreferences prefs) : super(prefs, 'broken');
  @override
  Future<void> write(String json) async => throw StateError('full');
}

const _detail = 'https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?mi=1026&panId=100&ccrCnntSysDsCd=03&uppAisTpCd=13&aisTpCd=26';

String _lh({String id = '100', String status = '공고중', String end = '2027.01.13'}) => '''
<table><tbody><tr>
<td>1</td><td>매입임대</td>
<td><a href="javascript:" data-id1="$id" data-id2="03" data-id3="13" data-id4="26" class="wrtancInfoBtn"><span>2026년 4차 대구경북지역 청년매입임대 입주자 모집공고 $id</span></a></td>
<td>대구광역시 외</td><td></td><td>2026.12.31</td><td>$end</td><td>$status</td><td>1</td>
</tr></tbody></table>''';

BoardNotice _row(String id, {String title = '행복주택 입주자 모집', String end = '2027-01-20', String sido = '서울', List<String> sidos = const [], String? checkedAt, String type = 'happy_housing', List<String> aliases = const []}) =>
    BoardNotice(id: id, title: title, organization: '기관', sourceLabel: '기관', sido: sido, sidos: sidos, url: 'https://example.com/$id', postedDate: '2026-12-20', applicationEnd: end, checkedAt: checkedAt, supplyType: type, aliases: aliases);

String _cache(List<BoardNotice> rows, {String at = '2027-01-01T00:00:00.000Z', int version = 2}) =>
    jsonEncode({'version': version, 'savedAt': at, 'items': [for (final r in rows) r.toJson()]});

final _now = DateTime.utc(2027, 1, 2);
final _all = HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'});

Future<SharedPreferences> _prefs([Map<String, Object> values = const {}]) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

LocalHousingRepository _repo(SharedPreferences prefs, {CatalogFetcher? fetcher, List<String> saved = const [], bool first = true}) =>
    LocalHousingRepository(
      saved: _MemorySaved(saved),
      fetcher: fetcher ?? MemoryCatalogFetcher({}),
      cache: CatalogCache(prefs, 'c'),
      savedCache: CatalogCache(prefs, 's'),
      serveCacheFirst: first,
      now: () => _now,
    );

Future<List<NoticeSummary>> _list(LocalHousingRepository repo, [HousingFilters? filters]) async =>
    (await repo.searchNotices(filters: filters ?? _all, profile: ApplicantProfile.empty, pageSize: 50)).items;

void main() {
  group('로컬 카탈로그 갱신', () {
    test('찾지 못한 관심 공고를 삭제 대상으로 돌려주면 실패한다', () async {
      final repo = _repo(await _prefs(), saved: ['local_lh_1']);
      final load = LoadSavedNoticeSummariesUseCase(repo, GetNoticeDetailUseCase(repo), keepMissing: true);
      final list = await load(ids: ['local_lh_1'], profile: ApplicantProfile.empty, isMember: false);
      expect(list.items, isEmpty);
      expect(list.missingIds, isEmpty);
      expect((await repo.fetchSaved(profile: ApplicantProfile.empty)).missingIds, isEmpty);
    });

    test('손상된 관심 보관본은 무시하고 없는 공고로 처리한다', () async {
      final repo = _repo(await _prefs({'s': '{bad'}), saved: ['local_lh_1']);
      await expectLater(repo.getNotice('local_lh_1', profile: ApplicantProfile.empty), throwsA(isA<HousingNoticeNotFound>()));
    });

    test('캐시가 만료돼도 관심 공고가 사라지면 실패한다', () async {
      final repo = _repo(await _prefs({'c': _cache([_row('local_sh_1')], at: '2026-11-01T00:00:00.000Z')}), saved: ['local_sh_1']);
      expect((await _list(repo)).any((n) => n.id == 'local_sh_1'), isFalse);
      expect((await repo.getNotice('local_sh_1', profile: ApplicantProfile.empty)).summary.id, 'local_sh_1');
    });

    test('뒤에서 다시 받기가 실패하면 캐시를 유지하고 알리지 않는다', () async {
      final repo = _repo(await _prefs({'c': _cache([_row('local_sh_1')])}));
      var updates = 0;
      repo.updates.listen((_) => updates++);
      expect((await _list(repo)).any((n) => n.id == 'local_sh_1'), isTrue);
      await repo.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(updates, 0);
      expect((await _list(repo)).any((n) => n.id == 'local_sh_1'), isTrue);
    });

    test('캐시 저장이 실패해도 받은 공고를 보여 준다', () async {
      final repo = LocalHousingRepository(
        saved: _MemorySaved(['local_lh_100']),
        fetcher: MemoryCatalogFetcher({HousingBoardFetch.lhList: _lh()}),
        cache: _BrokenCache(await _prefs()),
        savedCache: _BrokenCache(await SharedPreferences.getInstance()),
        now: () => _now,
      );
      expect((await _list(repo)).any((n) => n.id == 'local_lh_100'), isTrue);
    });

    test('상세 실패 시 직전 공고를 버리면 실패한다', () async {
      final old = _row('local_lh_100', end: '2027-01-13', checkedAt: '2026-12-20');
      final result = await HousingBoardFetch(MemoryCatalogFetcher({HousingBoardFetch.lhList: _lh()})).collect(today: '2027-01-02', previous: [old]);
      expect(result.failedIds, contains('local_lh_100'));
      expect(result.items.single.checkedAt, '2026-12-20');
      expect(result.complete, isNot(contains('sh')));
    });

    test('마감된 LH 공고의 상세를 받으면 실패한다', () async {
      final fetcher = MemoryCatalogFetcher({HousingBoardFetch.lhList: _lh(status: '접수마감', end: '2027.01.01')});
      final items = await HousingBoardFetch(fetcher).load(today: '2027-01-02');
      expect(items.single.receptionClosed, isTrue);
      expect(fetcher.requested.any((u) => u.toString() == _detail), isFalse);
    });

    test('최근 읽은 상세를 다시 받으면 실패한다', () async {
      final fetcher = MemoryCatalogFetcher({HousingBoardFetch.lhList: _lh()});
      final old = _row('local_lh_100', end: '2027-01-13', checkedAt: '2027-01-01');
      await HousingBoardFetch(fetcher).collect(today: '2027-01-02', previous: [old]);
      expect(fetcher.requested.any((u) => u.toString() == _detail), isFalse);
    });

    test('마감 공고가 접수중 공고보다 앞에 오면 실패한다', () async {
      final repo = _repo(await _prefs({'c': _cache([_row('local_sh_1', end: '2026-12-25'), _row('local_sh_2')], at: _now.toIso8601String())}));
      final ids = (await _list(repo)).map((n) => n.id).toList();
      expect(ids.first, 'local_sh_2');
      expect(ids.last, 'local_sh_1');
    });
    test('캐시를 먼저 보여 주고 뒤에서 받은 목록으로 바꾼다', () async {
      final repo = _repo(await _prefs({'c': _cache([_row('local_lh_9')])}), fetcher: MemoryCatalogFetcher({HousingBoardFetch.lhList: _lh()}));
      final updated = repo.updates.first;
      expect((await _list(repo)).any((n) => n.id == 'local_lh_9'), isTrue);
      await updated;
      final items = await _list(repo);
      expect(items.any((n) => n.id == 'local_lh_100'), isTrue);
      expect(items.any((n) => n.id == 'local_lh_portal'), isFalse);
      expect(items.firstWhere((n) => n.id == 'local_lh_9').status, NoticeStatus.closed);
    });

    test('30분 안에 받은 캐시는 다시 수집하지 않는다', () async {
      final fetcher = MemoryCatalogFetcher({});
      final repo = _repo(await _prefs({'c': _cache([_row('local_sh_1')], at: _now.toIso8601String())}), fetcher: fetcher);
      await _list(repo);
      expect(fetcher.requested, isEmpty);
    });

    test('조회한 관심 공고는 보관본에서 다시 찾는다', () async {
      final prefs = await _prefs({'c': _cache([_row('local_sh_1', aliases: ['local_myhome_7'])], at: _now.toIso8601String())});
      final repo = _repo(prefs, saved: ['local_myhome_7']);
      expect((await repo.getNotice('local_myhome_7', profile: ApplicantProfile.empty)).summary.id, 'local_myhome_7');
      await prefs.remove('c');
      final next = _repo(prefs, saved: ['local_myhome_7']);
      expect((await next.getNotice('local_myhome_7', profile: ApplicantProfile.empty)).summary.title, '행복주택 입주자 모집');
    });

    test('목록에서 빠진 포털 항목도 관심 목록에서 열린다', () async {
      final repo = _repo(await _prefs({'c': _cache([_row('local_sh_1')], at: _now.toIso8601String())}));
      expect((await _list(repo)).any((n) => n.id == 'local_sh_portal'), isFalse);
      expect((await repo.getNotice('local_sh_portal', profile: ApplicantProfile.empty)).summary.id, 'local_sh_portal');
    });

    test('여러 시도에 걸친 공고는 어느 시도로 골라도 나온다', () async {
      final repo = _repo(await _prefs({'c': _cache([_row('local_lh_1', sido: '대구', sidos: ['대구', '경북']), _row('local_lh_2', sido: '전국')], at: _now.toIso8601String())}));
      final items = await _list(repo, _all.copyWith(sidos: {'경북'}));
      expect(items.map((n) => n.id), containsAll(['local_lh_1', 'local_lh_2']));
      expect(items.firstWhere((n) => n.id == 'local_lh_1').regionLabel, '대구, 경북');
    });
  });

  group('지역·분류·상세', () {
    test('알 수 없는 지역은 빈 목록이다', () {
      expect(resolveLocalSidos(''), isEmpty);
      expect(resolveLocalSidos('전국', title: '[전국] 서울 매입임대'), isEmpty);
      expect(knownSidos(['전국', '']), isEmpty);
      expect(sigunguFromAddress('어딘가'), isNull);
    });

    test('전남광주 묶음의 해남을 광주로 보면 실패한다', () {
      expect(resolveLocalSidos('전남광주통합특별시', title: '해남해리 국민임대'), ['전남']);
      expect(resolveLocalSidos('전남광주통합특별시', title: '광주효천 행복주택'), ['광주']);
      expect(resolveLocalSidos('전남광주통합특별시', title: '청년매입임대'), ['광주', '전남']);
    });

    test('다른 계층이 섞인 청년 공고를 청년 전용으로 보면 실패한다', () {
      expect(classifySupply('매입임대', '청년·신혼부부 매입임대'), 'purchase_rental');
      expect(classifySupply('행복주택', '신혼희망타운 행복주택'), 'happy_housing');
      expect(classifySupply('', '알 수 없음'), 'other');
    });

    test('당첨 안내 본문인 SH 글을 모집으로 넣으면 실패한다', () async {
      final items = await HousingBoardFetch(MemoryCatalogFetcher({
        '${HousingBoardFetch.shListBase}/list.do?multi_itm_seq=2&page=1': '<a onclick="getDetailView(\'9\')">재개발임대주택 철거민 특별공급</a>',
        '${HousingBoardFetch.shListBase}/view.do?seq=9&multi_itm_seq=2': '철거민 특별공급 당첨자를 아래와 같이 안내드립니다.',
      })).load(today: '2027-01-02');
      expect(items, isEmpty);
    });

    test('자격 안내가 없는 LH 문구는 발췌하지 않는다', () {
      expect(lhEligibilityExcerpt('공고문을 숙지하고 신청자격, 서류 등을 사전에 확인하시기 바랍니다.'), isNull);
      expect(lhEligibilityExcerpt('신청자격 신청자격 : 구분, 세부자격요건에 대한 정보 제공 구분 세부자격요건 공고일 현재 무주택세대구성원 접수처정보 소재지'), '신청자격 공고일 현재 무주택세대구성원');
    });

    test('표가 없는 상세는 비어 있다', () {
      final info = parseSupplyTables('<p>내용</p>');
      expect(info.units, isEmpty);
      expect(info.households, isNull);
      expect(info.minArea, isNull);
      expect(parseApplyhomeDetail('').households, isNull);
      expect(BoardUnit.fromJson('x'), isNull);
    });

    test('단위 없는 금액과 전환 금액을 읽으면 실패한다', () {
      expect(extractMinDepositWon('보증금 5000000'), isNull);
      expect(extractMinDepositWon('전환 보증금 500만원'), isNull);
      expect(extractMinDepositWon('보증금 50만원'), isNull);
      expect(extractMinMonthlyRentWon('월세 5,000원'), isNull);
      expect(extractAreaRange('전용 7㎡').min, isNull);
    });

    test('잘못된 마감 연도는 요일이 맞을 때만 고친다', () {
      expect(extractApplicationPeriod('접수기간 : 2026.12.28(월) ~ 2026.01.05(화)').end, '2027-01-05');
    });

    test('공고일이 없거나 이상하면 기본 중위소득 연도를 쓴다', () {
      expect(medianIncomeYear(null), standardsYear);
      expect(medianIncomeYear('abc'), standardsYear);
      expect(medianIncomeYear('2026-12-31'), standardsYear);
    });

    test('마감일이 다른 같은 제목을 합치면 실패한다', () {
      final out = mergeDuplicateNotices([_row('local_sh_1'), _row('local_sh_2', end: '2027-02-01')], '2027-01-02');
      expect(out.length, 2);
    });
    test('묶음 지역과 제목 속 도시로 시도를 찾는다', () {
      expect(resolveLocalSidos('대구광역시 외', title: '대구경북 매입임대'), ['대구', '경북']);
      expect(resolveLocalSidos('전국', title: '청주 행복주택'), ['충북']);
      expect(sigunguFromAddress('경기도 수원시 팔달구 1'), '수원시');
    });

    test('매입임대 분류의 청년 공고는 청년매입임대다', () {
      expect(classifySupply('매입임대', '2026년 청년 매입임대'), 'youth_purchase_rental');
      expect(classifySupply('다가구임대(예비)', '청년주택 모집'), 'youth_purchase_rental');
      expect(classifySupply('분양주택', '고양창릉 A4', sale: true), 'public_sale');
      expect(classifySupply('지분적립형', '고양창릉 A4'), 'public_sale');
    });

    test('LH 표와 청약홈 상세에서 공급 정보를 읽는다', () {
      const html = '<table><tr><th>주택형</th><th>전용면적(㎡)</th><th>금회공급 세대수</th><th>임대보증금(원)</th><th>월임대료(원)</th></tr>'
          '<tr><td>26A</td><td>26.5</td><td>10</td><td>20,000,000</td><td>150,000</td></tr>'
          '<tr><td>합계</td><td></td><td>10</td><td></td><td></td></tr></table>';
      final info = parseSupplyTables(html);
      expect(info.households, 10);
      expect(parseSupplyTables('소재지 : 경기도 의왕시 초평동 71-3 전용면적(㎡) : 26').addresses, ['경기도 의왕시 초평동 71-3']);
      expect(info.minDeposit, 20000000);
      expect(info.minRent, 150000);
      expect(BoardUnit.fromJson(info.units.single.toJson())!.area, 26.5);
      final apt = parseApplyhomeDetail('공급위치 경기도 수원시 영통구 1 공급규모 300세대 084.9800A');
      expect(apt.households, 300);
      expect(apt.minArea, 84.98);
      expect(apt.addresses.single, '경기도 수원시 영통구 1');
    });

    test('단위가 있는 금액을 원으로 바꾼다', () {
      expect(extractMinDepositWon('임대보증금 : 2,000만원'), 20000000);
      expect(extractMinMonthlyRentWon('월임대료 : 150,000원'), 150000);
    });

    test('2027년 공고는 2027년 중위소득을 쓴다', () {
      expect(baseIncomeWon(IncomeBase.median, 1, medianYear: medianIncomeYear('2027-01-05')), 2736042);
      final result = evaluateHousingEligibility(
        supplyType: 'integrated_public_rental',
        announcementDate: '2027-01-05',
        profile: const ApplicantProfile(isHomeless: true),
        today: '2027-01-06',
      );
      expect(result.notes.join(), contains('2027년 기준 중위소득'));
    });

    test('정정공고와 LH·청약홈 중복을 합친다', () {
      final out = mergeDuplicateNotices([_row('local_sh_1'), _row('local_sh_2', title: '[정정] 행복주택 입주자 모집')], '2027-01-02');
      expect(out.single.id, 'local_sh_2');
      expect(out.single.aliases, ['local_sh_1']);
      final pair = mergeDuplicateNotices([
        _row('local_applyhome_apt_1', title: '고양창릉 A4블록', type: 'public_sale'),
        _row('local_lh_1', title: '고양창릉 A4BL 공공분양 입주자모집공고', type: 'public_sale'),
      ], '2027-01-02');
      expect(pair.single.id, 'local_lh_1');
    });
  });
}
