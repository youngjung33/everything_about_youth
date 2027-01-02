import { beforeEach, describe, expect, it } from "vitest";
import { silentLogger } from "@/common/application/system";
import { parseSido, resolveRegionFromAddress, resolveSidos } from "@/common/domain/region";
import { openSqlite, runMigrations, type SqliteConnection } from "@/common/infrastructure/persistence/sqlite/client";
import type { NoticeSourcePort } from "@/features/housing/application/ports/notice-source";
import { SyncNoticesFromSource } from "@/features/housing/application/use-cases/sync-notices-from-source";
import { evaluateEligibility } from "@/features/housing/domain/eligibility/evaluate";
import { incomeLimitWon, medianIncomeYear } from "@/features/housing/domain/eligibility/standards";
import { refineSupplyType, resolveSupplyType, type SourceId } from "@/features/housing/domain/enums";
import { createNotice, isSameNotice, mergeNotice } from "@/features/housing/domain/identity";
import type { NoticeDraft, NoticeSourceRef } from "@/features/housing/domain/notice";
import { SqliteNoticeRepository } from "@/features/housing/infrastructure/persistence/sqlite/sqlite-notice-repository";
import { SqliteSyncRunRepository } from "@/features/housing/infrastructure/persistence/sqlite/sqlite-sync-run-repository";
import { mapApplyhomeDetail } from "@/features/housing/infrastructure/sources/applyhome/applyhome-mapper";
import { resolveBoardSupplyType } from "@/features/housing/infrastructure/sources/crawlers/board-crawler";
import { correctEndYear, extractApplicationPeriod, repairSwappedPeriod } from "@/features/housing/infrastructure/sources/crawlers/board-text";
import { ghStrategy } from "@/features/housing/infrastructure/sources/crawlers/gh/gh-strategy";
import { mapLhItem } from "@/features/housing/infrastructure/sources/lh/lh-mapper";
import { LhSource } from "@/features/housing/infrastructure/sources/lh/lh-source";
import { mapMyhomeItems } from "@/features/housing/infrastructure/sources/myhome/myhome-mapper";
import { MyhomeSource } from "@/features/housing/infrastructure/sources/myhome/myhome-source";

const FETCHED_AT = "2027-01-02T03:00:00.000Z";
const ctx = { fetchedAt: FETCHED_AT, today: "2027-01-02" };
const MERGED = "전남광주통합특별시";

const ref = (source: SourceId, externalId: string, raw: unknown = {}): NoticeSourceRef => ({ source, externalId, url: null, raw, fetchedAt: FETCHED_AT });
const draft = (over: Partial<NoticeDraft> = {}): NoticeDraft => ({
  title: "공고",
  organization: "LH",
  supplyType: "purchase_rental",
  housingTypes: [],
  regions: [],
  applicationStart: null,
  applicationEnd: "2027-01-20",
  announcementDate: null,
  winnerAnnouncementDate: null,
  totalHouseholds: null,
  eligibilityText: null,
  url: null,
  complexes: [],
  sources: [ref("lh", "1")],
  ...over,
});
const lh = (over: Record<string, string> = {}) => ({
  PAN_ID: "1",
  PAN_NM: "매입임대 모집",
  UPP_AIS_TP_CD: "13",
  UPP_AIS_TP_NM: "주거복지",
  AIS_TP_CD_NM: "매입임대",
  CNP_CD_NM: "서울특별시",
  CLSG_DT: "2027.01.27",
  ...over,
});
const emptyApi = JSON.stringify({ response: { header: { resultCode: "00" }, body: { totalCount: 0, item: [] } } });
const publicRows = (from: number, n: number) =>
  Array.from({ length: n }, (_, i) => ({ pblancId: String(from + i), pblancNm: `국민임대 ${from + i} 입주자 모집`, suplyTyNm: "국민임대" }));
const myhome = (postText: (url: string, body: Record<string, string>) => Promise<string>, onWarn?: (m: string) => void) =>
  new MyhomeSource({ serviceKey: "k", delayMs: 0, getText: async (url) => (url.includes("DetailView") ? "" : emptyApi), postText, onWarn });

describe("청년매입임대 분류", () => {
  it("다른 계층이 섞인 제목을 청년매입임대로 보면 실패한다", () => {
    for (const group of ["신혼", "고령", "다자녀", "일반"]) {
      expect(resolveSupplyType("매입임대", `청년·${group} 매입임대`)).toBe("purchase_rental");
      expect(resolveSupplyType("다가구임대(예비)", `청년·${group} 매입임대`)).toBe("purchase_rental");
      expect(resolveSupplyType("", `청년·${group} 주택`)).toBe("other");
    }
    expect(resolveBoardSupplyType(ghStrategy, "청년·신혼 매입임대 모집", "")).toBe("purchase_rental");
  });

  it("제목이 비어 있거나 다른 유형이면 그대로 둔다", () => {
    expect(refineSupplyType("purchase_rental", null)).toBe("purchase_rental");
    expect(resolveSupplyType("행복주택", "청년 행복주택")).toBe("happy_housing");
  });

  it("LH·마이홈·게시판의 청년 전용 제목을 청년매입임대로 분류한다", () => {
    expect(mapLhItem(lh({ PAN_NM: "기숙사형 청년주택 모집" }), ctx)!.supplyType).toBe("youth_purchase_rental");
    expect(mapMyhomeItems([{ pblancId: "1", pblancNm: "[청년형] 주택", suplyTyNm: "매입임대" }], ctx)[0]!.supplyType).toBe("youth_purchase_rental");
    expect(resolveBoardSupplyType({}, "청년 주택 모집", "")).toBe("youth_purchase_rental");
  });

  it("신혼희망타운 행복주택은 행복주택", () => {
    expect(resolveSupplyType("행복주택(신혼희망)", "신혼희망타운 행복주택")).toBe("happy_housing");
    expect(resolveSupplyType("", "신혼희망타운 행복주택")).toBe("happy_housing");
  });
});

describe("묶음 지역 해석", () => {
  it("입력이 비어 있으면 빈 목록", () => {
    expect(resolveSidos(null)).toEqual([]);
    expect(resolveSidos("전국", "전국 매입임대")).toEqual([]);
    expect(resolveRegionFromAddress(MERGED)).toBeNull();
  });

  it("다른 단어 속 지명이나 경기 광주를 잘못 읽으면 실패한다", () => {
    expect(resolveSidos(MERGED, "성장성 있는 주택 동구역")).toEqual(["광주", "전남"]);
    expect(resolveSidos("경기도", "경기 광주시 매입임대")).toEqual(["경기"]);
    expect(resolveSidos("전국", "경기 광주시 매입임대")).toEqual([]);
    expect(resolveSidos("경상북도", "대구경북(구미)지역 모집")).toEqual(["경북"]);
    expect(parseSido(MERGED)).toBe("광주");
  });

  it("전남광주 묶음을 시군구·단지명으로 좁힌다", () => {
    expect(resolveSidos("전국", "[전남광주통합특별시 해남군] 일반 매입임대")).toEqual(["전남"]);
    expect(resolveSidos(MERGED, "광주첨단 H-1BL")).toEqual(["광주"]);
    expect(resolveSidos(MERGED, "광산구, 북구")).toEqual(["광주"]);
    expect(resolveSidos(MERGED, "장성삼계 행복주택")).toEqual(["전남"]);
    expect(resolveSidos(MERGED, "광주우산·영광단주")).toEqual(["광주", "전남"]);
    expect(resolveSidos(MERGED, "[광주전남지역본부] 모집")).toEqual(["광주", "전남"]);
    expect(resolveRegionFromAddress("전남광주통합특별시 나주시 빛가람동")).toEqual({ sido: "전남", sigungu: "나주시" });
    const [d] = mapMyhomeItems([{ pblancId: "1", pblancNm: "모집", brtcNm: MERGED, signguNm: "목포시" }], ctx);
    expect(d!.regions).toEqual([{ sido: "전남", sigungu: "목포시" }]);
  });

  it("대구경북 묶음은 두 시·도", () => {
    expect(resolveSidos("대구경북")).toEqual(["대구", "경북"]);
    expect(resolveSidos("대구광역시 외", "대구경북지역 모집")).toEqual(["대구", "경북"]);
  });
});

describe("LH 전체 유형 조회", () => {
  it("토지·상가 코드가 섞이면 실패한다", async () => {
    const body = JSON.stringify([{ dsList: [lh({ PAN_ID: "a", UPP_AIS_TP_CD: "01", AIS_TP_CD_NM: "기타", UPP_AIS_TP_NM: "기타" }), lh({ PAN_ID: "b", UPP_AIS_TP_CD: "22" }), lh()] }]);
    const source = new LhSource({ serviceKey: "k", delayMs: 0, fetchSupply: false, getText: async () => body });
    expect((await source.fetchNotices(ctx)).map((d) => d.sources[0]!.externalId)).toEqual(["1"]);
  });

  it("유형 없이 조회한 창릉 지분적립형을 청약홈 공고와 합친다", async () => {
    const item = lh({ PAN_ID: "0000061242", UPP_AIS_TP_CD: "55", UPP_AIS_TP_NM: "공공분양(지분적립형)", AIS_TP_CD_NM: "공공분양(지분적립형)", PAN_NM: "고양창릉 S-2블록 지분적립형 분양주택 입주자모집공고", CNP_CD_NM: "경기도" });
    const urls: string[] = [];
    const source = new LhSource({ serviceKey: "k", delayMs: 0, fetchSupply: false, getText: async (url) => (urls.push(url), JSON.stringify([{ dsList: [item] }])) });
    const [d] = await source.fetchNotices(ctx);
    expect(urls).toHaveLength(1);
    expect(new URL(urls[0]!).searchParams.has("UPP_AIS_TP_CD")).toBe(false);
    const other = mapApplyhomeDetail({ HOUSE_MANAGE_NO: "2026000655", HOUSE_NM: "고양창릉지구 S-2블록 지분적립형 분양주택", HOUSE_DTL_SECD_NM: "국민", BSNS_MBY_NM: "시공사", RCEPT_BGNDE: "2027-01-25", RCEPT_ENDDE: "2027-01-27" }, "apt", ctx)!;
    expect(isSameNotice(createNotice(d!), createNotice(other))).toBe(true);
  });
});

describe("마감 연도 오기", () => {
  it("요일이 없는 날짜나 맞지 않는 요일은 그대로 둔다", () => {
    expect(correctEndYear("2026-11-30", "2025-12-04", "")).toBe("2025-12-04");
    expect(correctEndYear("2026-11-30", "2025-12-04", ".(목)")).toBe("2025-12-04");
    expect(correctEndYear("2026-11-30", "2026-12-04", ".(금)")).toBe("2026-12-04");
    // 2026-11-02(월)은 시작보다 앞서므로 쓰지 않는다.
    expect(correctEndYear("2026-11-30", "2025-11-02", ".(월)")).toBe("2025-11-02");
  });

  it("해를 넘기는 기간은 다음 해로 고친다", () => {
    expect(extractApplicationPeriod("접수기간 : 2026.12.28(월) ~ 2026.01.08(금)")).toEqual({ start: "2026-12-28", end: "2027-01-08" });
  });
});

describe("저장된 오기 보정", () => {
  const group = "도시형/오피스텔/생활숙박시설/민간임대";
  const urbty = (detail: string) => mapApplyhomeDetail({ HOUSE_MANAGE_NO: "1", PBLANC_NO: "1", HOUSE_NM: "집", HOUSE_SECD_NM: group, HOUSE_DTL_SECD_NM: detail, SUBSCRPT_RCEPT_BGNDE: "2027-01-05", SUBSCRPT_RCEPT_ENDDE: "2027-01-06" }, "urbty", ctx)!;
  const excerpt = "○ 신청기간 : 2026. 11. 30.(월) ~ 2025. 12. 04.(금)";

  it("청약홈 묶음 이름만 보고 오피스텔을 민간임대로 보면 실패한다", () => {
    expect(urbty("오피스텔").supplyType).toBe("private_sale");
    expect(urbty("").supplyType).toBe("private_sale");
    expect(urbty("민간임대").supplyType).toBe("private_rental");
  });

  it("원문과 관계없는 저장 기간은 건드리지 않는다", () => {
    expect(repairSwappedPeriod(null, "2026-11-30", excerpt)).toBeNull();
    expect(repairSwappedPeriod("2026-11-30", "2026-12-04", excerpt)).toBeNull();
    expect(repairSwappedPeriod("2025-12-04", "2026-11-30", "")).toBeNull();
  });

  it("뒤바뀐 기간과 잘못 저장된 오피스텔 분류를 고친다", async () => {
    const conn = openSqlite(":memory:");
    runMigrations(conn.db);
    const repo = new SqliteNoticeRepository(conn.db);
    const swapped = createNotice(draft({ title: "영구임대", applicationStart: "2025-12-04", applicationEnd: "2026-11-30", sources: [ref("sh", "1", { excerpt })] }));
    const office = { ...createNotice(urbty("오피스텔")), supplyType: "private_rental" as const, eligibilityText: "공급유형: 민간임대" };
    await repo.upsertMany([swapped, office]);
    expect(await repo.repairClassification()).toBe(2);
    expect(await repo.findById(swapped.id)).toMatchObject({ applicationStart: "2026-11-30", applicationEnd: "2026-12-04" });
    expect(await repo.findById(office.id)).toMatchObject({ supplyType: "private_sale", eligibilityText: "공급유형: 민간분양" });
    expect(await repo.repairClassification()).toBe(0);
  });
});

describe("마이홈 공개 목록 완결성", () => {
  it("중간 쪽 조회 실패면 경고하고 목록을 확정하지 않는다", async () => {
    const warnings: string[] = [];
    const source = myhome(async (_, body) => {
      if (body.pageIndex === "2") throw new Error("boom");
      return JSON.stringify({ resultCnt: 8, resultList: publicRows(0, 5) });
    }, (m) => warnings.push(m));
    expect(await source.fetchNotices(ctx)).toHaveLength(5);
    expect(source.listedExternalIds()).toBeNull();
    expect(warnings[0]).toContain("boom");
  });

  it("손상·부족·반복·빈 응답은 확정하지 않는다", async () => {
    const bodies = ["{x", "{}", JSON.stringify({ resultCnt: 0, resultList: [] }), JSON.stringify({ resultCnt: 9, resultList: publicRows(0, 3) }), JSON.stringify({ resultCnt: 20, resultList: publicRows(0, 5) })];
    for (const body of bodies) {
      const source = myhome(async () => body);
      await source.fetchNotices(ctx);
      expect(source.listedExternalIds()).toBeNull();
    }
  });

  it("끝까지 읽으면 게시 중 id 를 돌려준다", async () => {
    const source = myhome(async (_, body) => JSON.stringify({ resultCnt: 7, resultList: body.pageIndex === "1" ? publicRows(0, 5) : publicRows(5, 2) }));
    await source.fetchNotices(ctx);
    expect(source.listedExternalIds()).toHaveLength(7);
  });
});

describe("연도별 기준 중위소득", () => {
  it("공고일이 없는 경우 2026년 표를 쓴다", () => {
    expect(medianIncomeYear(null)).toBe(2026);
    expect(medianIncomeYear("2026-12-31")).toBe(2026);
  });

  it("2027년 공고에는 2027년 표를 쓴다", () => {
    expect(incomeLimitWon("median", 150, 1, true, 2027)).toBe(4_651_271);
    const notice = { supplyType: "integrated_public_rental" as const, applicationStart: "2027-01-10", applicationEnd: "2027-01-20" };
    const profile = { householdSize: 1, monthlyIncomeWon: 4_500_000 };
    expect(evaluateEligibility({ ...notice, announcementDate: "2026-12-30" }, profile, "2027-01-05").verdict).toBe("ineligible");
    const next = evaluateEligibility({ ...notice, announcementDate: "2027-01-04" }, profile, "2027-01-05");
    expect(next.verdict).not.toBe("ineligible");
    expect(next.notes.join(" ")).toContain("2027년 기준 중위소득");
  });
});

describe("저장된 공고 보정과 동기화", () => {
  let conn: SqliteConnection;
  let repo: SqliteNoticeRepository;
  const clock = { now: () => new Date(FETCHED_AT) };
  const sync = (sources: NoticeSourcePort[]) => new SyncNoticesFromSource(sources, repo, new SqliteSyncRunRepository(conn.db), clock, silentLogger);
  const myhomeSource = (listed: string[] | null): NoticeSourcePort => ({
    id: "myhome",
    label: "myhome",
    checkAvailability: () => ({ available: true }),
    fetchNotices: async () => [draft({ title: "새 공고", sources: [ref("myhome", "new")] })],
    listedExternalIds: () => listed,
  });
  const undated = (title: string, sources: NoticeSourceRef[]) => createNotice(draft({ title, applicationEnd: null, sources }));

  beforeEach(() => {
    conn = openSqlite(":memory:");
    runMigrations(conn.db);
    repo = new SqliteNoticeRepository(conn.db);
  });

  it("목록 조회가 실패했으면 무날짜 마이홈 공고를 닫지 않는다", async () => {
    const old = undated("옛 공고", [ref("myhome", "old")]);
    await repo.upsertMany([old]);
    await sync([myhomeSource(null)]).execute();
    expect((await repo.findById(old.id))!.applicationEnd).toBeNull();
  });

  it("보정 실패는 수집을 막지 않는다", async () => {
    repo.repairClassification = async () => {
      throw new Error("boom");
    };
    expect((await sync([myhomeSource(null)]).execute())[0]!.status).toBe("success");
  });

  it("다른 출처가 섞인 공고를 닫으면 실패한다", async () => {
    const mixed = undated("혼합", [ref("myhome", "m"), ref("lh", "l")]);
    await repo.upsertMany([mixed]);
    expect(await repo.closeUndatedExclusive("myhome", ["x"], "2027-01-02")).toBe(0);
  });

  it("수집 범위 밖의 옛 분류·지역을 고치고 다시 돌려도 같다", async () => {
    const fresh = createNotice(draft({ title: "[전남광주통합특별시 해남군] 청년 매입임대", sources: [ref("lh", "1", { CNP_CD_NM: "전국" }), ref("myhome", "2", { mhshldBrtcCodeNm: MERGED })] }));
    await repo.upsertMany([{ ...fresh, supplyType: "purchase_rental", regions: [{ sido: "광주", sigungu: null }] }]);
    expect(mergeNotice((await repo.findById(fresh.id))!, fresh)).toMatchObject({ id: fresh.id, supplyType: "youth_purchase_rental", regions: [{ sido: "전남", sigungu: null }] });
    expect(await repo.repairClassification()).toBe(1);
    expect(await repo.findById(fresh.id)).toMatchObject({ supplyType: "youth_purchase_rental", regions: [{ sido: "전남", sigungu: null }] });
    expect(await repo.repairClassification()).toBe(0);
  });

  it("목록을 다 읽었으면 사라진 무날짜 마이홈 공고를 닫는다", async () => {
    const old = undated("옛 공고", [ref("myhome", "old")]);
    await repo.upsertMany([old]);
    await sync([myhomeSource(["new"])]).execute();
    expect((await repo.findById(old.id))!.applicationEnd).toBe("2027-01-01");
  });
});
