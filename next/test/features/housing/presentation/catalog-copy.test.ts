import { describe, expect, it } from "vitest";
import {
  displayAnnouncementDate,
  displayEligibilityText,
  koreanizeSupplyTypeCodes,
} from "@/features/housing/presentation/catalog-copy";

describe("koreanizeSupplyTypeCodes", () => {
  it("GH 사이트 하단이 발췌에 남으면 실패한다", () => {
    expect(
      displayEligibilityText(
        "및 제출서류 등 자세한 사항은 아래로 문의하여 주시기 바랍니다.이메일 : housing@yesnanum.org전화 : 070-4149-6540 (지역활성화국, 09:00~18:00 / 점심 12:00~13:00 / 주말 제외)모집공고 : https://www.yesnanum.org/bbs/board.php?bo_table=notice&wr_id=11862026.12.24. 경기주택도시공사 매입임대공급시설부 목록으로 개인정보처리방침 이메일추출방지정책 찾아오시는길 주택관리 패밀리사이트 경기주택도시공사",
        "2026-12-24",
        "2027-01-28",
        "'26년 경기도형 창업특화주택 입주자 추가(2차) 모집 공고(운영기관 : 나눔과미래)",
      ),
    ).toBe(
      "및 제출서류 등 자세한 사항은 아래로 문의하여 주시기 바랍니다.이메일 : housing@yesnanum.org전화 : 070-4149-6540 (지역활성화국, 09:00~18:00 / 점심 12:00~13:00 / 주말 제외)모집공고 : https://www.yesnanum.org/bbs/board.php?bo_table=notice&wr_id=1186",
    );
  });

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
