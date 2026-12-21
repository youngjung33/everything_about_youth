import 'package:everything_about_youth/core/local/board_text.dart';
import 'package:everything_about_youth/core/local/iso_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('잘못된 날짜는 파싱하지 않는다', () {
    expect(parseIsoDate('2026-13-01'), isNull);
    expect(parseIsoDate('2026-02-31'), isNull);
    expect(parseIsoDate(''), isNull);
  });

  test('당첨자 발표 제목은 모집 공고가 아니다', () {
    expect(isRecruitmentTitle('행복주택 당첨자 발표'), isFalse);
    expect(isRecruitmentTitle('상가 입주자 모집'), isFalse);
  });

  test('경쟁률 공지는 모집 공고가 아니다', () {
    expect(isRecruitmentTitle('행복주택 청약 경쟁률 공지'), isFalse);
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

  test('접수기간이 없으면 날짜를 비운다', () {
    final period = extractApplicationPeriod('신청자격 : 무주택');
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

  test('접수기간에서 시작과 마감을 읽는다', () {
    final period = extractApplicationPeriod('접수기간 : 2026. 12. 01. ~ 2026. 12. 20.');
    expect(period.start, '2026-12-01');
    expect(period.end, '2026-12-20');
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

  test('청약신청 일정에서 순위별 시작과 마지막 마감을 읽는다', () {
    final period = extractApplicationPeriod(
      '■ 청약신청 일정 ( 인터넷 및 방문 ) ○ [1 순위 ] 2027. 1. 14.( 목 ) 10:00 ~ 2027. 1. 15.( 금 ) 17:00 ○ [2 순위 ] 2027. 1. 18.( 월 ) 10:00 ~ 17:00 ○ [3·4 순위 ] 2027. 1. 19.( 화 ) 10:00 ~ 17:00 ■ 서류심사대상자 발표 : 2027. 2. 17.',
    );
    expect(period.start, '2027-01-14');
    expect(period.end, '2027-01-19');
  });

  test('모집 호수에서 세대수를 읽는다', () {
    expect(extractHouseholds('금회 모집호수 : 1,250호'), 1250);
  });

  test('공급호수 총 세대에서 세대수를 읽는다', () {
    expect(extractHouseholds('공급호수 : 총 1,582 세대 (예비입주자 모집 포함)'), 1582);
  });

  test('공급호수 개소 뒤 세대를 읽는다', () {
    expect(extractHouseholds('공급호수 : 2개소 4세대'), 4);
  });

  test('전용 제곱미터에서 면적 범위를 읽는다', () {
    expect(extractAreaRange('전용면적 36.5㎡ ~ 46.2㎡'), (min: 36.5, max: 46.2));
  });

  test('서울 단지명에서 시군구를 읽는다', () {
    expect(guessSeoulSigungu('2026-2차 신내의료안심주택 잔여세대 입주자 모집공고'), '중랑구');
    expect(guessSeoulSigungu('마곡 이음스테이(도전숙) 입주자 모집 공고'), '강서구');
  });
}
