import { describe, expect, it } from "vitest";
import {
  isLhOfficiallyClosed,
  parseLhApplicationPeriod,
  parseLhOfficialStatus,
  parseLhWinnerAnnouncementDate,
} from "@/features/housing/infrastructure/sources/lh/lh-status";

describe("LH 공식 공고상태", () => {
  it("당첨자발표일 라벨이 없으면 날짜를 만들면 실패한다", () => {
    expect(parseLhWinnerAnnouncementDate("<html><body>공고문</body></html>")).toBeNull();
  });

  it("9999 당첨자발표일을 실제 날짜로 보면 실패한다", () => {
    expect(parseLhWinnerAnnouncementDate("당첨자발표일 : 9999.01.01")).toBeNull();
  });

  it("스크립트 접수 마감이 있는데 빈 접수기간 라벨만 보면 실패한다", () => {
    expect(
      parseLhApplicationPeriod(
        "공고상태 접수마감 <label id=\"sta_acpDt\"> </label> var sbscAcpStDt = '2026.12.16'; var sbscAcpClsgDt = '2026.12.22';",
      ),
    ).toEqual({ start: "2026-12-16", end: "2026-12-22" });
  });

  it("공고중 스크립트 접수 시작일을 버리면 실패한다", () => {
    expect(
      parseLhApplicationPeriod(
        "공고상태 공고중 var sbscAcpStDt = '2027.01.04'; var sbscAcpClsgDt = '2027.01.06';",
      ),
    ).toEqual({ start: "2027-01-04", end: "2027-01-06" });
  });

  it("상세 마감일이 있는데 접수기간을 비우면 실패한다", () => {
    expect(parseLhApplicationPeriod("<li><strong>마감일</strong>2026.10.16 </li>")).toEqual({
      start: null,
      end: "2026-10-16",
    });
  });

  it("스크립트 기간만 보고 본문의 더 이른 단지 시작을 버리면 실패한다", () => {
    expect(
      parseLhApplicationPeriod(
        "공고상태 공고중 var sbscAcpStDt = '2026.12.30'; var sbscAcpClsgDt = '2026.12.30'; 접수기간 : 2026.12.30 ~ 2026.12.30 신청접수일 : 가단지('26.12.29 화) 나단지('26.12.30 수)",
      ),
    ).toEqual({ start: "2026-12-29", end: "2026-12-30" });
  });

  it("본문 접수기간만 보고 더 늦은 스크립트 마감을 버리면 실패한다", () => {
    expect(
      parseLhApplicationPeriod(
        "var sbscAcpStDt = '2026.12.29'; var sbscAcpClsgDt = '2026.12.31'; 접수기간 : 2026.12.29 ~ 2026.12.30",
      ),
    ).toEqual({ start: "2026-12-29", end: "2026-12-31" });
  });

  it("상태 문구가 없으면 마감으로 보면 실패한다", () => {
    expect(parseLhOfficialStatus("<html><body>공고문</body></html>")).toBeNull();
    expect(isLhOfficiallyClosed("<html><body>공고중</body></html>")).toBe(false);
  });

  it("페이지의 청약신청 목록 접수마감만 보고 닫으면 실패한다", () => {
    expect(isLhOfficiallyClosed("청약신청 목록 접수마감 나눔형 분양주택")).toBe(false);
  });

  it("상세의 접수마감·당첨자발표는 닫힘으로 본다", () => {
    expect(parseLhOfficialStatus("<li>공고상태접수마감</li>")).toBe("접수마감");
    expect(isLhOfficiallyClosed("- 공고상태 당첨자발표")).toBe(true);
  });

  it("공고중·접수중·정정공고중은 아직 열린 상태로 본다", () => {
    expect(isLhOfficiallyClosed("공고상태공고중")).toBe(false);
    expect(isLhOfficiallyClosed("공고상태 접수중")).toBe(false);
    expect(isLhOfficiallyClosed("공고상태정정공고중")).toBe(false);
  });

  it("공식 상세의 당첨자발표일을 읽는다", () => {
    expect(parseLhWinnerAnnouncementDate("당첨자발표일 : 2026.02.02")).toBe("2026-02-02");
  });
});
