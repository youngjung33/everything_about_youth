import { describe, expect, it } from "vitest";
import { koreanizeSupplyTypeCodes } from "@/features/housing/presentation/catalog-copy";

describe("koreanizeSupplyTypeCodes", () => {
  it("빈 값은 그대로 둔다", () => {
    expect(koreanizeSupplyTypeCodes(null)).toBeNull();
    expect(koreanizeSupplyTypeCodes("")).toBe("");
  });

  it("영문 공급유형 코드를 한글 라벨로 바꾼다", () => {
    expect(koreanizeSupplyTypeCodes("공급유형: public_support_rental")).toBe("공급유형: 공공지원민간임대");
    expect(koreanizeSupplyTypeCodes("공급유형: private_sale")).toBe("공급유형: 민간분양");
  });
});
