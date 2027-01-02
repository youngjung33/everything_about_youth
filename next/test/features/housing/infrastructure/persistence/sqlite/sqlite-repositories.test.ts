import { beforeEach, describe, expect, it } from "vitest";
import { createNotice } from "@/features/housing/domain/identity";
import type { Complex, NoticeDraft } from "@/features/housing/domain/notice";
import { openSqlite, runMigrations, type SqliteConnection } from "@/common/infrastructure/persistence/sqlite/client";
import { SqliteUserStore } from "@/common/infrastructure/persistence/sqlite/sqlite-user-store";
import { SqliteNoticeRepository } from "@/features/housing/infrastructure/persistence/sqlite/sqlite-notice-repository";
import { SqliteSavedNoticeRepository } from "@/features/housing/infrastructure/persistence/sqlite/sqlite-saved-notice-repository";
import { SqliteSyncRunRepository } from "@/features/housing/infrastructure/persistence/sqlite/sqlite-sync-run-repository";

const TODAY = "2026-10-12";

const complex = (over: Partial<Complex> = {}): Complex => ({
  name: "테스트단지",
  address: "서울특별시 강남구 어딘가",
  region: { sido: "서울", sigungu: "강남구" },
  housingType: "apartment",
  households: 100,
  units: [{ name: "26A", exclusiveAreaM2: 26.5, households: 10, deposit: 50_000_000, monthlyRent: 150_000 }],
  ...over,
});

let seq = 0;
const make = (over: Partial<NoticeDraft> = {}) => {
  seq++;
  return createNotice({
    title: `공고 ${seq}`,
    organization: "LH",
    supplyType: "happy_housing",
    housingTypes: ["apartment"],
    regions: [{ sido: "서울", sigungu: "강남구" }],
    applicationStart: "2026-10-01",
    applicationEnd: "2026-10-20",
    announcementDate: "2026-09-28",
    winnerAnnouncementDate: null,
    totalHouseholds: 100,
    eligibilityText: null,
    url: `https://example.com/${seq}`,
    complexes: [complex()],
    sources: [{ source: "lh", externalId: `ext-${seq}`, url: null, raw: { a: 1 }, fetchedAt: "2026-10-12T00:00:00Z" }],
    ...over,
  });
};

describe("SqliteNoticeRepository", () => {
  let conn: SqliteConnection;
  let repo: SqliteNoticeRepository;

  beforeEach(() => {
    seq = 0;
    conn = openSqlite(":memory:");
    runMigrations(conn.db);
    repo = new SqliteNoticeRepository(conn.db);
  });

  it("findByIds 는 빈 목록이면 빈 배열", async () => {
    expect(await repo.findByIds([])).toEqual([]);
  });

  it("공식 마감인데 마감일이 오늘인 공고가 접수중 검색에 남으면 실패한다", async () => {
    const n = make({
      title: "당일공식마감",
      applicationStart: "2026-10-01",
      applicationEnd: TODAY,
      receptionClosed: true,
    });
    await repo.upsertMany([n]);
    const open = await repo.search({ today: TODAY, sort: "deadline", statuses: ["open"] });
    expect(open.items.map((i) => i.title)).not.toContain("당일공식마감");
    const closed = await repo.search({ today: TODAY, sort: "deadline", statuses: ["closed"] });
    expect(closed.items.map((i) => i.title)).toContain("당일공식마감");
    expect((await repo.findById(n.id))?.receptionClosed).toBe(true);
  });

  it("공식 마감 표시가 마감일을 어제로 덮으면 실패한다", async () => {
    const n = make({ title: "공식마감유지", applicationStart: "2026-10-01", applicationEnd: TODAY });
    await repo.upsertMany([n]);
    await repo.closeNoticeIds([n.id], TODAY);
    expect((await repo.findById(n.id))?.applicationEnd).toBe(TODAY);
    expect((await repo.findById(n.id))?.receptionClosed).toBe(true);
  });


  it("공고일이 같은데 마감만 다른 정정 공고를 findExistingFor 가 못 찾으면 실패한다", async () => {
    const closed = make({
      title: "[정정공고]2026 하남시 장기전세 예비입주자 모집공고",
      organization: "한국토지주택공사",
      announcementDate: "2026-12-10",
      applicationStart: null,
      applicationEnd: "2026-12-21",
      sources: [{ source: "lh", externalId: "1224", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
    });
    await repo.upsertMany([closed]);
    const stale = make({
      title: "[정정공고]2026 하남시 장기전세 예비입주자 모집공고",
      organization: "한국토지주택공사",
      announcementDate: "2026-12-10",
      applicationStart: "2026-12-21",
      applicationEnd: "2026-12-23",
      sources: [{ source: "lh", externalId: "1192", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
    });
    expect((await repo.findExistingFor([stale])).map((x) => x.id)).toEqual([closed.id]);
  });

  it("블록이 다른 같은 마감 공고를 findExistingFor 가 찾으면 실패한다", async () => {
    const lh = make({
      title: "시흥거모 A-10블록 공공분양주택 입주자모집공고",
      organization: "한국토지주택공사",
      supplyType: "public_sale",
      applicationStart: null,
      applicationEnd: "2027-01-05",
    });
    await repo.upsertMany([lh]);
    const other = make({
      title: "시흥거모지구 A-6블록 공공분양주택(본청약)",
      organization: "한국토지주택공사 경기남부지역본부",
      supplyType: "public_sale",
      applicationStart: "2026-12-21",
      applicationEnd: "2027-01-05",
      sources: [{ source: "applyhome", externalId: "apt:a6", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
    });
    expect(await repo.findExistingFor([other])).toEqual([]);
  });

  it("없는 id 를 지워도 다른 공고는 남긴다", async () => {
    const kept = make({ title: "남을 공고" });
    await repo.upsertMany([kept]);
    await repo.deleteByIds!(["missing-id"]);
    expect(await repo.findById(kept.id)).not.toBeNull();
  });

  it("저장된 LH 지역명이 전남광주인데 지역이 비면 실패한다", async () => {
    const stale = make({
      title: "광주전남 잔여세대 일반매각 공고",
      regions: [],
      complexes: [],
      sources: [
        {
          source: "lh",
          externalId: "bitgaram-1",
          url: null,
          raw: { CNP_CD_NM: "전남광주통합특별시" },
          fetchedAt: "2026-10-12T00:00:00Z",
        },
      ],
    });
    await repo.upsertMany([{ ...stale, regions: [] }]);
    expect(await repo.backfillLhRegions!()).toBe(1);
    expect((await repo.findById(stale.id))!.regions.map((r) => r.sido).sort()).toEqual(["광주", "전남"]);
  });

  it("공식기간으로 이미 닫힌 마이홈 LH 공고가 공식기간 보정 대상에서 빠지면 실패한다", async () => {
    const stale = make({
      title: "울산광역시 국민임대주택 예비입주자 정례모집 공고(2025.09.15.)",
      applicationStart: "2025-09-29",
      applicationEnd: "2025-10-01",
      winnerAnnouncementDate: "2026-01-30",
      url: "https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?panId=2015122300018799",
      sources: [
        {
          source: "myhome",
          externalId: "18977",
          url: "https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?panId=2015122300018799",
          raw: {},
          fetchedAt: "2026-10-12T00:00:00Z",
        },
      ],
    });
    await repo.upsertMany([stale]);
    const targets = await repo.listLhStatusTargets!(TODAY);
    expect(targets.map((item) => item.id)).toContain(stale.id);
  });

  it("어제 마감으로 닫힌 마이홈 LH 공고가 공식기간 보정 대상에서 빠지면 실패한다", async () => {
    const stale = make({
      title: "울산광역시 국민임대주택 예비입주자 정례모집 공고(2025.09.15.)",
      applicationStart: "2025-09-29",
      applicationEnd: "2026-10-11",
      url: "https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?panId=2015122300018799",
      sources: [
        {
          source: "myhome",
          externalId: "18977",
          url: "https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?panId=2015122300018799",
          raw: {},
          fetchedAt: "2026-10-12T00:00:00Z",
        },
      ],
    });
    await repo.upsertMany([stale]);
    const targets = await repo.listLhStatusTargets!(TODAY);
    expect(targets.map((item) => item.id)).toContain(stale.id);
  });

  it("마지막 날 하루 앞당겨 닫힌 LH 공고를 다시 확인하지 않으면 실패한다", async () => {
    const lhOnly = (panId: string, applicationEnd: string) =>
      make({
        title: `LH 공고 ${panId}`,
        applicationEnd,
        url: `https://apply.lh.or.kr/${panId}`,
        sources: [{ source: "lh", externalId: panId, url: `https://apply.lh.or.kr/${panId}`, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
      });
    const recent = lhOnly("recent", "2026-10-10");
    const old = lhOnly("old", "2026-09-01");
    await repo.upsertMany([recent, old]);
    expect((await repo.listLhStatusTargets!(TODAY)).map((item) => item.id)).toEqual([recent.id]);
  });

  it("마이홈만 있는 LH 상세 주소가 공식상태 대상에서 빠지면 실패한다", async () => {
    const stale = make({
      title: "울산광역시 국민임대주택 예비입주자 정례모집 공고(2025.09.15.)",
      applicationStart: "2025-09-29",
      applicationEnd: "2029-10-01",
      url: "https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?panId=2015122300018799",
      sources: [
        {
          source: "myhome",
          externalId: "18977",
          url: "https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?panId=2015122300018799",
          raw: {},
          fetchedAt: "2026-10-12T00:00:00Z",
        },
      ],
    });
    await repo.upsertMany([stale]);
    const targets = await repo.listLhStatusTargets!(TODAY);
    expect(targets).toHaveLength(1);
    expect(targets[0]!.urls).toContain(
      "https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?panId=2015122300018799",
    );
  });

  it("마이홈 지자체 공고가 공식기간 보정 대상에서 빠지면 실패한다", async () => {
    const local = make({
      title: "안양시 청년임대주택(행복주택) 예비입주자(우선공급) 모집공고(삼신6차,비산초교)",
      organization: "안양도시공사",
      applicationStart: "2026-11-30",
      applicationEnd: "2027-03-31",
      url: "https://auchome.auc.or.kr",
      sources: [
        {
          source: "myhome",
          externalId: "21629",
          url: "https://auchome.auc.or.kr",
          raw: { pcUrl: "https://www.myhome.go.kr/hws/portal/sch/selectRsdtRcritNtcDetailView.do?pblancId=21629" },
          fetchedAt: "2026-10-12T00:00:00Z",
        },
      ],
    });
    await repo.upsertMany([local]);
    const targets = await repo.listOfficialPeriodTargets!(TODAY);
    expect(targets).toHaveLength(1);
    expect(targets[0]!.urls).toEqual(
      expect.arrayContaining([
        "https://auchome.auc.or.kr",
        "https://www.myhome.go.kr/hws/portal/sch/selectRsdtRcritNtcDetailView.do?pblancId=21629",
      ]),
    );
  });

  it("정정으로 상세가 여러 개인데 첫 URL만 돌려주면 실패한다", async () => {
    const merged = make({
      title: "[정정공고]대전대동2 1BL 공공분양 추가 입주자모집공고",
      applicationEnd: "2027-11-30",
      sources: [
        { source: "lh", externalId: "old-pan", url: "https://apply.lh.or.kr/old", raw: {}, fetchedAt: "2026-10-12T00:00:00Z" },
        { source: "lh", externalId: "new-pan", url: "https://apply.lh.or.kr/new", raw: {}, fetchedAt: "2026-10-12T00:00:00Z" },
      ],
    });
    await repo.upsertMany([merged]);
    const targets = await repo.listLhStatusTargets!(TODAY);
    expect(targets).toHaveLength(1);
    expect(targets[0]!.urls.sort()).toEqual(["https://apply.lh.or.kr/new", "https://apply.lh.or.kr/old"]);
  });

  it("합쳐진 상시 게시판 공고를 이전 외부 ID 가 빠졌다고 닫으면 실패한다", async () => {
    const merged = make({
      title: "연천BIX 경기행복주택 기업체 기숙사 추가모집 공고",
      organization: "경기주택도시공사",
      applicationStart: "2026-09-01",
      applicationEnd: null,
      sources: [
        { source: "gh", externalId: "65116", url: "https://www.gh.or.kr/old", raw: {}, fetchedAt: "2026-10-12T00:00:00Z" },
        { source: "gh", externalId: "sr7150-811", url: "https://apply.gh.or.kr/811", raw: {}, fetchedAt: "2026-10-12T00:00:00Z" },
      ],
    });
    await repo.upsertMany([merged]);
    expect(await repo.closeUndatedMissing!("gh", ["sr7150-811"], TODAY)).toBe(0);
    expect((await repo.findById(merged.id))!.applicationEnd).toBeNull();
  });

  it("정정으로 합쳐진 공고를 이전 PAN 이 빠졌다고 닫으면 실패한다", async () => {
    const merged = make({
      title: "[정정공고]대전대동2 1BL 공공분양 추가 입주자모집공고",
      applicationStart: null,
      applicationEnd: "2027-11-30",
      sources: [
        { source: "lh", externalId: "old-pan", url: null, raw: { PAN_SS: "공고중" }, fetchedAt: "2026-10-12T00:00:00Z" },
        { source: "lh", externalId: "new-pan", url: null, raw: { PAN_SS: "공고중" }, fetchedAt: "2026-10-12T00:00:00Z" },
      ],
    });
    await repo.upsertMany([merged]);
    expect(await repo.closeSupersededMissing!("lh", ["new-pan"], TODAY)).toBe(0);
    expect((await repo.findById(merged.id))!.applicationEnd).toBe("2027-11-30");
  });

  it("같은 제목의 새 LH 공고가 없으면 빠진 이전 공고를 닫지 않는다", async () => {
    const open = make({
      title: "삼척도계 국민임대 상시모집",
      applicationEnd: "2027-01-29",
      sources: [{ source: "lh", externalId: "keep-open", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
    });
    await repo.upsertMany([open]);
    expect(await repo.closeSupersededMissing!("lh", ["other-id"], TODAY)).toBe(0);
    expect((await repo.findById(open.id))!.applicationEnd).toBe("2027-01-29");
  });

  it("수집에서 빠진 날짜 없는 게시판 공고가 없으면 닫지 않는다", async () => {
    const kept = make({
      title: "청년안심주택 모집",
      organization: "서울주택도시공사",
      applicationStart: null,
      applicationEnd: null,
      sources: [{ source: "sh", externalId: "keep-1", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
    });
    await repo.upsertMany([kept]);
    expect(await repo.closeUndatedMissing!("sh", ["keep-1"], TODAY)).toBe(0);
    expect((await repo.findById(kept.id))!.applicationEnd).toBeNull();
  });

  it("수집에서 빠진 날짜 없는 게시판 공고는 어제 마감으로 닫는다", async () => {
    const stale = make({
      title: "한지붕 입주자 모집 공고",
      organization: "서울주택도시공사",
      applicationStart: null,
      applicationEnd: null,
      sources: [{ source: "sh", externalId: "old-1", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
    });
    await repo.upsertMany([stale]);
    expect(await repo.closeUndatedMissing!("sh", ["keep-1"], TODAY)).toBe(1);
    expect((await repo.findById(stale.id))!.applicationEnd).toBe("2026-10-11");
  });

  it("날짜가 있는 빠진 공고는 마감일을 바꾸지 않는다", async () => {
    const dated = make({
      title: "동작구 청년 매입임대 모집",
      organization: "서울주택도시공사",
      applicationStart: "2026-10-01",
      applicationEnd: "2026-10-20",
      sources: [{ source: "sh", externalId: "dated-1", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
    });
    await repo.upsertMany([dated]);
    expect(await repo.closeUndatedMissing!("sh", ["keep-1"], TODAY)).toBe(0);
    expect((await repo.findById(dated.id))!.applicationEnd).toBe("2026-10-20");
  });

  it("다른 소스의 날짜 없는 공고는 닫지 않는다", async () => {
    const ih = make({
      title: "iH 청년 매입임대 모집",
      organization: "인천도시공사",
      applicationStart: null,
      applicationEnd: null,
      sources: [{ source: "ih", externalId: "ih-1", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
    });
    await repo.upsertMany([ih]);
    expect(await repo.closeUndatedMissing!("sh", [], TODAY)).toBe(0);
    expect((await repo.findById(ih.id))!.applicationEnd).toBeNull();
  });

  it("없는 id 의 당첨자발표일을 고쳐도 다른 공고가 바뀌면 실패한다", async () => {
    const kept = make({ title: "남을 공고", winnerAnnouncementDate: "2026-01-30" });
    await repo.upsertMany([kept]);
    await repo.applyOfficialWinnerDate!("missing-id", "2026-02-02");
    expect((await repo.findById(kept.id))!.winnerAnnouncementDate).toBe("2026-01-30");
  });

  it("findByIds 는 없는 id 를 건너뛴다", async () => {
    const n = make();
    await repo.upsertMany([n]);
    const loaded = await repo.findByIds(["missing", n.id]);
    expect(loaded.map((item) => item.id)).toEqual([n.id]);
  });

  it("공식 당첨자발표일을 저장한다", async () => {
    const stale = make({
      title: "울산광역시 국민임대주택 예비입주자 정례모집 공고(2025.09.15.)",
      winnerAnnouncementDate: "2026-01-30",
    });
    await repo.upsertMany([stale]);
    await repo.applyOfficialWinnerDate!(stale.id, "2026-02-02");
    expect((await repo.findById(stale.id))!.winnerAnnouncementDate).toBe("2026-02-02");
  });

  it("저장 후 그대로 복원된다", async () => {
    const n = make();
    const r = await repo.upsertMany([n]);
    expect(r).toEqual({ inserted: 1, updated: 0 });
    const loaded = await repo.findById(n.id);
    expect(loaded).toMatchObject({
      id: n.id,
      title: n.title,
      supplyType: "happy_housing",
      housingTypes: ["apartment"],
      regions: [{ sido: "서울", sigungu: "강남구" }],
    });
    expect(loaded!.complexes[0]!.units[0]).toMatchObject({ name: "26A", deposit: 50_000_000 });
    expect(loaded!.sources[0]).toMatchObject({ source: "lh", externalId: "ext-1", raw: { a: 1 } });
  });

  it("같은 id 를 다시 저장하면 갱신하고 자식 데이터를 교체한다", async () => {
    const n = make();
    await repo.upsertMany([n]);
    const r = await repo.upsertMany([{ ...n, title: "변경", complexes: [] }]);
    expect(r).toEqual({ inserted: 0, updated: 1 });
    const loaded = await repo.findById(n.id);
    expect(loaded!.title).toBe("변경");
    expect(loaded!.complexes).toHaveLength(0);
  });

  it("마감이 포함된 정렬에서 접수중·예정이 마감보다 뒤에 오면 실패한다", async () => {
    await repo.upsertMany([
      make({ title: "마감-오래됨", applicationStart: "2026-01-01", applicationEnd: "2026-03-06" }),
      make({ title: "접수중", applicationStart: "2026-10-01", applicationEnd: "2026-10-20" }),
      make({ title: "예정", applicationStart: "2026-11-01", applicationEnd: "2026-11-10" }),
    ]);
    const { items } = await repo.search({
      today: TODAY,
      sort: "deadline",
      statuses: ["upcoming", "open", "closed"],
    });
    expect(items.map((i) => i.title)).toEqual(["접수중", "예정", "마감-오래됨"]);
  });

  it("저장된 공고일이 마감보다 늦으면 그대로 돌려주면 실패한다", async () => {
    const n = make({ title: "공고일늦음", announcementDate: "2026-02-19", applicationStart: "2026-01-01", applicationEnd: "2026-03-06" });
    await repo.upsertMany([n]);
    conn.raw.prepare("UPDATE notices SET announcement_date = ? WHERE id = ?").run("2026-10-23", n.id);
    expect((await repo.findById(n.id))?.announcementDate).toBeNull();
  });

  it("저장된 뒤바뀐 접수기간을 마감으로만 검색하면 실패한다", async () => {
    const n = make({ title: "기간뒤집힘", applicationStart: "2026-10-01", applicationEnd: "2026-10-20" });
    await repo.upsertMany([n]);
    conn.raw
      .prepare("UPDATE notices SET application_start = ?, application_end = ? WHERE id = ?")
      .run("2026-11-30", "2025-12-04", n.id);
    const loaded = await repo.findById(n.id);
    expect(loaded?.applicationStart).toBe("2025-12-04");
    expect(loaded?.applicationEnd).toBe("2026-11-30");
    const open = await repo.search({ today: TODAY, sort: "deadline", statuses: ["open"] });
    expect(open.items.map((i) => i.title)).toContain("기간뒤집힘");
    const closed = await repo.search({ today: TODAY, sort: "deadline", statuses: ["closed"] });
    expect(closed.items.map((i) => i.title)).not.toContain("기간뒤집힘");
  });

  it("기본 검색은 접수중+접수예정만, 마감 임박순", async () => {
    await repo.upsertMany([
      make({ title: "마감", applicationStart: "2026-09-01", applicationEnd: "2026-09-30" }),
      make({ title: "예정", applicationStart: "2026-11-01", applicationEnd: "2026-11-10" }),
      make({ title: "접수중-늦음", applicationEnd: "2026-10-30" }),
      make({ title: "접수중-빠름", applicationEnd: "2026-10-15" }),
      make({ title: "상시", applicationStart: null, applicationEnd: null }),
    ]);
    const { items, total } = await repo.search({ today: TODAY, sort: "deadline" });
    expect(total).toBe(4);
    expect(items.map((i) => i.title)).toEqual(["접수중-빠름", "접수중-늦음", "예정", "상시"]);

    const closed = await repo.search({ today: TODAY, sort: "deadline", statuses: ["closed"] });
    expect(closed.items.map((i) => i.title)).toEqual(["마감"]);
  });

  it("지역/공급유형/주택유형/금액/면적/키워드 조합 필터", async () => {
    await repo.upsertMany([
      make({ title: "서울 행복 아파트" }),
      make({
        title: "부산 국민 오피스텔",
        supplyType: "national_rental",
        housingTypes: ["officetel"],
        regions: [{ sido: "부산", sigungu: "해운대구" }],
        complexes: [
          complex({
            name: "해운대단지",
            region: { sido: "부산", sigungu: "해운대구" },
            housingType: "officetel",
            units: [{ name: "40", exclusiveAreaM2: 40, households: 5, deposit: 120_000_000, monthlyRent: 300_000 }],
          }),
        ],
      }),
      make({ title: "경기 가격미상", regions: [{ sido: "경기", sigungu: null }], complexes: [] }),
    ]);

    const q = (extra: object) => repo.search({ today: TODAY, sort: "deadline", ...extra });

    expect((await q({ sidos: ["서울"] })).items.map((i) => i.title)).toEqual(["서울 행복 아파트"]);
    expect((await q({ sidos: ["서울", "부산"] })).total).toBe(2);
    expect((await q({ sidos: ["서울"], sigungu: "송파구" })).total).toBe(0);
    expect((await q({ sidos: ["경기"], sigungu: "수원시" })).total).toBe(1); // 시군구 미상은 포함
    expect((await q({ supplyTypes: ["national_rental"] })).items[0]!.title).toBe("부산 국민 오피스텔");
    expect((await q({ housingTypes: ["officetel"] })).total).toBe(1);
    // 보증금 1억 이하: 서울(5천만) + 가격미상(경기) 포함, 부산(1.2억) 제외
    expect((await q({ maxDeposit: 100_000_000 })).items.map((i) => i.title).sort()).toEqual(["경기 가격미상", "서울 행복 아파트"]);
    expect((await q({ maxMonthlyRent: 200_000 })).total).toBe(2);
    // 면적 35~50㎡: 부산(40) + 면적 미상 경기
    expect((await q({ minAreaM2: 35, maxAreaM2: 50 })).items.map((i) => i.title).sort()).toEqual(["경기 가격미상", "부산 국민 오피스텔"]);
    expect((await q({ keyword: "해운대" })).items.map((i) => i.title)).toEqual(["부산 국민 오피스텔"]);
    expect((await q({ keyword: "100%" })).total).toBe(0); // LIKE 와일드카드 이스케이프
  });

  it("페이징", async () => {
    await repo.upsertMany(Array.from({ length: 5 }, (_, i) => make({ applicationEnd: `2026-10-${20 + i}` })));
    const p1 = await repo.search({ today: TODAY, sort: "deadline", limit: 2, offset: 0 });
    const p3 = await repo.search({ today: TODAY, sort: "deadline", limit: 2, offset: 4 });
    expect(p1.total).toBe(5);
    expect(p1.items).toHaveLength(2);
    expect(p3.items).toHaveLength(1);
  });

  it("findExistingFor 는 병합키 또는 소스 외부ID로 찾는다", async () => {
    const n = make();
    await repo.upsertMany([n]);
    const byKey = await repo.findExistingFor([{ ...make(), mergeKey: n.mergeKey, sources: [] }]);
    expect(byKey.map((x) => x.id)).toEqual([n.id]);
    const bySource = await repo.findExistingFor([{ ...make(), mergeKey: "zzz", sources: n.sources }]);
    expect(bySource.map((x) => x.id)).toEqual([n.id]);
    expect(await repo.findExistingFor([{ ...make(), mergeKey: "none" }])).toEqual([]);
  });

  it("findExistingFor 는 같은 블록·마감의 LH·청약홈 공고를 찾는다", async () => {
    const lh = make({
      title: "시흥거모 A-10블록 공공분양주택 입주자모집공고",
      organization: "한국토지주택공사",
      supplyType: "public_sale",
      applicationStart: null,
      applicationEnd: "2027-01-05",
    });
    await repo.upsertMany([lh]);
    const applyhome = make({
      title: "시흥거모지구 A-10블록 공공분양주택(본청약)",
      organization: "한국토지주택공사 경기남부지역본부",
      supplyType: "public_sale",
      applicationStart: "2026-12-21",
      applicationEnd: "2027-01-05",
      sources: [{ source: "applyhome", externalId: "apt:a10", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
    });
    expect((await repo.findExistingFor([applyhome])).map((x) => x.id)).toEqual([lh.id]);
  });

  it("deleteByIds 는 지정한 공고만 지운다", async () => {
    const stale = make({ title: "중복 LH" });
    const kept = make({ title: "유지 공고" });
    await repo.upsertMany([stale, kept]);
    await repo.deleteByIds!([stale.id]);
    expect(await repo.findById(stale.id)).toBeNull();
    expect(await repo.findById(kept.id)).not.toBeNull();
  });

  it("같은 제목의 새 LH 공고가 있으면 빠진 이전 공고를 어제 마감으로 닫는다", async () => {
    const oldNotice = make({
      title: "[정정공고]익산평화 공공분양주택 추가 입주자모집(5년 무이자할부)",
      applicationStart: null,
      applicationEnd: "2027-09-16",
      sources: [{ source: "lh", externalId: "old-iksan", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
    });
    const current = make({
      title: "[정정공고]익산평화 공공분양주택 추가 입주자모집(5년 무이자할부)",
      applicationStart: null,
      applicationEnd: "2026-12-07",
      sources: [{ source: "lh", externalId: "new-iksan", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
    });
    await repo.upsertMany([oldNotice, current]);
    expect(await repo.closeSupersededMissing!("lh", ["new-iksan"], TODAY)).toBe(1);
    expect((await repo.findById(oldNotice.id))!.applicationEnd).toBe("2026-10-11");
    expect((await repo.findById(current.id))!.applicationEnd).toBe("2026-12-07");
  });
});

describe("SqliteSyncRunRepository", () => {
  it("성공 뒤의 실패·미완료를 세지 않으면 실패한다", async () => {
    const conn = openSqlite(":memory:");
    runMigrations(conn.db);
    const runs = new SqliteSyncRunRepository(conn.db);
    expect(await runs.freshnessPerSource()).toEqual([]);
    const counts = { fetchedCount: 0, insertedCount: 0, updatedCount: 0 };
    await runs.finish(await runs.start("lh", "2026-10-12T00:00:00Z"), { status: "failed", finishedAt: "2026-10-12T00:01:00Z", ...counts });
    await runs.finish(await runs.start("lh", "2026-10-12T01:00:00Z"), { status: "success", finishedAt: "2026-10-12T01:01:00Z", ...counts });
    await runs.finish(await runs.start("lh", "2026-10-12T02:00:00Z"), { status: "failed", finishedAt: "2026-10-12T02:01:00Z", ...counts });
    await runs.start("lh", "2026-10-12T03:00:00Z");
    await runs.finish(await runs.start("sh", "2026-10-12T03:00:00Z"), { status: "failed", finishedAt: "2026-10-12T03:01:00Z", ...counts });
    await runs.finish(await runs.start("gh", "2026-10-12T04:00:00Z"), { status: "success", finishedAt: "2026-10-12T04:01:00Z", ...counts });

    const rows = new Map((await runs.freshnessPerSource()).map((row) => [row.source, row]));
    expect(rows.get("lh")).toEqual({ source: "lh", lastSuccessAt: "2026-10-12T01:01:00Z", lastAttemptAt: "2026-10-12T03:00:00Z", failures: 2 });
    expect(rows.get("sh")).toEqual({ source: "sh", lastSuccessAt: null, lastAttemptAt: "2026-10-12T03:01:00Z", failures: 1 });
    expect(rows.get("gh")).toMatchObject({ lastSuccessAt: "2026-10-12T04:01:00Z", failures: 0 });
  });

  it("실행 이력을 기록하고 소스별 최신을 조회한다", async () => {
    const conn = openSqlite(":memory:");
    runMigrations(conn.db);
    const runs = new SqliteSyncRunRepository(conn.db);
    const id1 = await runs.start("lh", "2026-10-12T00:00:00Z");
    await runs.finish(id1, { status: "failed", finishedAt: "2026-10-12T00:00:01Z", fetchedCount: 0, insertedCount: 0, updatedCount: 0, error: "x" });
    const id2 = await runs.start("lh", "2026-10-12T01:00:00Z");
    await runs.finish(id2, { status: "success", finishedAt: "2026-10-12T01:00:05Z", fetchedCount: 3, insertedCount: 2, updatedCount: 1 });
    await runs.start("sh", "2026-10-12T01:10:00Z");

    const latest = await runs.latestPerSource();
    expect(latest.map((r) => [r.source, r.status])).toEqual([
      ["sh", "running"],
      ["lh", "success"],
    ]);
    expect((await runs.listRecent(10)).length).toBe(3);
    expect(await runs.lastSuccessAt()).toBe("2026-10-12T01:00:05Z");
  });

  it("성공한 수집이 없으면 lastSuccessAt 은 null", async () => {
    const conn = openSqlite(":memory:");
    runMigrations(conn.db);
    const runs = new SqliteSyncRunRepository(conn.db);
    expect(await runs.lastSuccessAt()).toBeNull();
    const id = await runs.start("lh", "2026-10-12T00:00:00Z");
    await runs.finish(id, { status: "failed", finishedAt: "2026-10-12T00:00:01Z", fetchedCount: 0, insertedCount: 0, updatedCount: 0, error: "x" });
    expect(await runs.lastSuccessAt()).toBeNull();
  });
});

describe("SqliteSavedNoticeRepository", () => {
  it("회원별로 저장하고 최근 순으로 조회하며, 공고·회원 삭제 때 같이 지워진다", async () => {
    const conn = openSqlite(":memory:");
    runMigrations(conn.db);
    const notices = new SqliteNoticeRepository(conn.db);
    const saved = new SqliteSavedNoticeRepository(conn.db);
    const users = new SqliteUserStore(conn.db);
    const userId = await users.findOrCreate("google", "g1", "2026-10-12T00:00:00Z", () => "u1");
    const a = make({ title: "A" });
    const b = make({ title: "B" });
    await notices.upsertMany([a, b]);

    await saved.save(userId, a.id, "2026-10-12T01:00:00Z");
    await saved.save(userId, b.id, "2026-10-12T02:00:00Z");
    await saved.save(userId, a.id, "2026-10-12T03:00:00Z"); // 이미 있으면 시각 유지
    expect(await saved.count(userId)).toBe(2);
    expect(await saved.isSaved(userId, a.id)).toBe(true);
    expect((await saved.list(userId)).map((r) => r.noticeId)).toEqual([b.id, a.id]);
    expect((await saved.list(userId))[1]!.savedAt).toBe("2026-10-12T01:00:00Z");

    await saved.remove(userId, a.id);
    expect(await saved.isSaved(userId, a.id)).toBe(false);
    expect(await saved.count(userId)).toBe(1);

    await notices.upsertMany([{ ...b, title: "B2", complexes: [] }]); // 공고는 남고
    expect(await saved.isSaved(userId, b.id)).toBe(true);
    await conn.raw.prepare("delete from notices where id = ?").run(b.id);
    expect(await saved.count(userId)).toBe(0);

    const other = await users.findOrCreate("kakao", "k1", "t", () => "u2");
    const c = make({ title: "C" });
    await notices.upsertMany([c]);
    await saved.save(other, c.id, "2026-10-12T04:00:00Z");
    await users.delete(other);
    expect(await saved.count(other)).toBe(0);
  });
});
