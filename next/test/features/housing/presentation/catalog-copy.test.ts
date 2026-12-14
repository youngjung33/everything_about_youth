import { describe, expect, it } from "vitest";
import {
  displayAnnouncementDate,
  displayEligibilityText,
  koreanizeSupplyTypeCodes,
} from "@/features/housing/presentation/catalog-copy";

describe("koreanizeSupplyTypeCodes", () => {
  it("마감보다 늦은 발췌 공고일을 그대로 두면 실패한다", () => {
    expect(
      displayEligibilityText(
        "공고 상태: 접수마감 공고일: 2026-10-23 접수 마감: 2026-03-06",
        null,
        "2026-03-06",
        "[정정공고]광주쌍촌 영구임대주택 예비입주자 모집공고(모집공고일:2026.02.19.)",
      ),
    ).toBe("공고 상태: 접수마감 공고일: 2026-02-19 접수 마감: 2026-03-06");
    expect(displayAnnouncementDate("2026-10-23", null, "2026-03-06", "모집공고일:2026.02.19.")).toBe("2026-02-19");
  });

  it("빈 값은 그대로 둔다", () => {
    expect(koreanizeSupplyTypeCodes(null)).toBeNull();
    expect(koreanizeSupplyTypeCodes("")).toBe("");
  });

  it("영문 공급유형 코드를 한글 라벨로 바꾼다", () => {
    expect(koreanizeSupplyTypeCodes("공급유형: public_support_rental")).toBe("공급유형: 공공지원민간임대");
    expect(koreanizeSupplyTypeCodes("공급유형: private_sale")).toBe("공급유형: 민간분양");
  });
});
