import { describe, expect, it } from "vitest";
import { evaluateEligibility } from "@/features/housing/domain/eligibility/evaluate";
import { parseHousingType, parseSupplyType } from "@/features/housing/domain/enums";
import { buildMergeKey, createNotice, housingBlockKey, isSameNotice, mergeNotice, normalizeOrganization } from "@/features/housing/domain/identity";
import { getNoticeStatus, summarizeUnits, type NoticeDraft } from "@/features/housing/domain/notice";

const baseDraft = (over: Partial<NoticeDraft> = {}): NoticeDraft => ({
  title: "2026년 청년 행복주택 입주자 모집",
  organization: "한국토지주택공사",
  supplyType: "happy_housing",
  housingTypes: ["apartment"],
  regions: [{ sido: "서울", sigungu: null }],
  applicationStart: "2026-10-01",
  applicationEnd: "2026-10-20",
  announcementDate: null,
  winnerAnnouncementDate: null,
  totalHouseholds: null,
  eligibilityText: null,
  url: "https://example.com/a",
  complexes: [],
  sources: [{ source: "lh", externalId: "1", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
  ...over,
});

describe("enums/region", () => {
  it("공급유형/주택유형을 파싱한다", () => {
    expect(parseSupplyType("행복주택")).toBe("happy_housing");
    expect(parseSupplyType("청년 매입임대")).toBe("youth_purchase_rental");
    expect(parseSupplyType("공공지원민간임대")).toBe("public_support_rental");
    expect(parseSupplyType("민간임대")).toBe("private_rental");
    expect(parseSupplyType("국민임대")).toBe("national_rental");
    expect(parseHousingType("오피스텔")).toBe("officetel");
    expect(parseHousingType("도시형생활주택")).toBe("urban_living");
  });
});

describe("notice", () => {
  it("뒤바뀐 접수 기간을 마감으로 보면 실패한다", () => {
    expect(getNoticeStatus({ applicationStart: "2026-11-30", applicationEnd: "2025-12-04" }, "2026-10-12")).toBe("open");
  });

  it("공식 마감인데 마감일이 오늘이면 접수중으로 보면 실패한다", () => {
    expect(
      getNoticeStatus(
        { applicationStart: "2026-12-28", applicationEnd: "2026-12-29", receptionClosed: true },
        "2026-12-29",
      ),
    ).toBe("closed");
  });

  it("접수 상태를 계산한다", () => {
    const n = { applicationStart: "2026-10-10", applicationEnd: "2026-10-20" };
    expect(getNoticeStatus(n, "2026-10-09")).toBe("upcoming");
    expect(getNoticeStatus(n, "2026-10-10")).toBe("open");
    expect(getNoticeStatus(n, "2026-10-20")).toBe("open");
    expect(getNoticeStatus(n, "2026-10-21")).toBe("closed");
    expect(getNoticeStatus({ applicationStart: null, applicationEnd: null }, "2026-10-21")).toBe("open");
  });
  it("가격/면적 요약", () => {
    const s = summarizeUnits({
      complexes: [
        {
          name: null,
          address: null,
          region: null,
          housingType: "apartment",
          households: null,
          units: [
            { name: null, exclusiveAreaM2: 26, households: 1, deposit: 5000000, monthlyRent: 100000 },
            { name: null, exclusiveAreaM2: 36, households: 1, deposit: 9000000, monthlyRent: null },
          ],
        },
      ],
    });
    expect(s).toEqual({ minDeposit: 5000000, minMonthlyRent: 100000, minAreaM2: 26, maxAreaM2: 36 });
  });
});

describe("identity", () => {
  it("청약홈 사업주체가 시공사가 아니면 LH와 다른 공고로 보면 실패한다", () => {
    const lh = createNotice(
      baseDraft({
        title: "안산신길2 A-1블록 신혼희망타운(공공분양) 입주자모집공고",
        organization: "한국토지주택공사",
        supplyType: "public_sale",
        applicationStart: null,
        applicationEnd: "2027-01-19",
      }),
    );
    const applyhome = createNotice(
      baseDraft({
        title: "안산신길2 A-1블록 신혼희망타운(공공분양)(본청약)",
        organization: "지평토건(주), 주식회사 동원개발",
        supplyType: "public_sale",
        applicationStart: "2027-01-11",
        applicationEnd: "2027-01-19",
        sources: [{ source: "applyhome", externalId: "apt:ansan", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    expect(isSameNotice(lh, applyhome)).toBe(true);
    expect(mergeNotice(lh, applyhome).applicationStart).toBe("2027-01-11");
  });

  it("같은 블록의 지분적립형과 공공분양을 같다고 보면 실패한다", () => {
    const sale = createNotice(
      baseDraft({
        title: "고양창릉 S-2블록 공공분양주택 입주자모집공고",
        organization: "한국토지주택공사",
        supplyType: "public_sale",
        applicationStart: "2027-01-04",
        applicationEnd: "2027-01-27",
      }),
    );
    const share = createNotice(
      baseDraft({
        title: "고양창릉지구 S-2블록 지분적립형 분양주택",
        organization: "(주)라인건설",
        supplyType: "public_sale",
        applicationStart: "2027-01-25",
        applicationEnd: "2027-01-27",
        sources: [{ source: "applyhome", externalId: "apt:share", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    expect(isSameNotice(sale, share)).toBe(false);
  });

  it("저장된 제목 끝의 new 표시를 다음 수집에서 지우지 않으면 실패한다", () => {
    const saved = createNotice(baseDraft({ title: "운북예단포빌 공가세대 일반매각 공고 new" }));
    const incoming = createNotice(baseDraft({ title: "운북예단포빌 공가세대 일반매각 공고" }));
    expect(saved.title).toBe("운북예단포빌 공가세대 일반매각 공고");
    expect(mergeNotice(saved, incoming).title).toBe("운북예단포빌 공가세대 일반매각 공고");
  });

  it("블록이 다르거나 마감이 다른 LH·청약홈 공고를 같다고 보면 실패한다", () => {
    const lh = createNotice(
      baseDraft({
        title: "시흥거모 A-10블록 공공분양주택 입주자모집공고",
        organization: "한국토지주택공사",
        supplyType: "public_sale",
        applicationStart: null,
        applicationEnd: "2027-01-05",
      }),
    );
    const otherBlock = createNotice(
      baseDraft({
        title: "시흥거모지구 A-6블록 공공분양주택(본청약)",
        organization: "한국토지주택공사 경기남부지역본부",
        supplyType: "public_sale",
        applicationStart: "2026-12-21",
        applicationEnd: "2027-01-05",
        sources: [{ source: "applyhome", externalId: "a6", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    const otherEnd = createNotice(
      baseDraft({
        title: "시흥거모지구 A-10블록 공공분양주택(본청약)",
        organization: "한국토지주택공사 경기남부지역본부",
        supplyType: "public_sale",
        applicationStart: "2026-11-02",
        applicationEnd: "2026-11-17",
        sources: [{ source: "applyhome", externalId: "old", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    expect(housingBlockKey("행복주택 모집")).toBeNull();
    expect(isSameNotice(lh, otherBlock)).toBe(false);
    expect(isSameNotice(lh, otherEnd)).toBe(false);
  });

  it("뒤바뀐 접수일로 mergeKey 가 바뀌면 실패한다", () => {
    const inverted = createNotice(baseDraft({ applicationStart: "2026-11-30", applicationEnd: "2025-12-04" }));
    const originalKey = createNotice(baseDraft({ applicationStart: "2026-11-30", applicationEnd: "2025-12-04" }));
    expect(inverted.mergeKey).toBe(buildMergeKey(baseDraft({ applicationStart: "2026-11-30", applicationEnd: "2025-12-04" })));
    expect(inverted.mergeKey.endsWith("|2025-12-04")).toBe(true);
    expect(inverted.applicationStart).toBe("2025-12-04");
    expect(inverted.applicationEnd).toBe("2026-11-30");
    expect(originalKey.id).toBe(inverted.id);
  });

  it("마감보다 늦은 공고일을 그대로 저장하면 실패한다", () => {
    const notice = createNotice(
      baseDraft({
        title: "[정정공고]광주쌍촌 영구임대(모집공고일:2026.02.19.)",
        applicationStart: null,
        applicationEnd: "2026-03-06",
        announcementDate: "2026-10-23",
        eligibilityText: "공고일: 2026-10-23 공급유형: national_rental",
      }),
    );
    expect(notice.announcementDate).toBe("2026-02-19");
    expect(notice.eligibilityText).toContain("공고일: 2026-02-19");
    expect(notice.eligibilityText).not.toContain("2026-10-23");
    expect(notice.eligibilityText).toContain("국민임대");
  });

  it("마감일 없는 공식 재수집이 잘못된 하루 마감을 유지하면 실패한다", () => {
    const closed = createNotice(
      baseDraft({
        title: "연천BIX 경기행복주택 기업체 기숙사 추가모집 공고",
        organization: "경기주택도시공사",
        applicationStart: "2026-09-01",
        applicationEnd: "2026-09-01",
        announcementDate: "2026-08-24",
        sources: [{ source: "gh", externalId: "sr7150-811", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    const openEnded = createNotice(
      baseDraft({
        title: "연천BIX 경기행복주택 기업체 기숙사 추가모집 공고",
        organization: "경기주택도시공사",
        applicationStart: "2026-09-01",
        applicationEnd: null,
        announcementDate: "2026-08-24",
        sources: [{ source: "gh", externalId: "sr7150-811", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    expect(mergeNotice(closed, openEnded).applicationEnd).toBeNull();
  });

  it("마이홈이 LH 공식 마감을 다시 열면 실패한다", () => {
    const lh = createNotice(
      baseDraft({
        title: "[경기남부] 집주인 임대주택 예비입주자 모집공고",
        applicationStart: null,
        applicationEnd: "2026-12-21",
        announcementDate: "2026-12-04",
      }),
    );
    const myhome = createNotice(
      baseDraft({
        title: "[경기남부] 집주인 임대주택 예비입주자 모집공고",
        applicationStart: "2026-12-16",
        applicationEnd: "2026-12-22",
        announcementDate: "2026-12-04",
        sources: [{ source: "myhome", externalId: "m-house", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    const merged = mergeNotice(lh, myhome);
    expect(merged.applicationEnd).toBe("2026-12-21");
    expect(merged.applicationStart).toBe("2026-12-16");
  });

  it("이전 회차가 마감돼도 정정 공고 요약이 접수마감으로 덮이면 실패한다", () => {
    const closedRound = createNotice(
      baseDraft({
        title: "[정정공고]대전대동2 1BL 공공분양 추가 입주자모집공고",
        announcementDate: "2026-09-04",
        applicationStart: null,
        applicationEnd: "2026-12-23",
        eligibilityText: "공고 상태: 접수마감\n공급유형: 분양주택 · 분양주택\n공고일: 2026-09-04\n접수 마감: 2026-12-23",
        sources: [
          {
            source: "lh",
            externalId: "0000061171",
            url: null,
            raw: { PAN_SS: "접수마감", CLSG_DT: "2027.11.30" },
            fetchedAt: "",
          },
        ],
      }),
    );
    const current = createNotice(
      baseDraft({
        title: "[정정공고]대전대동2 1BL 공공분양 추가 입주자모집공고",
        announcementDate: "2026-09-04",
        applicationStart: null,
        applicationEnd: "2027-11-30",
        eligibilityText: "공고 상태: 공고중\n공급유형: 분양주택 · 분양주택\n공고일: 2026-09-04\n접수 마감: 2027-11-30",
        sources: [
          {
            source: "lh",
            externalId: "0000061234",
            url: null,
            raw: { PAN_SS: "공고중", CLSG_DT: "2027.11.30" },
            fetchedAt: "",
          },
        ],
      }),
    );
    const openThenClosed = mergeNotice(current, closedRound);
    const closedThenOpen = mergeNotice(closedRound, current);
    expect(openThenClosed.eligibilityText).toContain("공고 상태: 공고중");
    expect(openThenClosed.eligibilityText).not.toContain("접수마감");
    expect(closedThenOpen.eligibilityText).toContain("공고 상태: 공고중");
    expect(closedThenOpen.eligibilityText).not.toContain("접수마감");
  });

  it("이전 회차가 마감돼도 정정 상세가 공고중이면 마감을 앞당기면 실패한다", () => {
    const closedRound = createNotice(
      baseDraft({
        title: "[정정공고]대전대동2 1BL 공공분양 추가 입주자모집공고",
        announcementDate: "2026-09-04",
        applicationStart: null,
        applicationEnd: "2026-12-21",
        sources: [
          {
            source: "lh",
            externalId: "0000061171",
            url: null,
            raw: { PAN_SS: "접수마감", CLSG_DT: "2027.09.04" },
            fetchedAt: "",
          },
        ],
      }),
    );
    const current = createNotice(
      baseDraft({
        title: "[정정공고]대전대동2 1BL 공공분양 추가 입주자모집공고",
        announcementDate: "2026-09-04",
        applicationStart: null,
        applicationEnd: "2027-11-30",
        sources: [
          {
            source: "lh",
            externalId: "0000061234",
            url: null,
            raw: { PAN_SS: "공고중", CLSG_DT: "2027.11.30" },
            fetchedAt: "",
          },
        ],
      }),
    );
    expect(mergeNotice(closedRound, current).applicationEnd).toBe("2027-11-30");
  });

  it("공고일이 다른 같은 제목을 같은 공고로 보면 실패한다", () => {
    const older = createNotice(
      baseDraft({
        title: "[정정공고]익산평화 공공분양주택 추가 입주자모집",
        announcementDate: "2025-03-05",
        applicationEnd: "2026-12-07",
      }),
    );
    const newer = createNotice(
      baseDraft({
        title: "[정정공고]익산평화 공공분양주택 추가 입주자모집",
        announcementDate: "2026-09-18",
        applicationEnd: "2026-12-21",
        sources: [{ source: "lh", externalId: "2", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    expect(isSameNotice(older, newer)).toBe(false);
  });

  it("제목 공고일도 마감보다 늦으면 null 로 정규화한다", () => {
    const notice = createNotice(
      baseDraft({
        title: "소유권이전등기 안내",
        applicationStart: "2026-08-18",
        applicationEnd: "2026-08-18",
        announcementDate: "2026-08-21",
      }),
    );
    expect(notice.announcementDate).toBeNull();
  });

  it("정정 회차가 공고중이면 병합 요약은 공고중을 유지한다", () => {
    const closedRound = createNotice(
      baseDraft({
        title: "[정정공고]대전대동2 1BL 공공분양 추가 입주자모집공고",
        applicationEnd: "2026-12-23",
        eligibilityText: "공고 상태: 접수마감\n접수 마감: 2026-12-23",
        sources: [{ source: "lh", externalId: "0000061171", url: null, raw: { PAN_SS: "접수마감", CLSG_DT: "2027.11.30" }, fetchedAt: "" }],
      }),
    );
    const current = createNotice(
      baseDraft({
        title: "[정정공고]대전대동2 1BL 공공분양 추가 입주자모집공고",
        applicationEnd: "2027-11-30",
        eligibilityText: "공고 상태: 공고중\n접수 마감: 2027-11-30",
        sources: [{ source: "lh", externalId: "0000061234", url: null, raw: { PAN_SS: "공고중", CLSG_DT: "2027.11.30" }, fetchedAt: "" }],
      }),
    );
    expect(mergeNotice(closedRound, current).eligibilityText).toContain("공고 상태: 공고중");
    expect(mergeNotice(current, closedRound).applicationEnd).toBe("2027-11-30");
  });

  it("기관명을 정규화한다", () => {
    expect(normalizeOrganization("한국토지주택공사")).toBe("lh");
    expect(normalizeOrganization("LH")).toBe("lh");
    expect(normalizeOrganization("서울주택도시공사")).toBe("sh");
  });
  it("같은 공고는 같은 id/mergeKey를 가진다 (정정 표기 무시)", () => {
    const a = createNotice(baseDraft());
    const b = createNotice(baseDraft({ title: "[정정] 2026년 청년 행복주택 입주자 모집", organization: "LH" }));
    expect(a.mergeKey).toBe(b.mergeKey);
    expect(a.id).toBe(b.id);
    expect(isSameNotice(a, b)).toBe(true);
  });
  it("다른 공고는 구분한다", () => {
    const a = createNotice(baseDraft());
    const b = createNotice(baseDraft({ title: "다른 공고", sources: [{ source: "sh", externalId: "9", url: null, raw: {}, fetchedAt: "" }] }));
    expect(isSameNotice(a, b)).toBe(false);
  });
  it("같은 블록·마감의 LH와 청약홈 공공분양은 같은 공고로 본다", () => {
    const lh = createNotice(
      baseDraft({
        title: "[정정공고]수원당수 B-3블록 공공분양주택 입주자모집공고",
        organization: "한국토지주택공사",
        supplyType: "public_sale",
        applicationStart: null,
        applicationEnd: "2026-12-30",
      }),
    );
    const applyhome = createNotice(
      baseDraft({
        title: "수원당수지구 B-3블록 공공분양주택",
        organization: "한국토지주택공사 경기남부지역본부",
        supplyType: "public_sale",
        applicationStart: "2026-12-28",
        applicationEnd: "2026-12-30",
        sources: [{ source: "applyhome", externalId: "apt:1", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    expect(housingBlockKey(lh.title)).toBe(housingBlockKey(applyhome.title));
    expect(isSameNotice(lh, applyhome)).toBe(true);
    const merged = mergeNotice(lh, applyhome);
    expect(merged.applicationStart).toBe("2026-12-28");
    expect(merged.sources.map((s) => s.source).sort()).toEqual(["applyhome", "lh"]);
  });
  it("같은 제목·공고일이면 마감이 달라도 같은 공고로 본다", () => {
    const closed = createNotice(
      baseDraft({
        title: "[정정공고]2026 하남시 장기전세 예비입주자 모집공고",
        announcementDate: "2026-12-10",
        applicationStart: null,
        applicationEnd: "2026-12-21",
        sources: [{ source: "lh", externalId: "1224", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    const staleOpen = createNotice(
      baseDraft({
        title: "[정정공고]2026 하남시 장기전세 예비입주자 모집공고",
        announcementDate: "2026-12-10",
        applicationStart: "2026-12-21",
        applicationEnd: "2026-12-23",
        sources: [{ source: "lh", externalId: "1192", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    expect(isSameNotice(closed, staleOpen)).toBe(true);
  });

  it("병합 시 소스를 합치고 기존 id를 유지한다", () => {
    const a = createNotice(baseDraft());
    const b = createNotice(
      baseDraft({
        url: "https://example.com/b",
        winnerAnnouncementDate: "2026-11-01",
        housingTypes: ["officetel"],
        sources: [{ source: "myhome", externalId: "m1", url: null, raw: {}, fetchedAt: "" }],
      }),
    );
    const merged = mergeNotice(a, b);
    expect(merged.id).toBe(a.id);
    expect(merged.url).toBe("https://example.com/a");
    expect(merged.winnerAnnouncementDate).toBe("2026-11-01");
    expect(merged.housingTypes.sort()).toEqual(["apartment", "officetel"]);
    expect(merged.sources.map((s) => s.source).sort()).toEqual(["lh", "myhome"]);
  });
});

describe("evaluateEligibility", () => {
  const today = "2026-10-12";
  const open = { applicationStart: "2026-10-01", applicationEnd: "2026-10-20" };

  it("마감된 공고는 불가", () => {
    const r = evaluateEligibility({ supplyType: "happy_housing", applicationStart: null, applicationEnd: "2026-10-01" }, { age: 30 }, today);
    expect(r.verdict).toBe("ineligible");
  });
  it("조건이 비어 있으면 확인 필요", () => {
    expect(evaluateEligibility({ supplyType: "happy_housing", ...open }, {}, today).verdict).toBe("check");
  });
  it("청년매입임대: 연령 초과는 불가", () => {
    const r = evaluateEligibility(
      { supplyType: "youth_purchase_rental", ...open },
      { age: 45, isHomeless: true, isMarried: false, incomeRatioPercent: 50 },
      today,
    );
    expect(r.verdict).toBe("ineligible");
    expect(r.reasons.join(" ")).toContain("연령");
  });
  it("청년매입임대: 모두 충족하면 가능", () => {
    const r = evaluateEligibility(
      { supplyType: "youth_purchase_rental", ...open },
      { age: 28, isHomeless: true, isMarried: false, incomeRatioPercent: 60, totalAssetWon: 50_000_000, carValueWon: 0 },
      today,
    );
    expect(r.verdict).toBe("eligible");
  });
  it("행복주택: 청년이면 소득 100% 이하 가능, 초과는 불가", () => {
    const base = { age: 30, isHomeless: true, totalAssetWon: 50_000_000, carValueWon: 0 };
    expect(evaluateEligibility({ supplyType: "happy_housing", ...open }, { ...base, incomeRatioPercent: 90 }, today).verdict).toBe("eligible");
    expect(evaluateEligibility({ supplyType: "happy_housing", ...open }, { ...base, incomeRatioPercent: 110 }, today).verdict).toBe("ineligible");
  });
  it("행복주택: 연령 초과여도 신혼부부면 대상, 신혼 소득 120%까지", () => {
    const r = evaluateEligibility(
      { supplyType: "happy_housing", ...open },
      { age: 42, isHomeless: true, isNewlywed: true, incomeRatioPercent: 115, totalAssetWon: 100_000_000, carValueWon: 0 },
      today,
    );
    expect(r.verdict).toBe("eligible");
  });
  it("입력이 부족하면 확인 필요", () => {
    const r = evaluateEligibility({ supplyType: "national_rental", ...open }, { age: 30 }, today);
    expect(r.verdict).toBe("check");
  });
  it("유주택자는 무주택 요건 불가", () => {
    const r = evaluateEligibility({ supplyType: "national_rental", ...open }, { isHomeless: false, incomeRatioPercent: 40 }, today);
    expect(r.verdict).toBe("ineligible");
  });
  it("공급유형 other는 항상 확인 필요", () => {
    expect(evaluateEligibility({ supplyType: "other", ...open }, { age: 30 }, today).verdict).toBe("check");
  });
});
