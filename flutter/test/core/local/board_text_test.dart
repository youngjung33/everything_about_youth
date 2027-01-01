import 'package:everything_about_youth/core/local/board_text.dart';
import 'package:everything_about_youth/core/local/iso_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('예비입주자 입주자격완화 공고를 모집 공고가 아니라고 보면 실패한다', () {
    expect(isRecruitmentTitle('삼척도계·정선신동 국민임대주택 예비입주자 입주자격완화 공고'), isTrue);
  });

  test('예비입주자 자격완화 공고를 모집 공고가 아니라고 보면 실패한다', () {
    expect(isRecruitmentTitle('충주신한강변 국민임대주택 예비입주자 자격완화 공고[2026.10.13]'), isTrue);
  });

  test('마이홈 공고일부터 당첨자 발표일까지의 일반공급 일정을 접수로 보면 실패한다', () {
    final period = parseMyhomeApplicationPeriod(
      '모집공고일 2026년 09월 22일 일반공급 일정 2026년 09월 22일 ~ 2027년 01월 31일 당첨자 발표일 2027년 01월 31일 일정관련 안내사항 상세 일정은 반드시 공급기관 공고문을 다시한번 확인하시기 바랍니다. 주택열람 : 26. 9. 23(수) ~ 26.10.6(화) 신청 : 26.10.7(수) ~ 10.8(목) 입주대상자 발표 및 입주 : 27.1월경 예정',
    );
    expect(period.start, '2026-10-07');
    expect(period.end, '2026-10-08');
  });

  test('마이홈 우선공급 일정이 공고일부터 당첨자 발표일까지면 접수로 보면 실패한다', () {
    final period = parseMyhomeApplicationPeriod(
      '모집공고일 2026년 11월 30일 우선공급 일정 2026년 11월 30일 ~ 2027년 03월 31일 당첨자 발표일 2027년 03월 31일 일정관련 안내사항 상세 일정은 반드시 공급기관 공고문을 다시한번 확인하시기 바랍니다.',
    );
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('인터넷 청약접수만 가능 안내 뒤 예약신청기간을 청약 시작으로 보면 실패한다', () {
    final period = parseLhApplicationPeriod(
      "공고상태 공고중 마감일 2027.01.27 ※ 방문청약접수불가(인터넷 청약접수만 가능) 기타사항 ■ 관람예약 : 원활한 관람을 위하여 사전예약제로 운영합니다. - 예약신청기간 : ’27.01.04.(월) 10:00 ~ 01.24.(일) 16:00 공급일정 구분 신청일시 신청방법 다자녀특별 2027.01.25 10:00 ~ 2027.01.25 17:00 일반공급 2027.01.26 10:00 ~ 2027.01.27 17:00 당첨자발표일자 : 2027.02.17",
    );
    expect(period.start, '2027-01-25');
    expect(period.end, '2027-01-27');
  });

  test('인터넷 청약접수만 가능 안내 뒤 예약신청기간을 신청기간으로 보면 실패한다', () {
    final period = extractApplicationPeriod(
      "※ 방문청약접수불가(인터넷 청약접수만 가능) 기타사항 ■ 관람예약 : 원활한 관람을 위하여 사전예약제로 운영합니다. - 예약신청기간 : ’27.01.04.(월) 10:00 ~ 01.24.(일) 16:00",
    );
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('예약신청기간을 청약 시작으로 보면 실패한다', () {
    final period = parseLhApplicationPeriod(
      "공고상태 공고중 마감일 2027.01.27 예약신청기간 : ’27.01.04.(월) 10:00 ~ 01.24.(일) 16:00 공급일정 구분 신청일시 신청방법 다자녀특별 2027.01.25 10:00 ~ 2027.01.25 17:00 일반공급 2027.01.26 10:00 ~ 2027.01.27 17:00 당첨자발표일자 : 2027.02.17",
    );
    expect(period.start, '2027-01-25');
    expect(period.end, '2027-01-27');
  });

  test('공급일정 신청일시를 못 읽으면 실패한다', () {
    final period = parseLhApplicationPeriod(
      "공고상태 공고중 마감일 2027.01.19 공급일정 구분 신청일시 신청방법 사전청약당첨자 2027.01.11 10:00 ~ 2027.01.12 17:00 신혼부부 2027.01.18 10:00 ~ 2027.01.19 17:00 당첨자발표일자 : 2027.01.29",
    );
    expect(period.start, '2027-01-11');
    expect(period.end, '2027-01-19');
  });

  test('계약체결기간을 청약 마감으로 보면 실패한다', () {
    final period = parseLhApplicationPeriod(
      "공고상태 공고중 마감일 2027.01.19 신청일시 2027.01.11 10:00 ~ 2027.01.12 17:00 당첨자발표일자 : 2027.01.29 계약체결기간 : 2027.05.19 ~ 2027.05.21",
    );
    expect(period.start, '2027-01-11');
    expect(period.end, '2027-01-19');
  });

  test('예약신청기간을 신청기간으로 보면 실패한다', () {
    final period = extractApplicationPeriod("예약신청기간 : ’27.01.04.(월) 10:00 ~ 01.24.(일) 16:00");
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('마이홈 일반공급 일정을 못 읽으면 실패한다', () {
    final period = parseMyhomeApplicationPeriod(
      '모집공고일 2026년 12월 23일 일반공급 일정 1순위 2027년 01월 04일 ~ 2027년 01월 06일 당첨자 발표일 2027년 04월 02일',
    );
    expect(period.start, '2027-01-04');
    expect(period.end, '2027-01-06');
  });

  test('빈 접수기간 뒤 서류접수 마감을 공식 신청 마감으로 보면 실패한다', () {
    final period = parseLhApplicationPeriod(
      "공고상태 공고중 var sbscAcpStDt = '2027.01.04'; var sbscAcpClsgDt = '2027.01.06'; 접수기간 : 서류제출대상자 발표일 : 2027.01.08 서류접수기간 : 2027.01.11 ~ 2027.11.13 당첨자발표일 : 2027.03.11",
    );
    expect(period.start, '2027-01-04');
    expect(period.end, '2027-01-06');
  });

  test('스크립트 접수 마감이 있는데 빈 접수기간 라벨만 보면 실패한다', () {
    final period = parseLhApplicationPeriod(
      "공고상태 접수마감 <label id=\"sta_acpDt\"> </label> var sbscAcpStDt = '2026.12.16'; var sbscAcpClsgDt = '2026.12.22';",
    );
    expect(period.start, '2026-12-16');
    expect(period.end, '2026-12-22');
  });

  test('9999 스크립트 접수일을 실제 날짜로 보면 실패한다', () {
    final period = parseLhApplicationPeriod("var sbscAcpStDt = '9999.01.01'; var sbscAcpClsgDt = '9999.12.31';");
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('글자마다 띄어 쓴 접수기간 라벨을 못 읽으면 실패한다', () {
    final period = extractApplicationPeriod(
      '6. 본 게시글은 27. 1. 28. 일까지 게시될 예정입니다 . ▷ 접 수 기 간 : 2026.12.28.( 월 ) ~ 2027.01.04.( 월 ) 까지 ※ 계약자가 없는 경우 , 모집 완료 시까지 접수 진행 ▷ 대상자 발표 : 2027 년 01 월 05 일',
    );
    expect(period.start, '2026-12-28');
    expect(period.end, '2027-01-04');
    final recruiting = extractApplicationPeriod('모 집 기 간 : 2026.12.28 ~ 2027.01.04');
    expect(recruiting.start, '2026-12-28');
    expect(recruiting.end, '2027-01-04');
  });

  test('띄어 쓴 서류 접수기간을 신청 접수기간으로 보면 실패한다', () {
    for (final text in [
      '접 수 기 간 : 2026.12.28 ~ 2026.12.30 서류 접수 기간 : 2027.01.11 ~ 2027.01.13',
      '접수기간 : 2026.12.28 ~ 2026.12.30 서 류 접 수 기 간 : 2027.01.11 ~ 2027.01.13',
    ]) {
      final period = extractApplicationPeriod(text);
      expect(period.start, '2026-12-28');
      expect(period.end, '2026-12-30');
    }
  });

  test('등기접수일을 접수 라벨로 보고 일정표의 접수기간을 버리면 실패한다', () {
    final period = extractApplicationPeriod(
      'Ⅰ . 모집일정 모집공고 ⇨ 서류접수 ⇨ 자격심사 ⇨ 주택개방 ⇨ 대상자발표 ⇨ 계약체결 26.12.14 26.12.14~ 26.12.15 26.12.16 ~ 개별안내 * 상기 일정은 변경될 수 있음 1. 건물등기부등본 : 등기접수일 ( 미등기 주택인 경우에는 처리일 )',
    );
    expect(period.start, '2026-12-14');
    expect(period.end, '2026-12-15');
  });

  test('소진 시까지인 상시모집을 시작일에 마감하면 실패한다', () {
    final period = extractApplicationPeriod(
      '온라인접수기간 : 2026.09.01 09:00 ~ 접수처 정보 신청접수 일자 및 방법 - (신청일자) 2026. 9. 1.(화) 09:00 ∼ 호실 소진 시 까지',
    );
    expect(period.start, '2026-09-01');
    expect(period.end, isNull);
  });

  test('신청접수 라벨만 있어도 소진 시까지를 하루짜리로 읽으면 실패한다', () {
    final period = extractApplicationPeriod('신청접수 일자 및 방법 - (신청일자) 2026. 9. 1.(화) 09:00 ∼ 호실 소진 시 까지');
    expect(period.start, '2026-09-01');
    expect(period.end, isNull);
  });

  test('같은 회차의 모집완료시 문구 때문에 적힌 마감일을 버리면 실패한다', () {
    final same = extractApplicationPeriod(
      '접수기간 : 2026.08.12 ~ 2027.07.31 당첨자발표일 : 2027.07.31 · 접 수 기 간 : 2026.08.12(수) 10:00 ~ 모집완료시',
    );
    expect(same.start, '2026-08-12');
    expect(same.end, '2027-07-31');
    final other = extractApplicationPeriod('접수기간 : 2026.08.12 ~ 2026.08.20 접수기간 : 2026.09.01 ~ 모집완료시');
    expect(other.start, '2026-08-12');
    expect(other.end, isNull);
  });

  test('토지가 주택을 꾸미는 제목을 토지 매각으로 보고 버리면 실패한다', () {
    expect(isRecruitmentTitle('[토지지원 사회주택]유니버설디자인하우스_창동 입주자 모집 공고'), isTrue);
    expect(isRecruitmentTitle('토지지원리츠 사회주택 입주자 모집 공고'), isTrue);
    expect(isRecruitmentTitle('산업시설 근로자 기숙사 입주자 모집 공고'), isTrue);
    expect(isRecruitmentTitle('토지지원 임대주택 입주자 모집 공고'), isTrue);
  });

  test('주택 단지의 상가나 주택용 토지 공급을 모집 공고로 보면 실패한다', () {
    expect(isRecruitmentTitle('행복주택 단지 내 상가 입주자 모집 공고'), isFalse);
    expect(isRecruitmentTitle('단지 내 상가 임차인 모집 공고(국민임대주택)'), isFalse);
    expect(isRecruitmentTitle('단지 내 상가 수서아파트 임차인 모집 공고'), isFalse);
    expect(isRecruitmentTitle('근린생활시설(행복주택 1단지) 임차인 모집 공고'), isFalse);
    expect(isRecruitmentTitle('토지(단독주택용지) 공급 공고'), isFalse);
    expect(isRecruitmentTitle('주택 건설용 토지 매각 공고'), isFalse);
  });

  test('PDF에서 입주자격이 요약안내에 붙어 읽히면 발췌가 실패한다', () {
    expect(
      extractEligibilityExcerpt(
        '구분 입주자격요약안내 () 기업체 기숙사 - 중소기업기본법에 따른 중소기업이고신청일 기준 연천군 및 연접지역파주시 , (, 양주시동두천시포천시철원군에 본사 또는 공장이 소재한 중소기업중견',
      ),
      isNull,
    );
  });

  test('입주자 자격요건 발췌가 자 자격요건으로 시작하면 실패한다', () {
    expect(
      extractEligibilityExcerpt('Ⅰ. 입주자 자격요건과 Ⅳ. 입주자 선정기준 모두에 부합하는 자만 지원 가능합니다.'),
      startsWith('입주자 자격'),
    );
  });

  test('게시판 푸터 뒤에 첨부 입주자격이 있으면 발췌가 실패한다', () {
    expect(
      extractEligibilityExcerpt(
        '온라인접수기간 : 2026.09.01 09:00 ~ 2026.08.24. 경기주택도시공사 매입임대공급시설부 목록으로 개인정보처리방침 입주자격(요약안내) 기업체 기숙사 - 중소기업기본법에 따른 중소기업이고, 신청일 기준 연천군 및 연접지역(파주시, 양주시, 동두천시, 포천시, 철원군)에 본사 또는 공장이 소재한 중소기업',
      ),
      contains('파주시, 양주시'),
    );
  });

  test('붙어 있는 PDF 자격 뒤에 읽히는 HWP 자격이 있으면 발췌가 실패한다', () {
    final excerpt = extractEligibilityExcerpt(
      '구분 입주자격요약안내 () 기업체 기숙사 - 중소기업기본법에 따른 중소기업이고신청일 기준 연천군 및 연접지역파주시 입주자격(요약안내) 기업체 기숙사 - 중소기업기본법에 따른 중소기업이고, 신청일 기준 연천군 및 연접지역(파주시, 양주시, 동두천시, 포천시, 철원군)에 본사 또는 공장이 소재한 중소기업',
    );
    expect(excerpt, contains('파주시, 양주시'));
    expect(excerpt, isNot(contains('연접지역파주시')));
    expect(excerpt, startsWith('입주자격'));
  });

  test('GH 사이트 하단이 자격 발췌에 남으면 실패한다', () {
    expect(
      extractEligibilityExcerpt(
        '입주자격 및 제출서류 등 자세한 사항은 아래로 문의하여 주시기 바랍니다. 2026.12.24. 경기주택도시공사 매입임대공급시설부 목록으로 개인정보처리방침',
      ),
      isNot(contains('개인정보처리방침')),
    );
  });

  test('입주자격 발췌가 및 제출서류로 시작하면 실패한다', () {
    expect(
      extractEligibilityExcerpt('입주자격 및 제출서류 등 자세한 사항은 아래로 문의하여 주시기 바랍니다.'),
      startsWith('입주자격'),
    );
  });

  test('당첨자 발표 문구만 있고 날짜가 없으면 발표일을 비운다', () {
    expect(extractWinnerAnnouncementDate('당첨자 발표는 개별 문자로 안내합니다.'), isNull);
  });

  test('서류제출대상자 발표일을 당첨자 발표일로 보면 실패한다', () {
    expect(
      extractWinnerAnnouncementDate('서류제출대상자 발표일 : 2025.10.20 서류접수기간 : 2025.10.21 ~ 2025.10.24'),
      isNull,
    );
  });

  test('9999 당첨자 발표일은 비운다', () {
    expect(extractWinnerAnnouncementDate('당첨자발표일 : 9999.01.01'), isNull);
  });

  test('LH 메뉴의 인터넷 청약 때문에 서류접수 마감을 신청 마감으로 보면 실패한다', () {
    final period = extractApplicationPeriod(
      '인터넷 청약 청약신청내역 메뉴 공지사항 FAQ 부동산맵 임대주택 분양주택 고객서비스 마이페이지 관심공고 온라인 신청 온라인서류제출 접수기간 : 2025.09.29 ~ 2025.10.01 서류제출대상자 발표일 : 2025.10.20 서류접수기간 : 2025.10.21 ~ 2025.10.24 당첨자발표일 : 2026.02.02',
    );
    expect(period.start, '2025-09-29');
    expect(period.end, '2025-10-01');
  });

  test('서류접수기간을 접수기간으로 보면 실패한다', () {
    final period = extractApplicationPeriod('접수기간 : 2025.09.29 ~ 2025.10.01 서류접수기간 : 2025.10.21 ~ 2025.10.24');
    expect(period.start, '2025-09-29');
    expect(period.end, '2025-10-01');
  });

  test('단지별 신청접수일 중 더 이른 시작을 버리면 실패한다', () {
    final period = extractApplicationPeriod(
      "접수기간 : 2026.12.30 ~ 2026.12.30 단지별 공급일정은 공고문을 참조 신청접수일 : 가단지('26.12.29 화) 나단지('26.12.30 수) 당첨여부발표",
    );
    expect(period.start, '2026-12-29');
    expect(period.end, '2026-12-30');
  });

  test('여러 접수기간 중 첫 기간만 쓰면 실패한다', () {
    final period = extractApplicationPeriod('접수기간 : 2026.12.30 ~ 2026.12.30 다른 단지 접수기간 : 2026.12.29 ~ 2026.12.30');
    expect(period.start, '2026-12-29');
    expect(period.end, '2026-12-30');
  });

  test('빈 접수기간 뒤 서류제출대상자 발표일을 신청 시작으로 보면 실패한다', () {
    final period = extractApplicationPeriod(
      '접수기간 : 서류제출대상자 발표일 : 2027.01.08 서류접수기간 : 2027.01.11 ~ 2027.11.13 당첨자발표일 : 2027.03.11',
    );
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('빈 접수기간 뒤 서류접수 마감을 신청 마감으로 보면 실패한다', () {
    final period = extractApplicationPeriod(
      '접수기간 : 서류제출대상자 발표일 : 2026.12.31 서류접수기간 : 2027.01.04 ~ 2027.01.06 당첨자발표일 : 2027.03.25',
    );
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('일반매각 공고를 모집 공고가 아니라고 보면 실패한다', () {
    expect(isRecruitmentTitle('구월 공공임대주택 분양전환 후 공가세대 일반매각 공고'), isTrue);
  });

  test('매각 중지 공고를 모집 공고로 보면 실패한다', () {
    expect(isRecruitmentTitle('미분양 잔여세대 선착순 매각(공급) 중지 공고'), isFalse);
  });

  test('접수 사이트 안내 제목을 모집 공고로 보면 실패한다', () {
    expect(isRecruitmentTitle('일반매각 모집 접수 사이트 안내'), isFalse);
  });

  test('마감일 없는 온라인접수기간을 하루 접수로 보면 실패한다', () {
    final period = extractApplicationPeriod('온라인접수기간 : 2026.09.01 09:00 ~');
    expect(period.start, '2026-09-01');
    expect(period.end, isNull);
  });

  test('인터넷청약 안내 뒤 열린 온라인접수기간을 하루 접수로 보면 실패한다', () {
    final period = extractApplicationPeriod(
      '인터넷청약 진행상태가 보여지는 주택형 안내 테이블 주택형 전용면적 안내사항 공급일정 온라인접수기간 : 2026.09.01 09:00 ~ 접수처 정보',
    );
    expect(period.start, '2026-09-01');
    expect(period.end, isNull);
  });

  test('신청일시 뒤 운영시간 물결표를 열린 마감으로 보면 실패한다', () {
    final period = extractApplicationPeriod('■ 신청일정 및 장소 구분 신청일시 신청방법 무순위 공급 2026.11.23.(월) 09:00~17:30 인터넷 청약');
    expect(period.start, '2026-11-23');
    expect(period.end, '2026-11-23');
  });

  test('일정표의 본청약 접수일을 무순위 신청일로 보면 실패한다', () {
    final period = extractApplicationPeriod(
      '무순위 접수일 당첨자발표일 서류접수 계약체결 일정 2026.08.21.(금) 2026.11.18.(수) 2026.11.23.(월) 2026.11.30.(월) ■ 신청일정 및 장소 신청일시 2026.11.23.(월) 09:00~17:30',
    );
    expect(period.start, '2026-11-23');
    expect(period.end, '2026-11-23');
  });

  test('정정 사유의 접수일 변경 뒤 당첨발표일을 신청 마감으로 보면 실패한다', () {
    final period = extractApplicationPeriod(
      '정정사유 공고문 11p 순위별 접수일 변경, 예비입주자 당첨발표일 2027.03.31 → 2027.03.30 접수기간 : 2026.12.10 ~ 2026.12.14 서류제출대상자 발표일 : 2026.12.23 서류접수기간 : 2026.12.29 ~ 2026.12.31',
    );
    expect(period.start, '2026-12-10');
    expect(period.end, '2026-12-14');
  });

  test('신청접수 라벨의 기간을 못 읽으면 실패한다', () {
    final period = extractApplicationPeriod('❍ 신청접수 : 2026. 10.07(수) ~ 10.08(목)');
    expect(period.start, '2026-10-07');
    expect(period.end, '2026-10-08');
  });

  test('SH 3차 행복주택에서 서류제출 기간을 접수로 보면 실패한다', () {
    final period = extractApplicationPeriod(
      '■ 접수일 ○ 인터넷 접수: 2027. 1. 11.(월) 10:00 ~ 1. 13.(수) 17:00 ○ 방문 접수: 2027. 1. 12.(화) ~ 1. 13.(수) 10:00 ~ 17:00 ■ 서류심사 대상자 서류 제출 기간: 2027.02.01.(월) ~ 2027.02.03.(수)',
    );
    expect(period.end, isNot('2027-02-03'));
  });

  test('잘못된 날짜는 파싱하지 않는다', () {
    expect(parseIsoDate('2026-13-01'), isNull);
    expect(parseIsoDate('2026-02-31'), isNull);
    expect(parseIsoDate(''), isNull);
  });

  test('당첨자 발표 제목은 모집 공고가 아니다', () {
    expect(isRecruitmentTitle('행복주택 당첨자 발표'), isFalse);
    expect(isRecruitmentTitle('상가 입주자 모집'), isFalse);
  });

  test('토지 분양 제목은 모집 공고가 아니다', () {
    expect(isRecruitmentTitle('서울 토지 분양 입주자 모집 공고'), isFalse);
  });

  test('당첨선 공개 제목은 모집 공고가 아니다', () {
    expect(isRecruitmentTitle('광교 A17블록 공공분양주택 일반공급 청약 당첨선 공개'), isFalse);
  });

  test('공급일정 변경 안내는 모집 공고가 아니다', () {
    expect(isRecruitmentTitle('2025년 1차 미리내집 예비자 공급일정 변경 안내'), isFalse);
  });

  test('산업시설 임대 제목은 모집 공고가 아니다', () {
    expect(isRecruitmentTitle('판교 산업시설 및 창고 임대 입주 모집 공고'), isFalse);
  });

  test('경쟁률 공지는 모집 공고가 아니다', () {
    expect(isRecruitmentTitle('행복주택 청약 경쟁률 공지'), isFalse);
  });

  test('분양가격 공개 제목은 모집 공고가 아니다', () {
    expect(isRecruitmentTitle('고덕강일 3단지 토지임대부 분양주택 평균 건물분양가격 공개'), isFalse);
  });

  test('대출 출시 안내는 모집 공고가 아니다', () {
    expect(isRecruitmentTitle('뉴홈 전용 디딤돌대출(토지임대부 분양주택) 출시 안내'), isFalse);
  });

  test('모집호수에 숫자가 없으면 세대수를 비운다', () {
    expect(extractHouseholds('모집호수: 총 호'), isNull);
  });

  test('SH 3차 행복주택 재공급 호수를 못 읽으면 실패한다', () {
    expect(extractHouseholds('■ 공급호수: 재공급 486호(예비입주자 모집 포함)'), 486);
  });

  test('두 자리 연도 기간이 잘못되면 날짜를 비운다', () {
    final period = extractApplicationPeriod('접수기간 : 26.13.40. ~ 26.13.41.');
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('모집일정에 날짜가 없으면 기간을 비운다', () {
    final period = extractApplicationPeriod('모집일정 서류접수 후 개별 안내');
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('한지붕 모집일정 뒤 입주가능일은 접수 마감으로 보지 않는다', () {
    const text =
        'Ⅰ. 모집일정 모집공고 ⇨ 서류접수 ⇨ 자격심사 ⇨ 주택개방 ⇨ 대상자발표 ⇨ 계약체결 26.12.14 26.12.14~ 26.12.15 26.12.16 ~ 개별안내 개별안내 개별안내 ※ 입주가능일 : 2027 년 02 월 10 일';
    final period = extractApplicationPeriod(text);
    expect(period.end, isNot('2027-02-10'));
  });

  test('접수기간이 없으면 날짜를 비운다', () {
    final period = extractApplicationPeriod('신청자격 : 무주택');
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('접수처 운영기간에 날짜가 없으면 기간을 비운다', () {
    final period = extractApplicationPeriod('접수처 운영기간 안내 소재지 지도보기');
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('청약접수 결과만 있으면 기간을 비운다', () {
    final period = extractApplicationPeriod('청약접수 결과 및 후순위 신청가능여부는 홈페이지에 게시합니다. 2027. 1. 18.');
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('청약신청 일정에 날짜가 없으면 기간을 비운다', () {
    final period = extractApplicationPeriod('청약신청 일정은 공고문을 확인하세요');
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('청약신청 일정 뒤 출생 기준일만 있으면 기간을 비운다', () {
    final period = extractApplicationPeriod(
      '청약신청 일정(선순위 접수마감 시 후순위 접수불가)을 반드시 확인하여 주시기 바랍니다. 2023년 3월 28일 이후 출생자녀가 있는 경우 가산 기준이 적용됩니다.',
    );
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('접수기간이 끝났다는 문장만 있으면 기간을 비운다', () {
    final period = extractApplicationPeriod('접수기간이 끝난 이후부터 홈페이지에서 주소를 수정할 수 있습니다. 2027. 07. 02.');
    expect(period.start, isNull);
    expect(period.end, isNull);
  });

  test('공급 호수 표기가 없으면 세대수를 비운다', () {
    expect(extractHouseholds('입주자 모집 공고'), isNull);
  });

  test('모집세대수 호 표기는 공급 세대수로 보지 않는다', () {
    expect(extractHouseholds('신청자 수가 모집세대수 3호 주택 기준을 넘으면'), isNull);
  });

  test('공급호수가 개소만 있으면 세대수를 비운다', () {
    expect(extractHouseholds('공급호수 : 2개소'), isNull);
  });

  test('동호수 호 공급대상은 세대수로 보지 않는다', () {
    expect(extractHouseholds('공급주택 : 대명파크힐 501 호 공급대상 방개수 면적'), isNot(501));
    expect(extractHouseholds('공급주택 : 대명파크힐 501 호 공급대상 방개수 면적'), isNull);
  });

  test('단지명도 구 이름도 없으면 서울 시군구를 비운다', () {
    expect(guessSeoulSigungu('장기전세주택 입주자 모집공고'), isNull);
  });

  test('면적 단위가 없으면 면적을 비운다', () {
    expect(extractAreaRange('맞벌이 200% 이하이며 면적 기준은 공고문을 확인'), (min: null, max: null));
  });

  test('이하·초과 표기만 있는 제곱미터는 면적 범위로 보지 않는다', () {
    expect(extractAreaRange('주택관리번호: (85㎡이하) (85㎡초과)'), (min: null, max: null));
  });

  test('입주대상자라는 말만 있으면 자격 발췌를 비운다', () {
    expect(extractEligibilityExcerpt('입주대상자 발표 이후 계약'), isNull);
  });

  test('HTML 엔 줄바꿈 없는 공백만 있으면 본문에 그대로 남기지 않는다', () {
    expect(htmlToPlain('신청자격&nbsp;:&nbsp;무주택'), isNot(contains('&nbsp;')));
  });

  test('모집 제목은 공고로 본다', () {
    expect(isRecruitmentTitle('청년안심주택 모집'), isTrue);
  });

  test('토지임대부 사회주택 모집 제목은 공고로 본다', () {
    expect(isRecruitmentTitle('[토지임대부 사회주택] 옥류서원 입주자 모집 공고문'), isTrue);
  });

  test('접수처 운영기간에서 시작과 마감을 읽는다', () {
    final period = extractApplicationPeriod('접수처 운영기간 2026.11.13~2026.12.10 안내사항');
    expect(period.start, '2026-11-13');
    expect(period.end, '2026-12-10');
  });

  test('동작구 잔여세대 당첨자 발표일을 읽는다', () {
    expect(extractWinnerAnnouncementDate('■ 당첨자 발표 : 2027.03.15.(월) 17시 이후'), '2027-03-15');
  });

  test('접수기간에서 시작과 마감을 읽는다', () {
    final separated = extractApplicationPeriod(
      '접수기간 : 2026.12.28 ~ 2026.12.30 서류제출대상자 발표일 : 2026.12.31 서류접수기간 : 2027.01.04 ~ 2027.01.06',
    );
    expect(separated.start, '2026-12-28');
    expect(separated.end, '2026-12-30');
    final period = extractApplicationPeriod('접수기간 : 2026. 12. 01. ~ 2026. 12. 20.');
    expect(period.start, '2026-12-01');
    expect(period.end, '2026-12-20');
  });

  test('SH 3차 행복주택 접수일에서 인터넷 접수 기간을 읽는다', () {
    final period = extractApplicationPeriod(
      '■ 접수일 ○ 인터넷 접수: 2027. 1. 11.(월) 10:00 ~ 1. 13.(수) 17:00 ○ 방문 접수: 2027. 1. 12.(화) ~ 1. 13.(수)',
    );
    expect(period.start, '2027-01-11');
    expect(period.end, '2027-01-13');
  });

  test('신청일정 하루 접수의 시작과 마감을 읽는다', () {
    final period = extractApplicationPeriod('■ 신청일정 및 장소 신청일시 2026.11.23.(월) 09:00 ~ 17:30');
    expect(period.start, '2026-11-23');
    expect(period.end, '2026-11-23');
  });

  test('정정 공고 본문의 접수기간에서 시작과 마감을 읽는다', () {
    final period = extractApplicationPeriod(
      '정정사유 순위별 접수일 변경 접수기간 : 2026.12.10 ~ 2026.12.14 서류접수기간 : 2026.12.29 ~ 2026.12.31',
    );
    expect(period.start, '2026-12-10');
    expect(period.end, '2026-12-14');
  });

  test('모집신청일 한국어 기간에서 시작과 마감을 읽는다', () {
    final period = extractApplicationPeriod('접수기간: 모집공고일 이후 상시 접수 (모집신청일: 2026년 12월 17일(목) ~ 2026년 12월 23일(수))');
    expect(period.start, '2026-12-17');
    expect(period.end, '2026-12-23');
  });

  test('HTML 공백 엔티티를 풀어 본문으로 만든다', () {
    expect(htmlToPlain('신청자격&nbsp;:&nbsp;무주택'), '신청자격 : 무주택');
  });

  test('GH 두 자리 연도 접수기간에서 시작과 마감을 읽는다', () {
    final period = extractApplicationPeriod('인터넷/현장접수기간 : `26.12.21.(월) ~ 12.24.(목) 10:00~16:00');
    expect(period.start, '2026-12-21');
    expect(period.end, '2026-12-24');
  });

  test('입주대상자 자격요건에서 발췌를 읽는다', () {
    expect(extractEligibilityExcerpt('Ⅲ. 입주대상자 자격요건 공고일 현재 미혼 청년이며 무주택자여야 합니다.'), contains('미혼 청년'));
  });

  test('모집일정 표에서 첫 접수 기간을 읽는다', () {
    final period = extractApplicationPeriod(
      'Ⅰ. 모집일정 입주자 모집공고 ⇨ 서류접수 ⇨ 서류심사 ⇨ 면접심사 ⇨ 합격자발표 2026.12.15.(화)~ 2027.01.03.(일) 2026.12.15.(화)~ 2027.01.03.(일) 23:59',
    );
    expect(period.start, '2026-12-15');
    expect(period.end, '2027-01-03');
  });

  test('한지붕 서류접수에서 시작과 마감을 읽는다', () {
    const text =
        'Ⅰ. 모집일정 모집공고 ⇨ 서류접수 ⇨ 자격심사 ⇨ 주택개방 ⇨ 대상자발표 ⇨ 계약체결 26.12.14 26.12.14~ 26.12.15 26.12.16 ~ 개별안내 개별안내 개별안내 ※ 입주가능일 : 2027 년 02 월 10 일';
    final period = extractApplicationPeriod(text);
    expect(period.start, '2026-12-14');
    expect(period.end, '2026-12-15');
  });

  test('청약신청 일정에서 순위별 시작과 마지막 마감을 읽는다', () {
    final period = extractApplicationPeriod(
      '■ 청약신청 일정 ( 인터넷 및 방문 ) ○ [1 순위 ] 2027. 1. 14.( 목 ) 10:00 ~ 2027. 1. 15.( 금 ) 17:00 ○ [2 순위 ] 2027. 1. 18.( 월 ) 10:00 ~ 17:00 ○ [3·4 순위 ] 2027. 1. 19.( 화 ) 10:00 ~ 17:00 ■ 서류심사대상자 발표 : 2027. 2. 17.',
    );
    expect(period.start, '2027-01-14');
    expect(period.end, '2027-01-19');
  });

  test('모집호수 총 호에서 공급 호수를 읽는다', () {
    expect(extractHouseholds('모집호수: 총 2호'), 2);
  });

  test('모집 호수에서 세대수를 읽는다', () {
    expect(extractHouseholds('금회 모집호수 : 1,250호'), 1250);
  });

  test('공급호수 총 세대에서 세대수를 읽는다', () {
    expect(extractHouseholds('공급호수 : 총 1,582 세대 (예비입주자 모집 포함)'), 1582);
  });

  test('SH 3차 행복주택 공급호수에서 재공급 호수를 읽는다', () {
    expect(extractHouseholds('■ 공급호수: 재공급 486호(예비입주자 모집 포함)'), 486);
  });

  test('공급호수 개소 뒤 세대를 읽는다', () {
    expect(extractHouseholds('공급호수 : 2개소 4세대'), 4);
  });

  test('모집호수 표에서 공급 호수를 읽는다', () {
    expect(
      extractHouseholds('모집호수 계 전용 공용 보증금 임대료 501 호 0 34.29 25.83 8.46 55,000,000 511,000 1 호 ※ 입주가능일 : 2027 년 02 월 10 일'),
      1,
    );
  });

  test('전용 제곱미터에서 면적 범위를 읽는다', () {
    expect(extractAreaRange('전용면적 36.5㎡ ~ 46.2㎡'), (min: 36.5, max: 46.2));
  });

  test('서울 단지명에서 시군구를 읽는다', () {
    expect(guessSeoulSigungu('2026-2차 신내의료안심주택 잔여세대 입주자 모집공고'), '중랑구');
    expect(guessSeoulSigungu('마곡 이음스테이(도전숙) 입주자 모집 공고'), '강서구');
  });
}
