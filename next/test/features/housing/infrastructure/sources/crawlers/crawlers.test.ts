import { describe, expect, it } from "vitest";
import { RobotsDisallowedError } from "@/common/infrastructure/crawler/crawl-fetcher";
import { SourceSkippedError } from "@/features/housing/application/ports/notice-source";
import { BoardCrawlerSource } from "@/features/housing/infrastructure/sources/crawlers/board-crawler";
import {
  extractAnnouncementDate,
  extractApplicationPeriod,
  parseMyhomeApplicationPeriod,
  extractEligibilityExcerpt,
  extractWinnerAnnouncementDate,
  extractHouseholds,
  guessSigungu,
  INCHEON_SIGUNGU,
  isRecruitmentTitle,
  looksLikeDroppedRecruitment,
  SEOUL_GU,
} from "@/features/housing/infrastructure/sources/crawlers/board-text";
import { ghStrategy, guessGhSigungu, parseGhDate } from "@/features/housing/infrastructure/sources/crawlers/gh/gh-strategy";
import { ihStrategy } from "@/features/housing/infrastructure/sources/crawlers/ih/ih-strategy";
import { shStrategy } from "@/features/housing/infrastructure/sources/crawlers/sh/sh-strategy";

const FETCHED_AT = "2026-10-12T03:00:00.000Z";

describe("board text 추출", () => {
  it("예비입주자 입주자격완화 공고를 모집 공고가 아니라고 보면 실패한다", () => {
    expect(isRecruitmentTitle("삼척도계·정선신동 국민임대주택 예비입주자 입주자격완화 공고")).toBe(true);
  });

  it("예비입주자 자격완화 공고를 모집 공고가 아니라고 보면 실패한다", () => {
    expect(isRecruitmentTitle("충주신한강변 국민임대주택 예비입주자 자격완화 공고[2026.10.13]")).toBe(true);
  });

  it("마이홈 공고일부터 당첨자 발표일까지의 일반공급 일정을 접수로 보면 실패한다", () => {
    expect(
      parseMyhomeApplicationPeriod(
        "모집공고일 2026년 09월 22일 일반공급 일정 2026년 09월 22일 ~ 2027년 01월 31일 당첨자 발표일 2027년 01월 31일 일정관련 안내사항 상세 일정은 반드시 공급기관 공고문을 다시한번 확인하시기 바랍니다. 주택열람 : 26. 9. 23(수) ~ 26.10.6(화) 신청 : 26.10.7(수) ~ 10.8(목) 입주대상자 발표 및 입주 : 27.1월경 예정",
      ),
    ).toEqual({ start: "2026-10-07", end: "2026-10-08" });
  });

  it("마이홈 우선공급 일정이 공고일부터 당첨자 발표일까지면 접수로 보면 실패한다", () => {
    expect(
      parseMyhomeApplicationPeriod(
        "모집공고일 2026년 11월 30일 우선공급 일정 2026년 11월 30일 ~ 2027년 03월 31일 당첨자 발표일 2027년 03월 31일 일정관련 안내사항 상세 일정은 반드시 공급기관 공고문을 다시한번 확인하시기 바랍니다.",
      ),
    ).toEqual({ start: null, end: null });
  });

  it("인터넷 청약접수만 가능 안내 뒤 예약신청기간을 신청기간으로 보면 실패한다", () => {
    expect(
      extractApplicationPeriod(
        "※ 방문청약접수불가(인터넷 청약접수만 가능) 기타사항 ■ 관람예약 : 원활한 관람을 위하여 사전예약제로 운영합니다. - 예약신청기간 : ’27.01.04.(월) 10:00 ~ 01.24.(일) 16:00",
      ),
    ).toEqual({ start: null, end: null });
  });

  it("예약신청기간을 신청기간으로 보면 실패한다", () => {
    expect(
      extractApplicationPeriod("예약신청기간 : ’27.01.04.(월) 10:00 ~ 01.24.(일) 16:00"),
    ).toEqual({ start: null, end: null });
  });

  it("글자마다 띄어 쓴 접수기간 라벨을 못 읽으면 실패한다", () => {
    expect(
      extractApplicationPeriod(
        "6. 본 게시글은 27. 1. 28. 일까지 게시될 예정입니다 . ▷ 접 수 기 간 : 2026.12.28.( 월 ) ~ 2027.01.04.( 월 ) 까지 ※ 계약자가 없는 경우 , 모집 완료 시까지 접수 진행 ▷ 대상자 발표 : 2027 년 01 월 05 일",
      ),
    ).toEqual({ start: "2026-12-28", end: "2027-01-04" });
    expect(extractApplicationPeriod("모 집 기 간 : 2026.12.28 ~ 2027.01.04")).toEqual({ start: "2026-12-28", end: "2027-01-04" });
  });

  it("띄어 쓴 서류 접수기간을 신청 접수기간으로 보면 실패한다", () => {
    expect(
      extractApplicationPeriod("접 수 기 간 : 2026.12.28 ~ 2026.12.30 서류 접수 기간 : 2027.01.11 ~ 2027.01.13"),
    ).toEqual({ start: "2026-12-28", end: "2026-12-30" });
    expect(
      extractApplicationPeriod("접수기간 : 2026.12.28 ~ 2026.12.30 서 류 접 수 기 간 : 2027.01.11 ~ 2027.01.13"),
    ).toEqual({ start: "2026-12-28", end: "2026-12-30" });
  });

  it("등기접수일을 접수 라벨로 보고 일정표의 접수기간을 버리면 실패한다", () => {
    expect(
      extractApplicationPeriod(
        "Ⅰ . 모집일정 모집공고 ⇨ 서류접수 ⇨ 자격심사 ⇨ 주택개방 ⇨ 대상자발표 ⇨ 계약체결 26.12.14 26.12.14~ 26.12.15 26.12.16 ~ 개별안내 * 상기 일정은 변경될 수 있음 1. 건물등기부등본 : 등기접수일 ( 미등기 주택인 경우에는 처리일 )",
      ),
    ).toEqual({ start: "2026-12-14", end: "2026-12-15" });
  });

  it("소진 시까지인 상시모집을 시작일에 마감하면 실패한다", () => {
    expect(
      extractApplicationPeriod(
        "온라인접수기간 : 2026.09.01 09:00 ~ 접수처 정보 신청접수 일자 및 방법 - (신청일자) 2026. 9. 1.(화) 09:00 ∼ 호실 소진 시 까지",
      ),
    ).toEqual({ start: "2026-09-01", end: null });
  });

  it("신청접수 라벨만 있어도 소진 시까지를 하루짜리로 읽으면 실패한다", () => {
    expect(extractApplicationPeriod("신청접수 일자 및 방법 - (신청일자) 2026. 9. 1.(화) 09:00 ∼ 호실 소진 시 까지")).toEqual({
      start: "2026-09-01",
      end: null,
    });
  });

  it("같은 회차의 모집완료시 문구 때문에 적힌 마감일을 버리면 실패한다", () => {
    expect(
      extractApplicationPeriod("접수기간 : 2026.08.12 ~ 2027.07.31 당첨자발표일 : 2027.07.31 · 접 수 기 간 : 2026.08.12(수) 10:00 ~ 모집완료시"),
    ).toEqual({ start: "2026-08-12", end: "2027-07-31" });
    // 시작일이 다른 상시 회차는 여전히 마감을 비운다
    expect(extractApplicationPeriod("접수기간 : 2026.08.12 ~ 2026.08.20 접수기간 : 2026.09.01 ~ 모집완료시")).toEqual({
      start: "2026-08-12",
      end: null,
    });
  });

  it("토지가 주택을 꾸미는 제목을 토지 매각으로 보고 버리면 실패한다", () => {
    expect(isRecruitmentTitle("[토지지원 사회주택]유니버설디자인하우스_창동 입주자 모집 공고")).toBe(true);
    expect(isRecruitmentTitle("토지지원리츠 사회주택 입주자 모집 공고")).toBe(true);
    expect(isRecruitmentTitle("산업시설 근로자 기숙사 입주자 모집 공고")).toBe(true);
    expect(isRecruitmentTitle("토지지원 임대주택 입주자 모집 공고")).toBe(true);
  });

  it("주택 단지의 상가나 주택용 토지 공급을 모집 공고로 보면 실패한다", () => {
    expect(isRecruitmentTitle("행복주택 단지 내 상가 입주자 모집 공고")).toBe(false);
    expect(isRecruitmentTitle("단지 내 상가 임차인 모집 공고(국민임대주택)")).toBe(false);
    expect(isRecruitmentTitle("단지 내 상가 수서아파트 임차인 모집 공고")).toBe(false);
    expect(isRecruitmentTitle("근린생활시설(행복주택 1단지) 임차인 모집 공고")).toBe(false);
    expect(isRecruitmentTitle("토지(단독주택용지) 공급 공고")).toBe(false);
    expect(isRecruitmentTitle("주택 건설용 토지 매각 공고")).toBe(false);
  });

  it("버린 글이 모집공고로 보이는데 의심하지 않으면 실패한다", () => {
    expect(looksLikeDroppedRecruitment("청년주택 창고 입주자 모집 공고")).toBe(true);
    expect(looksLikeDroppedRecruitment("행복주택 입주자 모집공고 당첨자 발표")).toBe(false);
    expect(looksLikeDroppedRecruitment("임대아파트 단지 내 상가 입점자 모집 공고")).toBe(false);
    expect(looksLikeDroppedRecruitment("행복주택 입주자 모집 공고")).toBe(false);
  });

  it("PDF에서 입주자격이 요약안내에 붙어 읽히면 발췌가 실패한다", () => {
    expect(
      extractEligibilityExcerpt(
        "구분 입주자격요약안내 () 기업체 기숙사 - 중소기업기본법에 따른 중소기업이고신청일 기준 연천군 및 연접지역파주시 , (, 양주시동두천시포천시철원군에 본사 또는 공장이 소재한 중소기업중견",
      ),
    ).toBeNull();
  });

  it("입주자 자격요건 발췌가 자 자격요건으로 시작하면 실패한다", () => {
    expect(
      extractEligibilityExcerpt("Ⅰ. 입주자 자격요건과 Ⅳ. 입주자 선정기준 모두에 부합하는 자만 지원 가능합니다."),
    ).toMatch(/^입주자\s*자격/);
  });

  it("게시판 푸터 뒤에 첨부 입주자격이 있으면 발췌가 실패한다", () => {
    expect(
      extractEligibilityExcerpt(
        "온라인접수기간 : 2026.09.01 09:00 ~ 2026.08.24. 경기주택도시공사 매입임대공급시설부 목록으로 개인정보처리방침 입주자격(요약안내) 기업체 기숙사 - 중소기업기본법에 따른 중소기업이고, 신청일 기준 연천군 및 연접지역(파주시, 양주시, 동두천시, 포천시, 철원군)에 본사 또는 공장이 소재한 중소기업",
      ),
    ).toContain("파주시, 양주시");
  });

  it("붙어 있는 PDF 자격 뒤에 읽히는 HWP 자격이 있으면 발췌가 실패한다", () => {
    const excerpt = extractEligibilityExcerpt(
      "구분 입주자격요약안내 () 기업체 기숙사 - 중소기업기본법에 따른 중소기업이고신청일 기준 연천군 및 연접지역파주시 입주자격(요약안내) 기업체 기숙사 - 중소기업기본법에 따른 중소기업이고, 신청일 기준 연천군 및 연접지역(파주시, 양주시, 동두천시, 포천시, 철원군)에 본사 또는 공장이 소재한 중소기업",
    );
    expect(excerpt).toContain("파주시, 양주시");
    expect(excerpt).not.toContain("연접지역파주시");
    expect(excerpt).toMatch(/^입주\s*자격/);
  });

  it("GH 사이트 하단이 자격 발췌에 남으면 실패한다", () => {
    expect(
      extractEligibilityExcerpt(
        "입주자격 및 제출서류 등 자세한 사항은 아래로 문의하여 주시기 바랍니다. 2026.12.24. 경기주택도시공사 매입임대공급시설부 목록으로 개인정보처리방침",
      ),
    ).not.toMatch(/개인정보처리방침|경기주택도시공사/);
  });

  it("입주자격 발췌가 및 제출서류로 시작하면 실패한다", () => {
    expect(
      extractEligibilityExcerpt("입주자격 및 제출서류 등 자세한 사항은 아래로 문의하여 주시기 바랍니다."),
    ).toMatch(/^입주\s*자격/);
  });

  it("GH 상세 HTML 칸이 붙어 읽히면 실패한다", () => {
    expect(
      ghStrategy.parseDetail(
        "<html><body><div>연천군 및 연접지역</div><div>파주시</div><div>양주시</div></body></html>",
      ).text,
    ).toContain("연접지역 파주시 양주시");
  });

  it("당첨자 발표 문구만 있고 날짜가 없으면 발표일을 비운다", () => {
    expect(extractWinnerAnnouncementDate("당첨자 발표는 개별 문자로 안내합니다.")).toBeNull();
  });

  it("서류제출대상자 발표일을 당첨자 발표일로 보면 실패한다", () => {
    expect(extractWinnerAnnouncementDate("서류제출대상자 발표일 : 2025.10.20 서류접수기간 : 2025.10.21 ~ 2025.10.24")).toBeNull();
  });

  it("9999 당첨자 발표일은 비운다", () => {
    expect(extractWinnerAnnouncementDate("당첨자발표일 : 9999.01.01")).toBeNull();
  });

  it("LH 메뉴의 인터넷 청약 때문에 서류접수 마감을 신청 마감으로 보면 실패한다", () => {
    expect(
      extractApplicationPeriod(
        "인터넷 청약 청약신청내역 메뉴 공지사항 FAQ 부동산맵 임대주택 분양주택 고객서비스 마이페이지 관심공고 온라인 신청 온라인서류제출 접수기간 : 2025.09.29 ~ 2025.10.01 서류제출대상자 발표일 : 2025.10.20 서류접수기간 : 2025.10.21 ~ 2025.10.24 당첨자발표일 : 2026.02.02",
      ),
    ).toEqual({ start: "2025-09-29", end: "2025-10-01" });
  });

  it("서류접수기간을 접수기간으로 보면 실패한다", () => {
    expect(
      extractApplicationPeriod("접수기간 : 2025.09.29 ~ 2025.10.01 서류접수기간 : 2025.10.21 ~ 2025.10.24"),
    ).toEqual({ start: "2025-09-29", end: "2025-10-01" });
  });

  it("날짜가 있는 접수기간은 뒤의 서류접수와 분리해 읽는다", () => {
    expect(
      extractApplicationPeriod(
        "접수기간 : 2026.12.28 ~ 2026.12.30 서류제출대상자 발표일 : 2026.12.31 서류접수기간 : 2027.01.04 ~ 2027.01.06",
      ),
    ).toEqual({ start: "2026-12-28", end: "2026-12-30" });
  });

  it("단지별 신청접수일 중 더 이른 시작을 버리면 실패한다", () => {
    expect(
      extractApplicationPeriod(
        "접수기간 : 2026.12.30 ~ 2026.12.30 단지별 공급일정은 공고문을 참조 신청접수일 : 가단지('26.12.29 화) 나단지('26.12.30 수) 당첨여부발표",
      ),
    ).toEqual({ start: "2026-12-29", end: "2026-12-30" });
  });

  it("여러 접수기간 중 첫 기간만 쓰면 실패한다", () => {
    expect(
      extractApplicationPeriod("접수기간 : 2026.12.30 ~ 2026.12.30 다른 단지 접수기간 : 2026.12.29 ~ 2026.12.30"),
    ).toEqual({ start: "2026-12-29", end: "2026-12-30" });
  });

  it("빈 접수기간 뒤 서류제출대상자 발표일을 신청 시작으로 보면 실패한다", () => {
    expect(
      extractApplicationPeriod(
        "접수기간 : 서류제출대상자 발표일 : 2027.01.08 서류접수기간 : 2027.01.11 ~ 2027.11.13 당첨자발표일 : 2027.03.11",
      ),
    ).toEqual({ start: null, end: null });
  });

  it("빈 접수기간 뒤 서류접수 마감을 신청 마감으로 보면 실패한다", () => {
    expect(
      extractApplicationPeriod(
        "접수기간 : 서류제출대상자 발표일 : 2026.12.31 서류접수기간 : 2027.01.04 ~ 2027.01.06 당첨자발표일 : 2027.03.25",
      ),
    ).toEqual({ start: null, end: null });
  });

  it("일반매각 공고를 모집 공고가 아니라고 보면 실패한다", () => {
    expect(isRecruitmentTitle("구월 공공임대주택 분양전환 후 공가세대 일반매각 공고")).toBe(true);
  });

  it("매각 중지 공고를 모집 공고로 보면 실패한다", () => {
    expect(isRecruitmentTitle("미분양 잔여세대 선착순 매각(공급) 중지 공고")).toBe(false);
  });

  it("마감일 없는 온라인접수기간을 하루 접수로 보면 실패한다", () => {
    expect(extractApplicationPeriod("온라인접수기간 : 2026.09.01 09:00 ~")).toEqual({
      start: "2026-09-01",
      end: null,
    });
  });

  it("인터넷청약 안내 뒤 열린 온라인접수기간을 하루 접수로 보면 실패한다", () => {
    expect(
      extractApplicationPeriod(
        "인터넷청약 진행상태가 보여지는 주택형 안내 테이블 주택형 전용면적 안내사항 공급일정 온라인접수기간 : 2026.09.01 09:00 ~ 접수처 정보",
      ),
    ).toEqual({ start: "2026-09-01", end: null });
  });

  it("신청일시 뒤 운영시간 물결표를 열린 마감으로 보면 실패한다", () => {
    expect(
      extractApplicationPeriod("■ 신청일정 및 장소 구분 신청일시 신청방법 무순위 공급 2026.11.23.(월) 09:00~17:30 인터넷 청약"),
    ).toEqual({ start: "2026-11-23", end: "2026-11-23" });
  });

  it("일정표의 본청약 접수일을 무순위 신청일로 보면 실패한다", () => {
    expect(
      extractApplicationPeriod(
        "무순위 접수일 당첨자발표일 서류접수 계약체결 일정 2026.08.21.(금) 2026.11.18.(수) 2026.11.23.(월) 2026.11.30.(월) ■ 신청일정 및 장소 신청일시 2026.11.23.(월) 09:00~17:30",
      ),
    ).toEqual({ start: "2026-11-23", end: "2026-11-23" });
  });

  it("정정 사유의 접수일 변경 뒤 당첨발표일을 신청 마감으로 보면 실패한다", () => {
    expect(
      extractApplicationPeriod(
        "정정사유 공고문 11p 순위별 접수일 변경, 예비입주자 당첨발표일 2027.03.31 → 2027.03.30 접수기간 : 2026.12.10 ~ 2026.12.14 서류제출대상자 발표일 : 2026.12.23 서류접수기간 : 2026.12.29 ~ 2026.12.31",
      ),
    ).toEqual({ start: "2026-12-10", end: "2026-12-14" });
  });

  it("신청접수 라벨의 기간을 못 읽으면 실패한다", () => {
    expect(extractApplicationPeriod("❍ 신청접수 : 2026. 10.07(수) ~ 10.08(목)")).toEqual({
      start: "2026-10-07",
      end: "2026-10-08",
    });
  });

  it("SH 3차 행복주택에서 서류제출 기간을 접수로 보면 실패한다", () => {
    const period = extractApplicationPeriod(
      "■ 접수일 ○ 인터넷 접수: 2027. 1. 11.(월) 10:00 ~ 1. 13.(수) 17:00 ○ 방문 접수: 2027. 1. 12.(화) ~ 1. 13.(수) 10:00 ~ 17:00 ■ 서류심사 대상자 서류 제출 기간: 2027.02.01.(월) ~ 2027.02.03.(수)",
    );
    expect(period.end).not.toBe("2027-02-03");
  });

  it("HTML 엔티티가 남은 신청접수 기간을 못 읽으면 실패한다", () => {
    expect(extractApplicationPeriod("❍ 신청접수 : 2026.&nbsp;10.07(수) ~ 10.08(목)")).toEqual({
      start: "2026-10-07",
      end: "2026-10-08",
    });
  });

  it("토지 분양 제목은 모집 공고가 아니다", () => {
    expect(isRecruitmentTitle("서울 토지 분양 입주자 모집 공고")).toBe(false);
  });

  it("당첨선 공개 제목은 모집 공고가 아니다", () => {
    expect(isRecruitmentTitle("광교 A17블록 공공분양주택 일반공급 청약 당첨선 공개")).toBe(false);
  });

  it("분양가격 공개 제목은 모집 공고가 아니다", () => {
    expect(isRecruitmentTitle("고덕강일 3단지 토지임대부 분양주택 평균 건물분양가격 공개")).toBe(false);
  });

  it("대출 출시 안내는 모집 공고가 아니다", () => {
    expect(isRecruitmentTitle("뉴홈 전용 디딤돌대출(토지임대부 분양주택) 출시 안내")).toBe(false);
  });

  it("모집호수에 숫자가 없으면 세대수를 비운다", () => {
    expect(extractHouseholds("모집호수: 총 호")).toBeNull();
  });

  it("SH 3차 행복주택 재공급 호수를 못 읽으면 실패한다", () => {
    expect(extractHouseholds("■ 공급호수: 재공급 486호(예비입주자 모집 포함)")).toBe(486);
  });

  it("접수처 운영기간에 날짜가 없으면 기간을 비운다", () => {
    expect(extractApplicationPeriod("접수처 운영기간 안내 소재지 지도보기")).toEqual({ start: null, end: null });
  });

  it("한지붕 모집일정 뒤 입주가능일은 접수 마감으로 보지 않는다", () => {
    const period = extractApplicationPeriod(
      "Ⅰ. 모집일정 모집공고 ⇨ 서류접수 ⇨ 자격심사 ⇨ 주택개방 ⇨ 대상자발표 ⇨ 계약체결 26.12.14 26.12.14~ 26.12.15 26.12.16 ~ 개별안내 ※ 입주가능일 : 2027 년 02 월 10 일",
    );
    expect(period.end).not.toBe("2027-02-10");
  });

  it("동호수 호 공급대상은 세대수로 보지 않는다", () => {
    expect(extractHouseholds("공급주택 : 대명파크힐 501 호 공급대상 방개수 면적")).not.toBe(501);
  });

  it("시작이 끝보다 뒤인 접수기간은 날짜를 바꾼다", () => {
    expect(extractApplicationPeriod("접수기간 : 2026.11.30 ~ 2025.12.04")).toEqual({ start: "2025-12-04", end: "2026-11-30" });
  });

  it("요일이 맞지 않는 뒤집힌 접수기간은 날짜를 바꾼다", () => {
    expect(extractApplicationPeriod("신청기간 : 2026. 11. 30.(월) ~ 2025. 12. 04.(목)")).toEqual({ start: "2025-12-04", end: "2026-11-30" });
  });

  it("요일이 시작 연도와 맞는 뒤집힌 접수기간은 마감 연도를 고친다", () => {
    expect(extractApplicationPeriod("신청기간 : 2026. 11. 30.(월) ~ 2025. 12. 04.(금)")).toEqual({ start: "2026-11-30", end: "2026-12-04" });
    expect(extractApplicationPeriod("신청접수 : 2026. 11. 30.(월) ~ 2025. 12. 04.(금)")).toEqual({ start: "2026-11-30", end: "2026-12-04" });
  });

  it("접수처 운영기간에서 시작과 마감을 읽는다", () => {
    expect(extractApplicationPeriod("접수처 운영기간 2026.11.13~2026.12.10 안내사항")).toEqual({
      start: "2026-11-13",
      end: "2026-12-10",
    });
  });

  it("SH 3차 행복주택 접수일에서 인터넷 접수 기간을 읽는다", () => {
    expect(
      extractApplicationPeriod(
        "■ 접수일 ○ 인터넷 접수: 2027. 1. 11.(월) 10:00 ~ 1. 13.(수) 17:00 ○ 방문 접수: 2027. 1. 12.(화) ~ 1. 13.(수)",
      ),
    ).toEqual({ start: "2027-01-11", end: "2027-01-13" });
  });

  it("신청일정 하루 접수의 시작과 마감을 읽는다", () => {
    expect(
      extractApplicationPeriod("■ 신청일정 및 장소 신청일시 2026.11.23.(월) 09:00 ~ 17:30"),
    ).toEqual({ start: "2026-11-23", end: "2026-11-23" });
  });

  it("정정 공고 본문의 접수기간에서 시작과 마감을 읽는다", () => {
    expect(
      extractApplicationPeriod(
        "정정사유 순위별 접수일 변경 접수기간 : 2026.12.10 ~ 2026.12.14 서류접수기간 : 2026.12.29 ~ 2026.12.31",
      ),
    ).toEqual({ start: "2026-12-10", end: "2026-12-14" });
  });

  it("접수기간(전체 날짜 / 연도 생략 / 단일일)", () => {
    expect(extractApplicationPeriod("■ 접수기간 : 2026. 10. 26.(월) ~ 2026.11. 06.(금) 18시까지")).toEqual({ start: "2026-10-26", end: "2026-11-06" });
    expect(extractApplicationPeriod("신청기간: 2026.12.28 ~ 1.5")).toEqual({ start: "2026-12-28", end: "2027-01-05" });
    expect(extractApplicationPeriod("접수기간 2026.10.20.(화) 10:00")).toEqual({ start: "2026-10-20", end: "2026-10-20" });
    expect(extractApplicationPeriod("접수 안내 없음")).toEqual({ start: null, end: null });
  });
  it("공고일/공급호수", () => {
    expect(extractAnnouncementDate("■ 모집공고일 : 2026.10.12.(월)")).toBe("2026-10-12");
    expect(extractWinnerAnnouncementDate("■ 당첨자 발표 : 2027.03.15.(월) 17시 이후")).toBe("2027-03-15");
    expect(extractHouseholds("■ 공급호수 : 1,234세대")).toBe(1234);
    expect(extractHouseholds("■ 공급호수 : 2세대")).toBe(2);
    expect(extractHouseholds("모집호수: 총 2호")).toBe(2);
    expect(extractHouseholds("■ 공급호수: 재공급 486호(예비입주자 모집 포함)")).toBe(486);
  });
  it("모집 공고만 통과시킨다", () => {
    expect(isRecruitmentTitle("은평구 홀몸어르신 은빛주택(수요자맞춤형) 잔여세대 모집 공고")).toBe(true);
    expect(isRecruitmentTitle("2026년 기존주택 매입임대(청년형) 예비입주자 모집 공고")).toBe(true);
    expect(isRecruitmentTitle("2026년 국민임대주택 입주자 모집공고(2026.8.20.) 서류심사대상자 발표 및 서류제출 안내")).toBe(false);
    expect(isRecruitmentTitle("2026년 성북구 연극인주택 잔여세대 입주자 모집공고(26. 7. 8.) 당첨자발표 및 계약안내")).toBe(false);
    expect(isRecruitmentTitle("장기안심주택 2027년 3월 재계약 대상자 입주자격 심사서류 제출 안내")).toBe(false);
    expect(isRecruitmentTitle("2026년 임대아파트 단지 내 상가 입점자 모집 공고(청학)")).toBe(false);
    expect(isRecruitmentTitle("2026년 3차 우리집(만석, 만석3) 예비자 동호수 추첨결과 발표")).toBe(false);
    expect(isRecruitmentTitle("[토지임대부 사회주택] 옥류서원 입주자 모집 공고문")).toBe(true);
  });

  it("한지붕 서류접수에서 시작과 마감을 읽는다", () => {
    expect(
      extractApplicationPeriod(
        "Ⅰ. 모집일정 모집공고 ⇨ 서류접수 ⇨ 자격심사 ⇨ 주택개방 ⇨ 대상자발표 ⇨ 계약체결 26.12.14 26.12.14~ 26.12.15 26.12.16 ~ 개별안내 ※ 입주가능일 : 2027 년 02 월 10 일",
      ),
    ).toEqual({ start: "2026-12-14", end: "2026-12-15" });
  });
  it("시군구 추정은 긴 이름 우선", () => {
    expect(guessSigungu("동대문구 청년주택 모집", SEOUL_GU)).toBe("동대문구");
    expect(guessSigungu("서구 매입임대 모집", INCHEON_SIGUNGU)).toBe("서구");
  });
});

// ---- SH 실제 마크업 구조(2026-10 관찰)를 축약한 fixture
const shListHtml = (rows: Array<{ seq: string; title: string; date: string }>) => `
<div id="listTb" class="listTable colRm"><table><tbody>
${rows
  .map(
    (r, i) => `<tr><td>${1700 - i}</td><td class="txtL"><a href="#" class="ellipsis icon" onclick="javascript:getDetailView('${r.seq}');return false;"><span class="icoNew">NEW</span> ${r.title} </a></td>
<td> 맞춤주택공급부 </td><td class="num"> ${r.date} </td><td class="num">1653</td></tr>`,
  )
  .join("\n")}
</tbody></table></div>`;

const shDetailHtml = `<html><body><nav>분양주택 뉴스 임대주택사업</nav>
<table><tr><td>은평구 홀몸어르신 은빛주택(수요자맞춤형) 잔여세대 모집 공고 등록일 : 2026-10-12 조회수 : 1,657
<div>■ 모집공고일 : 2026.10.12.(월) ■ 공급호수 : 2세대 ■ 신청자격 : 첨부된 모집공고문 3~4페이지 참조 ■ 접수기간 : 2026. 10. 26.(월) ~ 2026.11. 06.(금) 18시까지 ■ 당첨자 발표 : 2026.11.20.(금)</div></td></tr></table>
<table><tr><td>이전글/다음글</td></tr></table></body></html>`;

describe("SH 크롤러", () => {
  const listHtml = shListHtml([
    { seq: "311349", title: "은평구 홀몸어르신 은빛주택(수요자맞춤형) 잔여세대 모집 공고", date: "2026-10-12" },
    { seq: "311194", title: "2026년 국민임대주택 입주자 모집공고(2026.8.20.) 서류심사대상자 발표 및 서류제출 안내", date: "2026-10-12" },
    { seq: "300001", title: "오래된 임대주택 입주자 모집 공고", date: "2026-01-02" },
  ]);

  it("접수기간이 없는 오래된 글은 버리고, 상세 실패는 건너뛴다", async () => {
    const warnings: string[] = [];
    const list = shListHtml([
      { seq: "1", title: "A 임대주택 입주자 모집 공고", date: "2026-06-20" },
      { seq: "2", title: "B 임대주택 입주자 모집 공고", date: "2026-10-10" },
    ]);
    const source = new BoardCrawlerSource(shStrategy, {
      onWarn: (m) => warnings.push(m),
      fetchText: async (url) => {
        if (url.includes("list.do")) return url.includes("page=1") && url.includes("multi_itm_seq=2") ? list : shListHtml([]);
        if (/view\.do\?seq=2&/.test(url)) throw new Error("timeout");
        return "<table><tr><td>등록일 본문 접수기간 안내 없음</td></tr></table>";
      },
    });
    const drafts = await source.fetchNotices({ fetchedAt: FETCHED_AT });
    expect(drafts).toHaveLength(0);
    expect(warnings).toHaveLength(1);
  });

  it("모집공고로 보이는 글을 버리고 알리지 않으면 실패한다", async () => {
    const warnings: string[] = [];
    const list = shListHtml([{ seq: "7", title: "청년주택 창고 입주자 모집 공고", date: "2026-10-10" }]);
    const source = new BoardCrawlerSource(shStrategy, {
      onWarn: (m) => warnings.push(m),
      fetchText: async (url) => (url.includes("page=1") && url.includes("multi_itm_seq=2") ? list : shListHtml([])),
    });
    expect(await source.fetchNotices({ fetchedAt: FETCHED_AT })).toHaveLength(0);
    expect(warnings.join("\n")).toContain("청년주택 창고 입주자 모집 공고");
  });

  it("접수기간을 못 읽은 공고를 알리지 않으면 실패한다", async () => {
    const warnings: string[] = [];
    const list = shListHtml([{ seq: "8", title: "청년주택 입주자 모집 공고", date: "2026-10-10" }]);
    const source = new BoardCrawlerSource(shStrategy, {
      onWarn: (m) => warnings.push(m),
      fetchText: async (url) => {
        if (url.includes("list.do")) return url.includes("page=1") && url.includes("multi_itm_seq=2") ? list : shListHtml([]);
        return "<table><tr><td>등록일 자세한 내용은 문의</td></tr></table>";
      },
    });
    expect(await source.fetchNotices({ fetchedAt: FETCHED_AT })).toHaveLength(1);
    expect(warnings.join("\n")).toContain("접수기간을 읽지 못했습니다");
  });

  it("목록 파싱", () => {
    const rows = shStrategy.parseList(listHtml, "https://www.i-sh.co.kr/main/x/list.do?multi_itm_seq=2&page=1");
    expect(rows).toHaveLength(3);
    expect(rows[0]).toEqual({
      externalId: "311349",
      title: "은평구 홀몸어르신 은빛주택(수요자맞춤형) 잔여세대 모집 공고",
      postedDate: "2026-10-12",
      detailUrl: "https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/view.do?seq=311349&multi_itm_seq=2",
    });
  });

  it("목록 → 필터 → 상세 → 공고 초안", async () => {
    const requested: string[] = [];
    const source = new BoardCrawlerSource(shStrategy, {
      fetchText: async (url) => {
        requested.push(url);
        if (url.includes("list.do")) return url.includes("page=1") && url.includes("multi_itm_seq=2") ? listHtml : shListHtml([]);
        return shDetailHtml;
      },
    });
    const drafts = await source.fetchNotices({ fetchedAt: FETCHED_AT });
    expect(drafts).toHaveLength(1);
    expect(drafts[0]).toMatchObject({
      title: "은평구 홀몸어르신 은빛주택(수요자맞춤형) 잔여세대 모집 공고",
      organization: "서울주택도시공사",
      regions: [{ sido: "서울", sigungu: "은평구" }],
      applicationStart: "2026-10-26",
      applicationEnd: "2026-11-06",
      announcementDate: "2026-10-12",
      winnerAnnouncementDate: "2026-11-20",
      totalHouseholds: 2,
    });
    expect(drafts[0]!.sources[0]).toMatchObject({ source: "sh", externalId: "311349" });
    // 서류안내 글과 오래된 글의 상세 페이지는 요청하지 않는다
    expect(requested.filter((u) => u.includes("view.do"))).toHaveLength(1);
  });

  it("본문에 기간이 없으면 첨부 PDF 기간을 읽는다", async () => {
    const hex = ["FEFF", ..."접수기간 : 2026. 12. 14. ~ 2026. 12. 15.".split("").map((ch) => ch.charCodeAt(0).toString(16).padStart(4, "0").toUpperCase())].join("");
    const stream = `BT /F1 12 Tf 10 700 Td <${hex}> Tj ET`;
    const pdf = new TextEncoder().encode(`%PDF-1.4\n1 0 obj\n<< /Length ${stream.length} >>\nstream\n${stream}\nendstream\nendobj\n%%EOF\n`);
    const list = shListHtml([{ seq: "314674", title: "특화형 매입임대주택 입주자 모집 공고", date: "2026-12-14" }]);
    const detail = `<html><body><table><tr><td>등록일 : 2026-12-14 모집 안내</td></tr></table>
      <script>initParam.downList = [{"brdId":"GS0401","seq":"314674","fileSeq":"1","oriFileNm":"모집공고.pdf","fileTp":"A"}];</script></body></html>`;
    const source = new BoardCrawlerSource(shStrategy, {
      fetchText: async (url) => (url.includes("list.do") ? (url.includes("page=1") && url.includes("multi_itm_seq=2") ? list : shListHtml([])) : detail),
      fetchBytes: async () => pdf,
    });
    const drafts = await source.fetchNotices({ fetchedAt: "2026-12-22T03:00:00.000Z" });
    expect(drafts).toHaveLength(1);
    expect(drafts[0]).toMatchObject({ applicationStart: "2026-12-14", applicationEnd: "2026-12-15" });
  });
});

// ---- iH 실제 마크업 구조 축약
const ihListHtml = `<ul class="bbs_list">
<li><a href="/main/bbs/bbsMsgDetail.do?msg_seq=72&bcd=com_regul" target="_blank">안전보건관리규정</a></li>
<li><p class="title" title="제목"><a href="/main/bbs/bbsMsgDetail.do?msg_seq=4500&cate1=general&bcd=notice&pgdiv=general&pgno=1">2026년 iH 기존주택 매입임대(청년형) 예비입주자 모집 공고</a></p>
<div class="writer_info"><ul><li class="center" title="공지사항">일반임대</li><li class="center" title="작성일">2026.10.06</li><li class="writer" title="작성자">주거복지처</li></ul></div></li>
<li><p class="title" title="제목"><a href="/main/bbs/bbsMsgDetail.do?msg_seq=4446&cate1=general&bcd=notice&pgdiv=general&pgno=1">2026년 4차 우리집(인현, 인현2) 예비자 동호수 추첨결과 발표</a></p>
<div class="writer_info"><ul><li class="center" title="작성일">2026.10.06</li></ul></div></li>
</ul>`;

const ihDetailHtml = `<html><body><script>var x=1;</script><div>공유 링크복사</div>
<div>작성자 인천도시공사(주거복지처) 작성일 2026년 10월 6일(화) 조회수 30
○ 모집공고일 : 2026.10.06. ○ 접수기간 : 2026.10.19.(월) ~ 10.21.(수) 인천도시공사 방문접수 ○ 신청자격 : 공고일 기준 무주택 미혼 청년(만 19~39세) 또는 대학생·취업준비생</div></body></html>`;

const ihSaleListHtml = `<ul class="bbs_list">
<li><p class="title" title="제목"><a href="/main/bbs/bbsMsgDetail.do?msg_seq=214&cate1=a&bcd=sale_lease&pgno=1">구월 공공임대주택 분양전환 후 공가세대 일반매각 공고</a></p>
<div class="writer_info"><ul><li class="center" title="작성일">2026.12.04</li></ul></div></li>
<li><p class="title" title="제목"><a href="/main/bbs/bbsMsgDetail.do?msg_seq=220&cate1=a&bcd=sale_lease&pgno=1">일반매각 모집 접수 사이트 안내</a></p>
<div class="writer_info"><ul><li class="center" title="작성일">2026.12.17</li></ul></div></li>
</ul>`;

const ihSaleDetailHtml = `<html><body><div>작성일 2026년 12월 4일
○ 접수기간 : 2026.12.08 ~ 2026.12.10 신청자격 : 공고일 기준 무주택</div></body></html>`;

describe("iH 크롤러", () => {
  it("목록 제목에 남은 new 표시를 공고 제목으로 남기면 실패한다", () => {
    const html = `<ul class="bbs_list">
<li><p class="title" title="제목"><a href="/main/bbs/bbsMsgDetail.do?msg_seq=228&cate1=a&bcd=sale_lease&pgno=1">운북예단포빌 공가세대 일반매각 공고 <img alt="new" src="/new.gif"> new</a></p>
<div class="writer_info"><ul><li class="center" title="작성일">2026.12.29</li></ul></div></li>
</ul>`;
    const rows = ihStrategy.parseList(html, "https://www.ih.co.kr/main/bbs/bbsMsgList.do?bcd=sale_lease");
    expect(rows).toHaveLength(1);
    expect(rows[0]!.title).toBe("운북예단포빌 공가세대 일반매각 공고");
  });

  it("분양 게시판 글을 일반임대로만 보면 실패한다", () => {
    const rows = ihStrategy.parseList(ihSaleListHtml, "https://www.ih.co.kr/main/bbs/bbsMsgList.do?bcd=sale_lease");
    expect(rows.map((r) => r.externalId)).toEqual(["sale:214", "sale:220"]);
    expect(rows[0]?.detailUrl).toContain("bcd=sale_lease");
    expect(rows[0]?.detailUrl).toContain("msg_seq=214");
  });

  it("접수 사이트 안내 제목을 모집 공고로 보면 실패한다", () => {
    expect(isRecruitmentTitle("일반매각 모집 접수 사이트 안내")).toBe(false);
  });

  it("분양 글 번호가 임대 글 번호와 같으면 덮어쓰면 실패한다", async () => {
    const rental = `<ul class="bbs_list">
<li><p class="title" title="제목"><a href="/main/bbs/bbsMsgDetail.do?msg_seq=214&cate1=general&bcd=notice&pgdiv=general&pgno=1">행복주택 입주자 모집 공고</a></p>
<div class="writer_info"><ul><li class="center" title="작성일">2026.12.04</li></ul></div></li>
</ul>`;
    const source = new BoardCrawlerSource(ihStrategy, {
      fetchText: async (url) => {
        if (url.includes("bcd=sale_lease") && url.includes("bbsMsgList")) return url.includes("pgno=1") ? ihSaleListHtml : "<ul></ul>";
        if (url.includes("bbsMsgList")) return url.includes("pgno=1") ? rental : "<ul></ul>";
        if (url.includes("bcd=sale_lease")) return ihSaleDetailHtml;
        return ihDetailHtml;
      },
    });
    const drafts = await source.fetchNotices({ fetchedAt: "2026-12-10T03:00:00.000Z" });
    const ids = drafts.flatMap((draft) => draft.sources.map((s) => s.externalId)).sort();
    expect(ids).toEqual(["214", "sale:214"]);
  });

  it("목록 파싱: 게시판 글만 추출", () => {
    const rows = ihStrategy.parseList(ihListHtml, "https://www.ih.co.kr/main/bbs/bbsMsgList.do");
    expect(rows.map((r) => r.externalId)).toEqual(["4500", "4446"]);
    expect(rows[0]).toMatchObject({ postedDate: "2026-10-06" });
  });

  it("공고 초안 생성 (공급유형/지역/기간)", async () => {
    const source = new BoardCrawlerSource(ihStrategy, {
      fetchText: async (url) => (url.includes("bbsMsgList") ? (url.includes("pgno=1") ? ihListHtml : "<ul></ul>") : ihDetailHtml),
    });
    const drafts = await source.fetchNotices({ fetchedAt: FETCHED_AT });
    expect(drafts).toHaveLength(1);
    expect(drafts[0]).toMatchObject({
      supplyType: "youth_purchase_rental",
      regions: [{ sido: "인천", sigungu: null }],
      applicationStart: "2026-10-19",
      applicationEnd: "2026-10-21",
    });
    expect(drafts[0]!.eligibilityText).toContain("무주택 미혼 청년");
  });
});

const ghApplyRow = (no: string, title: string, region: string, posted: string, end: string, status: string) => `
<tr>
  <td>1</td><td>행복주택</td>
  <td><a href="#a" data-pbancNo="${no}" data-pbancKndCd="01">${title}</a></td>
  <td>${region}</td><td></td><td>${posted}</td><td>${end}</td><td>${status}</td><td></td><td>10</td>
</tr>`;

const ghListHtml = `<table class="board_tbl"><tbody>
${ghApplyRow("301", "다산 경기행복주택 입주자 모집공고", "남양주시", "2026-10-06", "2026-10-21", "접수중")}
${ghApplyRow("152", "다산 센트럴파크6단지 영구임대주택 예비입주자 발표", "남양주시", "2026-10-01", "2026-10-10", "접수마감")}
${ghApplyRow("038", "2026년 기존주택 전세임대 입주자 상시모집 공고", "경기도", "2026-10-02", "-", "-")}
</tbody></table>`;

const ghDetailHtml = `<html><body><script>var a=1;</script><div>메뉴</div>
<div>다산 경기행복주택 입주자 모집공고
공고상태 접수중 유형 행복주택 공고일 2026.10.06
온라인접수기간 : 2026.10.19 10:00 ~ 2026.10.21 16:00
신청자격 : 무주택 미혼 청년(만 19세~39세)으로서 소득·자산 기준을 충족하는 자</div>
</body></html>`;

describe("GH 크롤러", () => {
  it("같은 공고의 PDF가 HWP보다 먼저 읽히면 실패한다", () => {
    const files = ghStrategy.parseAttachments?.(
      `<a href="/sb/sr/selectFileDown.do?fileId=1">연천BIX 모집공고.pdf</a>
       <a href="/sb/sr/selectFileDown.do?fileId=2">연천BIX 모집공고.hwp</a>`,
      "https://apply.gh.or.kr/sb/sr/sr7150/selectPbancDetailView.do?pbancKndCd=01&pbancNo=811",
    );
    expect(files?.[0]?.filename).toMatch(/\.hwp$/i);
  });

  it("접수마감이고 마감일이 남아 있으면 공식 마감일을 버리고 어제 마감으로 보면 실패한다", async () => {
    const closedList = `<table class="board_tbl"><tbody>
${ghApplyRow("931", "안산 장기전세주택 예비입주자 모집", "안산시", "2026-10-06", "2026-10-20", "접수마감")}
</tbody></table>`;
    const source = new BoardCrawlerSource(ghStrategy, {
      fetchText: async (url) =>
        url.includes("selectPbancRentHouseList")
          ? url.includes("sr7150") && url.includes("pageIndex=1")
            ? closedList
            : "<table class='board_tbl'><tbody></tbody></table>"
          : "<html><body>온라인접수기간 : 2026.10.12 10:00 ~ 2026.10.20 16:00</body></html>",
    });
    const drafts = await source.fetchNotices({ fetchedAt: FETCHED_AT });
    expect(drafts).toHaveLength(1);
    expect(drafts[0]!.applicationEnd).toBe("2026-10-20");
    expect(drafts[0]!.receptionClosed).toBe(true);
  });

  it("조회 기간보다 오래 게시된 상시 공고를 버리면 실패한다", async () => {
    const rolling = `<table class="board_tbl"><tbody>
${ghApplyRow("811", "연천BIX 경기행복주택 기업체 기숙사 추가모집 공고", "연천군", "2026-08-24", "-", "-")}
</tbody></table>`;
    const source = new BoardCrawlerSource(ghStrategy, {
      fetchText: async (url) =>
        url.includes("selectPbancRentHouseList")
          ? url.includes("sr7150") && url.includes("pageIndex=1")
            ? rolling
            : "<table class='board_tbl'><tbody></tbody></table>"
          : "<html><body>온라인접수기간 : 2026.09.01 09:00 ~</body></html>",
    });
    const drafts = await source.fetchNotices({ fetchedAt: "2026-12-24T03:00:00.000Z" });
    expect(drafts).toHaveLength(1);
    expect(drafts[0]).toMatchObject({
      applicationStart: "2026-09-01",
      applicationEnd: null,
    });
  });

  it("날짜(YY.MM.DD)를 정규화한다", () => {
    expect(parseGhDate(" 26.10.08 ")).toBe("2026-10-08");
    expect(parseGhDate("26.1.5")).toBe("2026-01-05");
    expect(parseGhDate("2026-10-08")).toBe("2026-10-08");
  });

  it("공고 번호가 없는 청약 목록은 비운다", () => {
    expect(ghStrategy.parseList("<table class='board_tbl'><tbody><tr><td>1</td></tr></tbody></table>", "https://apply.gh.or.kr/sb/sr/sr7150/selectPbancRentHouseList.do?pageIndex=1")).toEqual([]);
  });

  it("칸이 닫히지 않은 청약 목록도 마감일과 상태를 읽는다", () => {
    const html = `<table class="board_tbl"><tbody>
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
</tbody></table>`;
    const rows = ghStrategy.parseList(html, "https://apply.gh.or.kr/sb/sr/sr7150/selectPbancRentHouseList.do?pageIndex=1");
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({ externalId: "sr7150-931", applicationEnd: "2026-12-21", closed: true, postedDate: "2026-12-11" });
  });

  it("목록 파싱: 청약 목록의 공고만 추출", () => {
    const rows = ghStrategy.parseList(ghListHtml, "https://apply.gh.or.kr/sb/sr/sr7150/selectPbancRentHouseList.do?pageIndex=1");
    expect(rows.map((r) => r.externalId)).toEqual(["sr7150-301", "sr7150-152", "sr7150-038"]);
    expect(rows[0]).toMatchObject({
      postedDate: "2026-10-06",
      applicationEnd: "2026-10-21",
      closed: false,
      sigungu: "남양주시",
      detailUrl: "https://apply.gh.or.kr/sb/sr/sr7150/selectPbancDetailView.do?pbancKndCd=01&pbancNo=301",
    });
  });

  it("목록 페이지네이션은 pageIndex 로 이동한다", () => {
    expect(ghStrategy.lists[0]!.url(3)).toContain("pageIndex=3");
  });

  it("시군 추정: 지구 별칭, 긴 이름 우선", () => {
    expect(guessGhSigungu("다산 경기행복주택 입주자 모집공고")).toBe("남양주시");
    expect(guessGhSigungu("남양주 매입임대 모집")).toBe("남양주시");
    expect(guessGhSigungu("안양 냉천지구 공공임대 모집")).toBe("안양시");
    expect(guessGhSigungu("전세임대 상시모집")).toBeNull();
  });

  it("목록 마감일이 없고 본문 운영기간도 없으면 기간을 비운다", async () => {
    const undated = `<table class="board_tbl"><tbody>
${ghApplyRow("852", "경기도형 창업특화주택 입주자 추가 모집 공고", "경기도", "2026-11-13", "-", "-")}
</tbody></table>`;
    const source = new BoardCrawlerSource(ghStrategy, {
      fetchText: async (url) =>
        url.includes("selectPbancRentHouseList")
          ? url.includes("sr7155") && url.includes("pageIndex=1")
            ? undated
            : "<table class='board_tbl'><tbody></tbody></table>"
          : "<html><body>접수처 운영기간 안내</body></html>",
    });
    const drafts = await source.fetchNotices({ fetchedAt: "2026-12-22T03:00:00.000Z" });
    expect(drafts).toHaveLength(1);
    expect(drafts[0]!.applicationEnd).toBeNull();
  });

  it("목록 마감일이 없으면 상세 접수처 운영기간을 읽는다", async () => {
    const undated = `<table class="board_tbl"><tbody>
${ghApplyRow("852", "경기도형 창업특화주택 입주자 추가 모집 공고", "경기도", "2026-11-13", "-", "-")}
</tbody></table>`;
    const source = new BoardCrawlerSource(ghStrategy, {
      fetchText: async (url) =>
        url.includes("selectPbancRentHouseList")
          ? url.includes("sr7155") && url.includes("pageIndex=1")
            ? undated
            : "<table class='board_tbl'><tbody></tbody></table>"
          : "<html><body>접수처 운영기간 2026.11.13~2026.12.10 안내사항</body></html>",
    });
    const drafts = await source.fetchNotices({ fetchedAt: "2026-12-22T03:00:00.000Z" });
    expect(drafts[0]).toMatchObject({ applicationStart: "2026-11-13", applicationEnd: "2026-12-10" });
  });

  it("공고 초안 생성: 결과 발표 글은 제외, 모집 공고만 수집", async () => {
    const source = new BoardCrawlerSource(ghStrategy, {
      fetchText: async (url) =>
        url.includes("selectPbancRentHouseList")
          ? url.includes("pageIndex=1") && url.includes("sr7150")
            ? ghListHtml
            : "<table class='board_tbl'><tbody></tbody></table>"
          : ghDetailHtml,
    });
    const drafts = await source.fetchNotices({ fetchedAt: FETCHED_AT });
    expect(drafts.map((d) => d.sources[0]!.externalId).sort()).toEqual(["sr7150-038", "sr7150-301"]);
    const happy = drafts.find((d) => d.sources[0]!.externalId === "sr7150-301")!;
    expect(happy).toMatchObject({
      organization: "경기주택도시공사",
      supplyType: "happy_housing",
      regions: [{ sido: "경기", sigungu: "남양주시" }],
      applicationStart: "2026-10-19",
      applicationEnd: "2026-10-21",
    });
    expect(happy.eligibilityText).toContain("무주택 미혼 청년");
  });
});

describe("robots.txt 차단 소스", () => {
  it("목록 요청이 robots 로 막히면 실패가 아니라 건너뜀 오류로 알린다", async () => {
    const source = new BoardCrawlerSource(ghStrategy, {
      fetchText: async (url) => {
        throw new RobotsDisallowedError(url);
      },
    });
    await expect(source.fetchNotices({ fetchedAt: FETCHED_AT })).rejects.toThrow(SourceSkippedError);
  });
});
