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

List<int> _minimalPdf(String text) {
  final hex = StringBuffer('FEFF');
  for (final unit in text.codeUnits) {
    hex.write(unit.toRadixString(16).padLeft(4, '0').toUpperCase());
  }
  final stream = 'BT /F1 12 Tf 10 700 Td <$hex> Tj ET';
  return '%PDF-1.4\n1 0 obj\n<< /Length ${stream.length} >>\nstream\n$stream\nendstream\nendobj\n%%EOF\n'.codeUnits;
}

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
  test('LH 목록의 예비입주자 입주자격완화 공고를 버리면 실패한다', () async {
    const list = '''
      <table><tbody>
      <tr>
        <td>1</td><td>국민임대</td>
        <td class="bbs_tit"><a href="javascript:" data-id1="2015122300020581" data-id2="03" data-id3="06" data-id4="07" class="wrtancInfoBtn"><span>삼척도계·정선신동 국민임대주택 예비입주자 입주자격완화 공고</span></a></td>
        <td>강원특별자치도</td><td></td><td>2026.08.25</td><td>2027.01.29</td><td>공고중</td><td>1</td>
      </tr>
      </tbody></table>
    ''';
    const detail = '공고상태 공고중 접수기간 : 2026.09.17 ~ 2027.01.29';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        HousingBoardFetch.lhList: list,
        'https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?mi=1026&panId=2015122300020581&ccrCnntSysDsCd=03&uppAisTpCd=06&aisTpCd=07':
            detail,
      }),
    ).load(today: '2027-01-01');
    final item = items.firstWhere((row) => row.id == 'local_lh_2015122300020581');
    expect(item.applicationStart, '2026-09-17');
    expect(item.applicationEnd, '2027-01-29');
  });

  test('마이홈 공고일부터 당첨자 발표일까지의 일정을 접수로 보면 실패한다', () async {
    const list =
        '{"resultCnt":1,"resultList":[{"pblancId":"21333","pblancNm":"2026년 영주시 일반 매입임대주택 입주자 및 예비입주자 모집 공고","suplyInsttNm":"경상북도개발공사","url":"https://www.gbdc.co.kr/boardview/yeongju","rcritPblancDe":"20260922","brtcCodeNm":"경상북도","prgrStts":"모집중","suplyTyNm":"매입임대"}]}';
    const detail =
        '모집공고일 2026년 09월 22일 일반공급 일정 2026년 09월 22일 ~ 2027년 01월 31일 당첨자 발표일 2027년 01월 31일 일정관련 안내사항 상세 일정은 반드시 공급기관 공고문을 다시한번 확인하시기 바랍니다. 주택열람 : 26. 9. 23(수) ~ 26.10.6(화) 신청 : 26.10.7(수) ~ 10.8(목)';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        HousingBoardFetch.myhomeList: list,
        '${HousingBoardFetch.myhomeDetail}?pblancId=21333': detail,
      }),
    ).load(today: '2027-01-01');
    final item = items.firstWhere((row) => row.id == 'local_myhome_21333');
    expect(item.applicationStart, '2026-10-07');
    expect(item.applicationEnd, '2026-10-08');
  });

  test('마이홈 공식 누리집 공지 기간을 못 읽으면 실패한다', () async {
    const list =
        '{"resultCnt":1,"resultList":[{"pblancId":"21629","pblancNm":"안양시 청년임대주택(행복주택) 예비입주자(우선공급) 모집공고(삼신6차,비산초교)","suplyInsttNm":"안양도시공사","url":"https://auchome.auc.or.kr","rcritPblancDe":"20261130","brtcCodeNm":"경기도","prgrStts":"모집중","suplyTyNm":"행복주택"}]}';
    const detail =
        '모집공고일 2026년 11월 30일 우선공급 일정 2026년 11월 30일 ~ 2027년 03월 31일 당첨자 발표일 2027년 03월 31일 일정관련 안내사항 상세 일정은 반드시 공급기관 공고문을 다시한번 확인하시기 바랍니다.';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        HousingBoardFetch.myhomeList: list,
        '${HousingBoardFetch.myhomeDetail}?pblancId=21629': detail,
        'https://auchome.auc.or.kr': '<html><script>url : "/jsp/guser/notice_list.jsp"</script></html>',
        'https://auchome.auc.or.kr/jsp/guser/notice_list.jsp':
            '''<a href="javaScript:notice_view('288');">청년임대주택 예비입주자 모집 우선공급 서류제출 대상자 안내(삼신6차, 비산초교 주변)</a>
               <a href="javaScript:notice_view('281');">청년임대주택(행복주택) 예비입주자(우선공급) 모집 공고(삼신6차, 비산초교 주변)</a>''',
        'https://auchome.auc.or.kr/jsp/guser/notice_view.jsp?Noticeid=288': '서류제출 대상자 안내',
        'https://auchome.auc.or.kr/jsp/guser/notice_view.jsp?Noticeid=281': '1. 청약접수 : 2026.12.14.(월)~12.18.(금)',
      }),
    ).load(today: '2027-01-01');
    final item = items.firstWhere((row) => row.id == 'local_myhome_21629');
    expect(item.applicationStart, '2026-12-14');
    expect(item.applicationEnd, '2026-12-18');
  });

  test('공식 페이지 조회가 실패하면 마이홈 가짜 기간으로 덮으면 실패한다', () async {
    const list =
        '{"resultCnt":1,"resultList":[{"pblancId":"21629","pblancNm":"안양시 청년임대주택(행복주택) 예비입주자(우선공급) 모집공고(삼신6차,비산초교)","suplyInsttNm":"안양도시공사","url":"https://auchome.auc.or.kr","rcritPblancDe":"20261130","brtcCodeNm":"경기도","prgrStts":"모집중","suplyTyNm":"행복주택"}]}';
    const detail =
        '모집공고일 2026년 11월 30일 우선공급 일정 2026년 11월 30일 ~ 2027년 03월 31일 당첨자 발표일 2027년 03월 31일';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher(
        {
          HousingBoardFetch.myhomeList: list,
          '${HousingBoardFetch.myhomeDetail}?pblancId=21629': detail,
        },
        failHosts: {'auchome.auc.or.kr'},
      ),
    ).load(today: '2027-01-01');
    final item = items.firstWhere((row) => row.id == 'local_myhome_21629');
    expect(item.applicationStart, isNull);
    expect(item.applicationEnd, isNull);
  });

  test('LH 조회 기간이 120일이면 상시 공고를 버리면 실패한다', () async {
    final fetcher = MemoryCatalogFetcher({HousingBoardFetch.lhList: '<table></table>'});
    await HousingBoardFetch(fetcher).load(today: '2027-01-01');
    expect(HousingBoardFetch.lhLookbackDays, 365);
    expect(fetcher.posted.any((body) => body['startDt'] == '2026-01-01'), isTrue);
  });

  test('LH 목록을 20페이지에서 끊으면 실패한다', () async {
    String row(String panId, String title, String posted) => '''
      <tr>
        <td>1</td><td>매입임대</td>
        <td class="bbs_tit"><a href="javascript:" data-id1="$panId" data-id2="03" data-id3="13" data-id4="26" class="wrtancInfoBtn"><span>$title</span></a></td>
        <td>서울특별시</td><td></td><td>$posted</td><td>2027.01.13</td><td>공고중</td><td>1</td>
      </tr>
    ''';
    String pageHtml(String panId, String title, String posted) =>
        '<table><tbody>${row(panId, title, posted)}</tbody></table>';
    final pages = <String, String>{
      HousingBoardFetch.lhList: pageHtml('2015122300022001', '1페이지 청년매입임대 입주자 모집공고', '2026.12.31'),
    };
    for (var page = 2; page <= 21; page++) {
      pages['${HousingBoardFetch.lhList}#page=$page'] = pageHtml(
        '20151223000220${page.toString().padLeft(2, '0')}',
        '$page페이지 청년매입임대 입주자 모집공고',
        '2026.06.09',
      );
    }
    final items = await HousingBoardFetch(MemoryCatalogFetcher(pages)).load(today: '2027-01-01');
    expect(items.any((item) => item.id == 'local_lh_2015122300022021'), isTrue);
  });

  test('마이홈 목록 JSON 이 깨지면 공고로 넣으면 실패한다', () async {
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({HousingBoardFetch.myhomeList: '{not-json'}),
    ).load(today: '2027-01-01');
    expect(items.where((item) => item.id.startsWith('local_myhome_')), isEmpty);
  });

  test('마이홈 전용 공고의 일반공급 일정을 못 읽으면 실패한다', () async {
    const list =
        '{"resultCnt":1,"resultList":[{"pblancId":"21700","pblancNm":"광명소하 행복주택 입주자 추가모집","suplyInsttNm":"광명도시공사","url":"https://house.gmuc.co.kr/?menu=notice","rcritPblancDe":"20261223","brtcCodeNm":"경기도","prgrStts":"모집중","suplyTyNm":"행복주택"}]}';
    const detail =
        '모집공고일 2026년 12월 23일 일반공급 일정 1순위 2027년 01월 04일 ~ 2027년 01월 06일 당첨자 발표일 2027년 04월 02일';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        HousingBoardFetch.myhomeList: list,
        '${HousingBoardFetch.myhomeDetail}?pblancId=21700': detail,
      }),
    ).load(today: '2027-01-01');
    final item = items.firstWhere((row) => row.id == 'local_myhome_21700');
    expect(item.applicationStart, '2027-01-04');
    expect(item.applicationEnd, '2027-01-06');
    expect(item.sido, '경기');
  });

  test('이미 읽은 LH 공고를 마이홈에서 다시 넣으면 실패한다', () async {
    const lh = '''
      <table><tbody>
        <tr>
          <td>48</td><td>매입임대</td>
          <td class="bbs_tit"><a href="javascript:" data-id1="2015122300021271" data-id2="03" data-id3="13" data-id4="26" class="wrtancInfoBtn"><span>2026년 4차 대구경북지역 청년매입임대 입주자 모집공고</span></a></td>
          <td>대구광역시 외</td><td></td><td>2026.12.31</td><td>2027.01.13</td><td>공고중</td><td>1</td>
        </tr>
      </tbody></table>
    ''';
    const myhome =
        '{"resultCnt":1,"resultList":[{"pblancId":"21741","pblancNm":"2026년 4차 대구경북지역 청년매입임대 입주자 모집공고","suplyInsttNm":"LH","url":"https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?panId=2015122300021271","rcritPblancDe":"20261231","brtcCodeNm":"대구광역시","prgrStts":"모집중","suplyTyNm":"매입임대"}]}';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        HousingBoardFetch.lhList: lh,
        HousingBoardFetch.myhomeList: myhome,
      }),
    ).load(today: '2026-12-31');
    expect(items.where((item) => item.title.contains('청년매입임대')).length, 1);
    expect(items.any((item) => item.id == 'local_lh_2015122300021271'), isTrue);
  });

  test('없는 공고는 실패한다', () async {
    final repo = LocalHousingRepository(saved: _MemorySaved(), fetcher: MemoryCatalogFetcher({}));
    await expectLater(repo.getNotice('missing', profile: ApplicantProfile.empty), throwsA(isA<HousingNoticeNotFound>()));
  });

  test('LH 목록에 공고 id 가 없으면 공고로 넣으면 실패한다', () async {
    const html = '''
      <table><tbody>
        <tr>
          <td>1</td><td>매입임대</td>
          <td class="bbs_tit"><a href="javascript:"><span>청년매입임대 입주자 모집공고</span></a></td>
          <td>서울특별시</td><td></td><td>2026.12.31</td><td>2027.01.13</td><td>공고중</td>
        </tr>
      </tbody></table>
    ''';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({HousingBoardFetch.lhList: html}),
    ).load(today: '2026-12-31');
    expect(items.where((item) => item.id.startsWith('local_lh_')), isEmpty);
  });

  test('POST 오류 페이지를 목록으로 보면 실패한다', () async {
    const errorPage = '<html><head><title>eGovFrame 템플릿</title></head><body>잘못된 요청</body></html>';
    const list = '''
      <table><tbody>
        <tr>
          <td>48</td><td>매입임대</td>
          <td class="bbs_tit"><a href="javascript:" data-id1="2015122300021271" data-id2="03" data-id3="13" data-id4="26" class="wrtancInfoBtn"><span>2026년 4차 대구경북지역 청년매입임대 입주자 모집공고</span></a></td>
          <td>대구광역시 외</td><td></td><td>2026.12.31</td><td>2027.01.13</td><td>공고중</td><td>1</td>
        </tr>
      </tbody></table>
    ''';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        HousingBoardFetch.lhList: errorPage,
        '${HousingBoardFetch.lhList}?mi=1026&panSs=&currPage=1': list,
      }),
    ).load(today: '2026-12-31');
    expect(items.any((row) => row.id == 'local_lh_2015122300021271'), isTrue);
  });

  test('LH 목록을 8페이지에서 끊으면 실패한다', () async {
    String row(String panId, String title, String posted) => '''
      <tr>
        <td>1</td><td>매입임대</td>
        <td class="bbs_tit"><a href="javascript:" data-id1="$panId" data-id2="03" data-id3="13" data-id4="26" class="wrtancInfoBtn"><span>$title</span></a></td>
        <td>서울특별시</td><td></td><td>$posted</td><td>2027.01.13</td><td>공고중</td><td>1</td>
      </tr>
    ''';
    String pageHtml(String panId, String title, String posted) =>
        '<table><tbody>${row(panId, title, posted)}</tbody></table>';
    final pages = <String, String>{
      HousingBoardFetch.lhList: pageHtml('2015122300021001', '1페이지 청년매입임대 입주자 모집공고', '2026.12.31'),
    };
    for (var page = 2; page <= 9; page++) {
      pages['${HousingBoardFetch.lhList}#page=$page'] = pageHtml(
        '201512230002100$page',
        '$page페이지 청년매입임대 입주자 모집공고',
        '2026.10.02',
      );
    }
    final items = await HousingBoardFetch(MemoryCatalogFetcher(pages)).load(today: '2026-12-31');
    expect(items.any((item) => item.id == 'local_lh_2015122300021009'), isTrue);
  });

  test('빈 접수기간 상세의 서류접수일을 신청 시작으로 보면 실패한다', () async {
    const list = '''
      <table><tbody>
        <tr>
          <td>48</td><td>매입임대</td>
          <td class="bbs_tit"><a href="javascript:" data-id1="2015122300021271" data-id2="03" data-id3="13" data-id4="26" class="wrtancInfoBtn"><span>2026년 4차 대구경북지역 청년매입임대 입주자 모집공고</span></a></td>
          <td>대구광역시 외</td><td></td><td>2026.12.31</td><td>2027.01.13</td><td>공고중</td><td>1</td>
        </tr>
      </tbody></table>
    ''';
    const detail =
        "공고상태 공고중 var sbscAcpStDt = '2027.01.11'; var sbscAcpClsgDt = '2027.01.13'; 접수기간 : 서류제출대상자 발표일 : 2027.01.15 서류접수기간 : 2027.01.18 ~ 2027.01.20";
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        HousingBoardFetch.lhList: list,
        'https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?mi=1026&panId=2015122300021271&ccrCnntSysDsCd=03&uppAisTpCd=13&aisTpCd=26': detail,
        'https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?mi=1027&panId=2015122300021271&ccrCnntSysDsCd=03&uppAisTpCd=13&aisTpCd=26': detail,
      }),
    ).load(today: '2027-01-01');
    final item = items.firstWhere((row) => row.id == 'local_lh_2015122300021271');
    expect(item.applicationStart, '2027-01-11');
    expect(item.applicationEnd, '2027-01-13');
  });

  test('LH 상세가 접수마감인데 목록만 공고중이면 실패한다', () async {
    const list = '''
      <table><tbody>
        <tr>
          <td>1</td><td>통합공공임대</td>
          <td class="bbs_tit"><a href="javascript:" data-id1="2015122300021999" data-id2="03" data-id3="06" data-id4="48" class="wrtancInfoBtn"><span>제천서부 통합공공임대 입주자 모집공고</span></a></td>
          <td>충청북도</td><td></td><td>2026.12.28</td><td>2026.12.31</td><td>공고중</td>
        </tr>
      </tbody></table>
    ''';
    const detail = '공고상태 접수마감 접수기간 2026.12.28 ~ 2026.12.31';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        HousingBoardFetch.lhList: list,
        'https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?mi=1026&panId=2015122300021999&ccrCnntSysDsCd=03&uppAisTpCd=06&aisTpCd=48': detail,
        'https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?mi=1027&panId=2015122300021999&ccrCnntSysDsCd=03&uppAisTpCd=06&aisTpCd=48': detail,
      }),
    ).load(today: '2026-12-31');
    final item = items.firstWhere((row) => row.id == 'local_lh_2015122300021999');
    expect(item.receptionClosed, isTrue);
  });

  test('청약홈 목록에 접수기간이 없으면 공고로 넣으면 실패한다', () async {
    const html = '''
      <table><tbody>
        <tr data-pbno="1" data-hmno="1" data-honm="기간없는집">
          <td>서울</td><td>민영</td><td>분양주택</td><td>기간없는집</td><td>시행사</td><td>☎</td>
          <td>2026-12-23</td><td></td><td>2027-01-12</td><td></td><td></td>
        </tr>
      </tbody></table>
    ''';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        'https://www.applyhome.co.kr/ai/aia/selectAPTLttotPblancListView.do?pageIndex=1': html,
      }),
    ).load(today: '2026-12-23');
    expect(items.any((item) => item.title.contains('기간없는집')), isFalse);
  });

  test('청약홈 공식 목록을 못 가져오면 다른 게시판 수집을 버리지 않는다', () async {
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher(
        {
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=1': detail,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=2': detail,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=3': detail,
        },
        failHosts: {'www.applyhome.co.kr'},
      ),
    ).load(today: '2026-12-23');
    expect(items.any((item) => item.id == 'local_sh_123'), isTrue);
  });

  test('손상된 캐시는 쓰지 않는다', () async {
    SharedPreferences.setMockInitialValues({'eay.local.housing.v1': '{not-json'});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({}, failHosts: {'www.i-sh.co.kr', 'www.ih.co.kr', 'www.gh.or.kr', 'apply.gh.or.kr'}),
      cache: CatalogCache(prefs, 'eay.local.housing.v1'),
    );
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id.startsWith('local_sh_') && item.id != 'local_sh_portal'), isFalse);
    expect(page.items.any((item) => item.id == 'local_lh_portal'), isTrue);
  });

  test('오래된 캐시는 쓰지 않는다', () async {
    SharedPreferences.setMockInitialValues({
      'eay.local.housing.v1':
          '{"savedAt":"2026-12-01T00:00:00.000Z","items":[{"id":"local_sh_999","title":"오래된 행복주택 모집","organization":"서울주택도시공사","sourceLabel":"SH서울주택도시개발공사","sido":"서울","url":"https://www.i-sh.co.kr","supplyType":"happy_housing","supplyTypeLabel":"행복주택"}]}',
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({}, failHosts: {'www.i-sh.co.kr', 'www.ih.co.kr', 'www.gh.or.kr', 'apply.gh.or.kr'}),
      cache: CatalogCache(prefs, 'eay.local.housing.v1'),
      now: () => DateTime.utc(2026, 12, 20),
    );
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_sh_999'), isFalse);
    expect(page.items.any((item) => item.id == 'local_lh_portal'), isTrue);
  });

  test('첨부 바이트가 깨져도 본문 공고는 남는다', () async {
    const html = '''
      <a onclick="getDetailView('555')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '''
      <table><tr><td>등록일</td><td>2026-12-10</td></tr>
      <tr><td>첨부</td></tr></table>
      <script>initParam.downList = [{"brdId":"GS0401","seq":"555","fileSeq":"1","fileSize":"12","oriFileNm":"모집공고.pdf","fileTp":"A"}];</script>
    ''';
    final fetcher = MemoryCatalogFetcher(
      {
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=555&multi_itm_seq=1': detail,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=555&multi_itm_seq=2': detail,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=555&multi_itm_seq=3': detail,
      },
      files: {
        'https://www.i-sh.co.kr/main/com/file/innoFD.do?brdId=GS0401&seq=555&fileTp=A&fileSeq=1': [1, 2, 3, 4],
      },
    );
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: fetcher,
      now: () => DateTime.utc(2026, 12, 20),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_sh_555'), isTrue);
    expect(page.items.firstWhere((item) => item.id == 'local_sh_555').applicationEnd, isNull);
  });

  test('첨부를 못 받아도 본문 공고는 남는다', () async {
    const html = '''
      <a onclick="getDetailView('556')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '''
      <table><tr><td>등록일</td><td>2026-12-10</td></tr></table>
      <script>initParam.downList = [{"brdId":"GS0401","seq":"556","fileSeq":"1","fileSize":"12","oriFileNm":"모집공고.pdf","fileTp":"A"}];</script>
    ''';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=556&multi_itm_seq=1': detail,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=556&multi_itm_seq=2': detail,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=556&multi_itm_seq=3': detail,
      }),
      now: () => DateTime.utc(2026, 12, 20),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_sh_556'), isTrue);
  });

  test('경쟁률 공지는 모집 공고로 넣지 않는다', () async {
    const html = '''
      <a onclick="getDetailView('888')">행복주택 청약 경쟁률 공지</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 20. 신청자격 : 무주택';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=888&multi_itm_seq=1': detail,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=888&multi_itm_seq=2': detail,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=888&multi_itm_seq=3': detail,
      }),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_sh_888'), isFalse);
  });

  test('SH 등록일이 제목에서 멀면 lookback 밖 공고가 남는다', () async {
    const html = '''
      <tr>
        <td class="txtL"><a href="#" onclick="javascript:getDetailView('111');return false;">
          오래된 행복주택 입주자 모집 공고
        </a></td>
        <!-- 제목 -->
        <!-- 첨부파일 Start -->
        <!-- 첨부파일 End -->
        <!-- padding so posted date sits beyond the old 240-char nearby window: 0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 -->
        <td>공급부</td>
        <!-- 부서명 -->
        <td class="num">
          2026-01-02
        </td>
        <td class="num">12</td>
      </tr>
    ''';
    const detail = '접수기간 : 2026. 01. 03. ~ 2026. 01. 10. 신청자격 : 무주택';
    final fetcher = MemoryCatalogFetcher({
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=111&multi_itm_seq=1': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=111&multi_itm_seq=2': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=111&multi_itm_seq=3': detail,
    });
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: fetcher,
      now: () => DateTime.utc(2026, 12, 19),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_sh_111'), isFalse);
  });

  test('iH 목록 제목에 남은 new 표시를 공고 제목으로 남기면 실패한다', () async {
    const saleHtml = '''
      <p class="title" title="제목">
        <a href="/main/bbs/bbsMsgDetail.do?msg_seq=228&amp;cate1=a&amp;bcd=sale_lease&amp;pgno=1">운북예단포빌 공가세대 일반매각 공고 new</a>
      </p>
      <div class="writer_info"><ul><li class="center" title="작성일">2026.12.29</li></ul></div>
    ''';
    const saleDetail = '작성일 2026.12.29 접수기간 : 2027.01.18 ~ 2027.01.18 신청자격 : 무주택';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        HousingBoardFetch.ihSaleList: saleHtml,
        'https://www.ih.co.kr/main/bbs/bbsMsgDetail.do?bcd=sale_lease&cate1=a&msg_seq=228': saleDetail,
      }),
    ).load(today: '2026-12-29');
    expect(items.singleWhere((item) => item.id == 'local_ih_sale_228').title, '운북예단포빌 공가세대 일반매각 공고');
  });

  test('iH 분양 게시판 글을 일반임대로만 보면 실패한다', () async {
    const saleHtml = '''
      <p class="title" title="제목">
        <a href="/main/bbs/bbsMsgDetail.do?msg_seq=214&amp;cate1=a&amp;bcd=sale_lease&amp;pgno=1">구월 공공임대주택 분양전환 후 공가세대 일반매각 공고</a>
      </p>
      <div class="writer_info"><ul><li class="center" title="작성일">2026.12.04</li></ul></div>
    ''';
    const saleDetail = '작성일 2026.12.04 접수기간 : 2026.12.08 ~ 2026.12.10 신청자격 : 무주택';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        HousingBoardFetch.ihSaleList: saleHtml,
        'https://www.ih.co.kr/main/bbs/bbsMsgDetail.do?bcd=sale_lease&cate1=a&msg_seq=214': saleDetail,
      }),
    ).load(today: '2026-12-10');
    expect(items.any((item) => item.id == 'local_ih_sale_214'), isTrue);
    expect(items.any((item) => item.id == 'local_ih_214'), isFalse);
  });

  test('iH 분양 글 번호가 임대 글 번호와 같으면 덮어쓰면 실패한다', () async {
    const rentalHtml = '''
      <p class="title" title="제목">
        <a href="/main/bbs/bbsMsgDetail.do?msg_seq=214&amp;cate1=general&amp;bcd=notice&amp;pgdiv=general&amp;pgno=1">행복주택 입주자 모집 공고</a>
      </p>
      <div class="writer_info"><ul><li class="center" title="작성일">2026.12.04</li></ul></div>
    ''';
    const saleHtml = '''
      <p class="title" title="제목">
        <a href="/main/bbs/bbsMsgDetail.do?msg_seq=214&amp;cate1=a&amp;bcd=sale_lease&amp;pgno=1">구월 공공임대주택 일반매각 공고</a>
      </p>
      <div class="writer_info"><ul><li class="center" title="작성일">2026.12.04</li></ul></div>
    ''';
    const detail = '작성일 2026.12.04 접수기간 : 2026.12.08 ~ 2026.12.10 신청자격 : 무주택';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        HousingBoardFetch.ihList: rentalHtml,
        HousingBoardFetch.ihSaleList: saleHtml,
        'https://www.ih.co.kr/main/bbs/bbsMsgDetail.do?bcd=notice&cate1=general&msg_seq=214&pgdiv=general': detail,
        'https://www.ih.co.kr/main/bbs/bbsMsgDetail.do?bcd=sale_lease&cate1=a&msg_seq=214': detail,
      }),
    ).load(today: '2026-12-10');
    expect(items.any((item) => item.id == 'local_ih_214'), isTrue);
    expect(items.any((item) => item.id == 'local_ih_sale_214'), isTrue);
  });

  test('iH 작성일이 제목에서 멀면 lookback 밖 공고가 남는다', () async {
    const html = '''
      <p class="title" title="제목">
        <a href="/main/bbs/bbsMsgDetail.do?msg_seq=222&amp;cate1=general&amp;bcd=notice&amp;pgdiv=general&amp;pgno=1">오래된 행복주택 입주자 모집 공고</a>
      </p>
      <div class="writer_info">
        <ul>
          <li class="file"><a href="/file.hwp">첨부파일다운로드이름이아주긴공고문서입니다.hwp</a></li>
          <!-- padding so posted date sits beyond the old 240-char nearby window: 0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 -->
          <li class="center" title="공지사항">일반임대</li>
          <li class="center" title="작성일">2026.01.02</li>
        </ul>
      </div>
    ''';
    const detail = '작성일 2026.01.02 접수기간 : 2026. 01. 03. ~ 2026. 01. 10. 신청자격 : 무주택';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        HousingBoardFetch.ihList: html,
        'https://www.ih.co.kr/main/bbs/bbsMsgDetail.do?bcd=notice&cate1=general&msg_seq=222&pgdiv=general': detail,
      }),
      now: () => DateTime.utc(2026, 12, 19),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_ih_222'), isFalse);
  });

  test('GH 첨부파일 링크는 공고로 넣지 않는다', () async {
    const html = '''
      <table class="board_tbl"><tbody>
        <tr>
          <td>1</td><td>행복주택</td>
          <td><a href="#a" data-pbancNo="477" data-pbancKndCd="01">행복주택 입주자 모집 공고</a></td>
          <td>남양주시</td>
          <td><a href="?mode=download">행복주택 모집공고.hwp</a></td>
          <td>2026-12-18</td><td>2026-12-31</td><td>접수중</td><td></td><td>10</td>
        </tr>
      </tbody></table>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        'https://apply.gh.or.kr/robots.txt': 'User-agent: *\nAllow: /',
        HousingBoardFetch.ghList: html,
        'https://apply.gh.or.kr/sb/sr/sr7150/selectPbancDetailView.do?pbancKndCd=01&pbancNo=477': detail,
      }),
      now: () => DateTime.utc(2026, 12, 19),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.where((item) => item.id.startsWith('local_gh_') && item.id != 'local_gh_portal').length, 1);
    expect(page.items.any((item) => item.title.contains('.hwp')), isFalse);
  });

  test('GH 당첨자 발표 글은 공고로 넣지 않는다', () async {
    const html = '''
      <table class="board_tbl"><tbody>
        <tr>
          <td>1</td><td>행복주택</td>
          <td><a href="#a" data-pbancNo="250" data-pbancKndCd="01">행복주택 예비입주자 발표</a></td>
          <td>남양주시</td><td></td>
          <td>2026-12-18</td><td>2026-12-31</td><td>접수마감</td><td></td><td>10</td>
        </tr>
      </tbody></table>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        'https://apply.gh.or.kr/robots.txt': 'User-agent: *\nAllow: /',
        HousingBoardFetch.ghList: html,
        'https://apply.gh.or.kr/sb/sr/sr7150/selectPbancDetailView.do?pbancKndCd=01&pbancNo=250': detail,
      }),
      now: () => DateTime.utc(2026, 12, 19),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_gh_sr7150-250'), isFalse);
  });

  test('당첨자 발표 글은 모집 공고로 넣지 않는다', () async {
    const html = '''
      <a onclick="getDetailView('777')">행복주택 당첨자 발표</a>
    ''';
    const detail = '접수기간 : 2026. 10. 01. ~ 2026. 10. 20. 신청자격 : 무주택 청년';
    final fetcher = MemoryCatalogFetcher({
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=777&multi_itm_seq=1': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=777&multi_itm_seq=2': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=777&multi_itm_seq=3': detail,
    });
    final repo = LocalHousingRepository(saved: _MemorySaved(), fetcher: fetcher);
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_sh_777'), isFalse);
  });

  test('iH 사이드바 규정 링크는 공고로 넣지 않는다', () async {
    const html = '''
      <a href="/main/bbs/bbsMsgDetail.do?msg_seq=72&bcd=com_regul">내부규정</a>
      <p class="title"><a href="/main/bbs/bbsMsgDetail.do?msg_seq=4536&amp;cate1=general&amp;bcd=notice&amp;pgdiv=general&amp;pgno=1">행복주택 입주자 모집</a></p>
    ''';
    const detail = '접수기간 : 2026. 11. 01. ~ 2026. 11. 10. 신청자격 : 무주택';
    final fetcher = MemoryCatalogFetcher({
      HousingBoardFetch.ihList: html,
      'https://www.ih.co.kr/main/bbs/bbsMsgDetail.do?bcd=notice&cate1=general&msg_seq=4536&pgdiv=general': detail,
      'https://www.ih.co.kr/main/bbs/bbsMsgDetail.do?bcd=notice&cate1=general&msg_seq=72&pgdiv=general': detail,
    });
    final repo = LocalHousingRepository(saved: _MemorySaved(), fetcher: fetcher);
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_ih_72'), isFalse);
  });

  test('GH 수집이 실패하면 캐시의 GH 공고를 남긴다', () async {
    SharedPreferences.setMockInitialValues({
      'eay.local.housing.v1':
          '{"savedAt":"2026-12-20T00:00:00.000Z","items":[{"id":"local_gh_811","title":"연천BIX 경기행복주택 기업체 기숙사 추가모집 공고","organization":"경기주택도시공사","sourceLabel":"GH경기주택도시공사","sido":"경기","url":"https://apply.gh.or.kr","supplyType":"happy_housing","supplyTypeLabel":"행복주택","applicationEnd":"2027-01-15"}]}',
    });
    final prefs = await SharedPreferences.getInstance();
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher(
        {
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=1': detail,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=2': detail,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=3': detail,
        },
        failHosts: {'apply.gh.or.kr', 'www.gh.or.kr'},
      ),
      cache: CatalogCache(prefs, 'eay.local.housing.v1'),
      now: () => DateTime.utc(2026, 12, 21),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_sh_123'), isTrue);
    expect(page.items.any((item) => item.id == 'local_gh_811'), isTrue);
  });

  test('청약홈 수집이 실패하면 캐시의 청약홈 공고를 남긴다', () async {
    SharedPreferences.setMockInitialValues({
      'eay.local.housing.v1':
          '{"savedAt":"2026-12-20T00:00:00.000Z","items":[{"id":"local_applyhome_apt_1","title":"서면 지원 더뷰 드림아파트","organization":"청약홈","sourceLabel":"청약홈","sido":"부산","url":"https://www.applyhome.co.kr","supplyType":"private_sale","supplyTypeLabel":"민간분양","applicationEnd":"2027-01-06"}]}',
    });
    final prefs = await SharedPreferences.getInstance();
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher(
        {
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=1': detail,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=2': detail,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=3': detail,
        },
        failHosts: {'www.applyhome.co.kr'},
      ),
      cache: CatalogCache(prefs, 'eay.local.housing.v1'),
      now: () => DateTime.utc(2026, 12, 21),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_sh_123'), isTrue);
    expect(page.items.any((item) => item.id == 'local_applyhome_apt_1'), isTrue);
  });

  test('iH 수집이 실패하면 캐시의 iH 공고를 남긴다', () async {
    SharedPreferences.setMockInitialValues({
      'eay.local.housing.v1':
          '{"savedAt":"2026-12-20T00:00:00.000Z","items":[{"id":"local_ih_4468","title":"영구임대 예비입주자 모집 공고","organization":"인천도시공사","sourceLabel":"iH인천도시공사","sido":"인천","url":"https://www.ih.co.kr","supplyType":"permanent_rental","supplyTypeLabel":"영구임대","applicationEnd":"2026-11-13"}]}',
    });
    final prefs = await SharedPreferences.getInstance();
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher(
        {
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=1': detail,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=2': detail,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=3': detail,
        },
        failHosts: {'www.ih.co.kr'},
      ),
      cache: CatalogCache(prefs, 'eay.local.housing.v1'),
      now: () => DateTime.utc(2026, 12, 21),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_sh_123'), isTrue);
    expect(page.items.any((item) => item.id == 'local_ih_4468'), isTrue);
  });

  test('상세를 못 가져오면 그 공고는 목록에 넣지 않는다', () async {
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    final fetcher = MemoryCatalogFetcher({
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
    });
    final repo = LocalHousingRepository(saved: _MemorySaved(), fetcher: fetcher);
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_sh_123'), isFalse);
  });

  test('게시판을 못 가져오면 기관 주소만 남긴다', () async {
    final fetcher = MemoryCatalogFetcher({}, failHosts: {'www.i-sh.co.kr', 'www.ih.co.kr', 'www.gh.or.kr', 'apply.gh.or.kr'});
    final repo = LocalHousingRepository(saved: _MemorySaved(), fetcher: fetcher);
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items, isNotEmpty);
    expect(page.items.every((item) => item.url != null && item.url!.startsWith('https://')), isTrue);
    expect(page.items.any((item) => item.id == 'local_lh_portal'), isTrue);
    expect(fetcher.requested.any((uri) => uri.host.contains('data.go.kr') || uri.host.contains('odcloud')), isFalse);
  });

  test('조회 기간보다 오래 게시된 GH 상시 공고를 버리면 실패한다', () async {
    const html = '''
      <table class="board_tbl"><tbody>
        <tr>
          <td>1</td><td>행복주택</td>
          <td><a href="#a" data-pbancNo="811" data-pbancKndCd="01">연천BIX 경기행복주택 기업체 기숙사 추가모집 공고</a></td>
          <td>연천군</td><td></td>
          <td>2026-08-24</td><td>-</td><td>-</td><td></td><td>10</td>
        </tr>
      </tbody></table>
    ''';
    const detail = '온라인접수기간 : 2026.09.01 09:00 ~ 신청자격 : 무주택';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        'https://apply.gh.or.kr/robots.txt': 'User-agent: *\nAllow: /',
        HousingBoardFetch.ghList: html,
        'https://apply.gh.or.kr/sb/sr/sr7150/selectPbancDetailView.do?pbancKndCd=01&pbancNo=811': detail,
      }),
      now: () => DateTime.utc(2026, 12, 24),
    );
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    final item = page.items.firstWhere((e) => e.id == 'local_gh_sr7150-811');
    expect(item.applicationStart, '2026-09-01');
    expect(item.applicationEnd, isNull);
  });

  test('GH 마감일 당일 접수마감인데 마감일을 어제로 당기면 실패한다', () async {
    const html = '''
      <table class="board_tbl"><tbody>
        <tr>
          <td>1</td>
          <td>장기전세</td>
          <td><a href="#a" data-pbancNo="931" data-pbancKndCd="01">안산 장기전세주택 예비입주자 모집</a></td>
          <td>안산시</td>
          <td></td>
          <td>2026-12-11</td>
          <td>2026-12-22</td>
          <td>접수마감</td>
          <td>확인</td>
          <td>10</td>
        </tr>
      </tbody></table>
    ''';
    const detail = '온라인접수기간 : 2026. 12. 12. ~ 2026. 12. 22. 신청자격 : 무주택';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        'https://apply.gh.or.kr/robots.txt': 'User-agent: *\nAllow: /',
        HousingBoardFetch.ghList: html,
        'https://apply.gh.or.kr/sb/sr/sr7150/selectPbancDetailView.do?pbancKndCd=01&pbancNo=931': detail,
      }),
      now: () => DateTime.utc(2026, 12, 22),
    );
    final closed = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'closed'}),
      profile: ApplicantProfile.empty,
    );
    final hit = closed.items.where((item) => item.id == 'local_gh_sr7150-931');
    expect(hit, isNotEmpty);
    expect(hit.first.applicationEnd, '2026-12-22');
    expect(hit.first.status.name, 'closed');
    final open = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(open.items.any((item) => item.id == 'local_gh_sr7150-931'), isFalse);
  });

  test('칸이 닫히지 않은 GH 목록의 접수마감 공고는 접수로 보지 않는다', () async {
    const html = '''
      <table class="board_tbl"><tbody>
        <tr>
          <td>1</td>
          <td>장기전세</td>
          <td><a href="#a" data-pbancNo="931" data-pbancKndCd="01">안산 장기전세주택 예비입주자 모집</a></td>
          <td>안산시
          <td></td>
          <td>2026-12-11</td>
          <td>2026-12-21
          <td>접수마감
          <td>확인</td>
          <td>10</td>
        </tr>
      </tbody></table>
    ''';
    const detail = '온라인접수기간 : 2026. 12. 12. ~ 2026. 12. 21. 신청자격 : 무주택';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        'https://apply.gh.or.kr/robots.txt': 'User-agent: *\nAllow: /',
        HousingBoardFetch.ghList: html,
        'https://apply.gh.or.kr/sb/sr/sr7150/selectPbancDetailView.do?pbancKndCd=01&pbancNo=931': detail,
      }),
      now: () => DateTime.utc(2026, 12, 22),
    );
    final open = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(open.items.any((item) => item.id == 'local_gh_sr7150-931'), isFalse);
    final closed = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'closed'}),
      profile: ApplicantProfile.empty,
    );
    expect(closed.items.any((item) => item.id == 'local_gh_sr7150-931'), isTrue);
  });

  test('GH robots 가 막으면 게시판을 가져오지 않는다', () async {
    const ghHtml = '<a data-pbancNo="99" data-pbancKndCd="01">경기 행복주택 모집</a>';
    final fetcher = MemoryCatalogFetcher({
      'https://apply.gh.or.kr/robots.txt': 'User-agent: *\nDisallow: /',
      HousingBoardFetch.ghList: ghHtml,
    });
    final repo = LocalHousingRepository(saved: _MemorySaved(), fetcher: fetcher);
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_gh_sr7150-99'), isFalse);
    expect(fetcher.requested.any((uri) => uri.toString() == HousingBoardFetch.ghList), isFalse);
  });

  test('다음 가져오기가 실패하면 직전 공고와 주소 항목을 함께 보여 준다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cache = CatalogCache(prefs, 'eay.local.housing.v1');
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택';
    final first = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=1': detail,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=2': detail,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=3': detail,
      }),
      cache: cache,
      now: () => DateTime.utc(2026, 12, 10),
    );
    await first.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);

    final second = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({}, failHosts: {'www.i-sh.co.kr', 'www.ih.co.kr', 'www.gh.or.kr', 'apply.gh.or.kr'}),
      cache: cache,
      now: () => DateTime.utc(2026, 12, 10),
    );
    final page = await second.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_sh_123'), isTrue);
    expect(page.items.any((item) => item.id == 'local_lh_portal'), isTrue);
  });

  test('동시에 목록과 메타를 불러도 게시판을 한 번만 가져온다', () async {
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택';
    final fetcher = MemoryCatalogFetcher({
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=1': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=2': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=3': detail,
    });
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: fetcher,
      now: () => DateTime.utc(2026, 12, 10),
    );
    await Future.wait([
      repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty),
      repo.fetchMeta(),
    ]);
    final listCalls = fetcher.requested.where((uri) => uri.path.contains('list.do') && uri.queryParameters['page'] == '1').length;
    expect(listCalls, 3);
  });

  test('당첨자 발표 날짜가 없으면 상세 발표일을 비운다', () async {
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택 당첨자 발표는 개별 문자로 안내합니다.';
    final fetcher = MemoryCatalogFetcher({
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=1': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=2': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=3': detail,
    });
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: fetcher,
      now: () => DateTime.utc(2026, 12, 10),
    );
    final notice = await repo.getNotice('local_sh_123', profile: ApplicantProfile.empty);
    expect(notice.winnerAnnouncementDate, isNull);
  });

  test('SH 목록을 가져오면 공고와 주소 항목을 함께 보여 준다', () async {
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택';
    final fetcher = MemoryCatalogFetcher({
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=1': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=2': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=3': detail,
    });
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: fetcher,
      now: () => DateTime.utc(2026, 12, 10),
    );
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_sh_123'), isTrue);
    expect(page.items.any((item) => item.id == 'local_lh_portal'), isTrue);
  });

  test('SH 상세의 당첨자 발표일을 로컬 상세에 보여 준다', () async {
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택 당첨자 발표 : 2027.03.15.';
    final fetcher = MemoryCatalogFetcher({
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=1': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=2': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=3': detail,
    });
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: fetcher,
      now: () => DateTime.utc(2026, 12, 10),
    );
    final notice = await repo.getNotice('local_sh_123', profile: ApplicantProfile.empty);
    expect(notice.winnerAnnouncementDate, '2027-03-15');
  });

  test('오피스텔 공고는 아파트 필터에서 빠진다', () async {
    const html = '''
      <a onclick="getDetailView('321')">행복주택 오피스텔 입주자 모집</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 20. 신청자격 : 무주택';
    final fetcher = MemoryCatalogFetcher({
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=321&multi_itm_seq=1': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=321&multi_itm_seq=2': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=321&multi_itm_seq=3': detail,
    });
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: fetcher,
      now: () => DateTime.utc(2026, 12, 10),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(housingTypes: {'apartment'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items.any((item) => item.id == 'local_sh_321'), isFalse);
  });

  test('상세 접수기간이 있으면 마감일과 공고 발췌를 채운다', () async {
    const html = '''
      <a onclick="getDetailView('123')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 20. 신청자격 : 무주택 청년. 공급 세대수 : 12세대';
    final fetcher = MemoryCatalogFetcher({
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=1': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=2': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=3': detail,
    });
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: fetcher,
      now: () => DateTime.utc(2026, 12, 10),
    );
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    final item = page.items.firstWhere((e) => e.id == 'local_sh_123');
    expect(item.applicationEnd, '2026-12-20');
    expect(item.applicationStart, '2026-12-01');
    expect(item.eligibilityText, contains('무주택'));
    final detailPage = await repo.getNotice('local_sh_123', profile: ApplicantProfile.empty);
    expect(detailPage.eligibilityText, contains('무주택'));
  });

  test('GH 주택 모집 공고는 목록에 넣는다', () async {
    const html = '''
      <table class="board_tbl"><tbody>
        <tr>
          <td>1</td><td>행복주택</td>
          <td><a href="#a" data-pbancNo="301" data-pbancKndCd="01">다산 경기행복주택 입주자 모집공고</a></td>
          <td>남양주시</td><td></td>
          <td>2026-12-18</td><td>2026-12-31</td><td>접수중</td><td></td><td>10</td>
        </tr>
      </tbody></table>
    ''';
    const detail = '온라인접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        'https://apply.gh.or.kr/robots.txt': 'User-agent: *\nAllow: /',
        HousingBoardFetch.ghList: html,
        'https://apply.gh.or.kr/sb/sr/sr7150/selectPbancDetailView.do?pbancKndCd=01&pbancNo=301': detail,
      }),
      now: () => DateTime.utc(2026, 12, 19),
    );
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_gh_sr7150-301'), isTrue);
  });

  test('첨부 공고문에서 접수기간과 신청자격을 채운다', () async {
    const html = '''
      <a onclick="getDetailView('557')">청년안심주택 모집 NEW</a>
    ''';
    const detail = '''
      <table><tr><td>등록일</td><td>2026-12-10</td></tr></table>
      <script>initParam.downList = [{"brdId":"GS0401","seq":"557","fileSeq":"1","fileSize":"12","oriFileNm":"모집공고.pdf","fileTp":"A"}];</script>
    ''';
    final pdf = _minimalPdf('접수기간 : 2026. 12. 01. ~ 2026. 12. 31. 신청자격 : 무주택 세대구성원으로서 공고일 현재 해당 지역에 거주하는 청년');
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher(
        {
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=557&multi_itm_seq=1': detail,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=557&multi_itm_seq=2': detail,
          'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=557&multi_itm_seq=3': detail,
        },
        files: {
          'https://www.i-sh.co.kr/main/com/file/innoFD.do?brdId=GS0401&seq=557&fileTp=A&fileSeq=1': pdf,
        },
      ),
      now: () => DateTime.utc(2026, 12, 10),
    );
    final page = await repo.searchNotices(filters: HousingFilters.initial, profile: ApplicantProfile.empty);
    final item = page.items.firstWhere((e) => e.id == 'local_sh_557');
    expect(item.applicationStart, '2026-12-01');
    expect(item.applicationEnd, '2026-12-31');
    expect(item.eligibilityText, contains('무주택'));
  });

  test('청약신청 일정이 본문에 있으면 마감일을 채운다', () async {
    const html = '''
      <a onclick="getDetailView('315155')">제52차 장기전세주택 입주자 모집공고</a>
    ''';
    const detail = '''
      <table><tr><td>등록일</td><td>2026-12-21</td></tr>
      <tr><td>신청자격</td><td>서울특별시에 거주하는 무주택세대구성원</td></tr>
      <tr><td>청약신청 일정</td><td>[1순위] 2027. 1. 14. ~ 2027. 1. 15. [2순위] 2027. 1. 18. [3·4순위] 2027. 1. 19.</td></tr>
      </table>
    ''';
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: MemoryCatalogFetcher({
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=315155&multi_itm_seq=1': detail,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=315155&multi_itm_seq=2': detail,
        'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=315155&multi_itm_seq=3': detail,
      }),
      now: () => DateTime.utc(2026, 12, 21),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial.copyWith(statuses: {'open', 'upcoming', 'closed'}),
      profile: ApplicantProfile.empty,
    );
    final item = page.items.firstWhere((e) => e.id == 'local_sh_315155');
    expect(item.applicationStart, '2027-01-14');
    expect(item.applicationEnd, '2027-01-19');
  });

  test('행복주택은 무주택만으로 신청 가능이 되지 않는다', () async {
    const html = '''
      <a onclick="getDetailView('123')">행복주택 입주자 모집</a>
    ''';
    const detail = '접수기간 : 2026. 12. 01. ~ 2026. 12. 20. 신청자격 : 무주택';
    final fetcher = MemoryCatalogFetcher({
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=1&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=3&page=1': html,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=1': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=2': detail,
      'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=123&multi_itm_seq=3': detail,
    });
    final repo = LocalHousingRepository(
      saved: _MemorySaved(),
      fetcher: fetcher,
      now: () => DateTime.utc(2026, 12, 10),
    );
    final page = await repo.searchNotices(
      filters: HousingFilters.initial,
      profile: const ApplicantProfile(isHomeless: true),
    );
    final item = page.items.firstWhere((e) => e.id == 'local_sh_123');
    expect(item.eligibility?.verdict.name, isNot('eligible'));
  });

  test('청약홈 공식 목록에서 당일 APT·잔여세대 공고를 읽는다', () async {
    const apt = '''
      <table><tbody>
        <tr data-pbno="2026000651" data-hmno="2026000651" data-honm="영등포자이 디그니티(조합원 취소분)">
          <td>서울</td><td>민영</td><td>분양주택</td>
          <td>영등포자이 디그니티(조합원 취소분)</td><td>지에스건설 주식회사</td><td>☎ 02-2052-0180</td>
          <td>2026-12-23</td><td>2027-01-04 ~ 2027-01-06</td><td>2027-01-12</td>
          <td>사업주체문의</td><td>경쟁률</td>
        </tr>
      </tbody></table>
    ''';
    const remndr = '''
      <table><tbody>
        <tr data-pbno="2026930052" data-hmno="2026930052" data-honm="평택지제역자이">
          <td>경기</td><td>불법행위 재공급</td>
          <td>평택지제역자이</td><td>교보자산신탁(주)</td>
          <td>2026-12-23</td><td>2026-12-28 ~ 2026-12-28</td><td>2027-01-04</td><td>경쟁률</td>
        </tr>
      </tbody></table>
    ''';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({
        'https://www.applyhome.co.kr/ai/aia/selectAPTLttotPblancListView.do?pageIndex=1': apt,
        'https://www.applyhome.co.kr/ai/aia/selectAPTRemndrLttotPblancListView.do?pageIndex=1': remndr,
      }),
    ).load(today: '2026-12-23');
    final dignity = items.firstWhere((item) => item.title.contains('영등포자이 디그니티'));
    expect(dignity.applicationStart, '2027-01-04');
    expect(dignity.applicationEnd, '2027-01-06');
    expect(dignity.sido, '서울');
    final jije = items.firstWhere((item) => item.title.contains('평택지제역자이'));
    expect(jije.applicationStart, '2026-12-28');
    expect(jije.sido, '경기');
  });

  test('LH 공식 목록에서 당일 임대 공고를 읽는다', () async {
    const html = '''
      <table><tbody>
        <tr>
          <td>48</td><td>매입임대</td>
          <td class="bbs_tit"><a href="javascript:" data-id1="2015122300021271" data-id2="03" data-id3="13" data-id4="26" class="wrtancInfoBtn"><span>2026년 4차 대구경북지역 청년매입임대 입주자 모집공고 <em class="day">1일전</em></span></a></td>
          <td>대구광역시 외</td><td></td><td>2026.12.31</td><td>2027.01.13</td><td>공고중</td><td>1</td>
        </tr>
      </tbody></table>
    ''';
    final items = await HousingBoardFetch(
      MemoryCatalogFetcher({HousingBoardFetch.lhList: html}),
    ).load(today: '2026-12-31');
    final item = items.firstWhere((row) => row.id == 'local_lh_2015122300021271');
    expect(item.applicationEnd, '2027-01-13');
    expect(item.sido, '대구');
    expect(item.receptionClosed, isFalse);
  });
}
