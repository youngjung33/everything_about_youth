import { describe, expect, it } from "vitest";
import { isLhOfficiallyClosed, parseLhOfficialStatus } from "@/features/housing/infrastructure/sources/lh/lh-status";

describe("LH 공식 공고상태", () => {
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
});
