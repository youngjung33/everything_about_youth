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
}
