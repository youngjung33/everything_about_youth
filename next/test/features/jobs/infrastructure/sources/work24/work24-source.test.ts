import { describe, expect, it } from "vitest";
import { Work24Source } from "@/features/jobs/infrastructure/sources/work24/work24-source";

const fetchedAt = "2026-12-03T00:00:00.000Z";

describe("Work24Source", () => {
  it("JOBS_WORK24_API_KEY 가 없으면 사용 불가다", () => {
    expect(new Work24Source({}).checkAvailability().available).toBe(false);
  });

  it("빈 응답은 거절한다", async () => {
    const source = new Work24Source({ apiKey: "k", getText: async () => "   ", delayMs: 0 });
    await expect(source.fetchPostings({ fetchedAt })).rejects.toThrow(/빈 응답/);
  });

  it("인증 오류 문구만 오면 거절한다", async () => {
    const source = new Work24Source({
      apiKey: "k",
      delayMs: 0,
      getText: async () => `<?xml version="1.0"?><wantedRoot><message>인증키가 유효하지 않습니다.</message></wantedRoot>`,
    });
    await expect(source.fetchPostings({ fetchedAt })).rejects.toThrow(/인증키/);
  });

  it("제목이나 공고번호가 없는 건은 버린다", async () => {
    const source = new Work24Source({
      apiKey: "k",
      delayMs: 0,
      getText: async () => `<?xml version="1.0"?><wantedRoot><total>1</total><wanted><company>회사</company></wanted></wantedRoot>`,
    });
    const drafts = await source.fetchPostings({ fetchedAt });
    expect(drafts).toEqual([]);
  });

  it("수집이 취소되면 거절한다", async () => {
    const controller = new AbortController();
    controller.abort();
    const source = new Work24Source({
      apiKey: "k",
      delayMs: 0,
      getText: async () => {
        throw new Error("호출되면 안 된다");
      },
    });
    await expect(source.fetchPostings({ fetchedAt, signal: controller.signal })).rejects.toThrow(/취소|abort/i);
  });

  it("상세 호출이 실패하면 목록 요약을 유지한다", async () => {
    const source = new Work24Source({
      apiKey: "k",
      delayMs: 0,
      getText: async (url) => {
        const params = new URL(url).searchParams;
        if (params.get("callTp") === "D") throw new Error("상세 실패");
        if (params.get("keyword")) return `<?xml version="1.0"?><wantedRoot><total>0</total></wantedRoot>`;
        return `<?xml version="1.0"?><wantedRoot><total>1</total><wanted>
          <wantedAuthNo>K123</wantedAuthNo>
          <title>신입 채용</title>
          <career>신입</career>
        </wanted></wantedRoot>`;
      },
    });
    const drafts = await source.fetchPostings({ fetchedAt });
    expect(drafts).toHaveLength(1);
    expect(drafts[0]?.summary).toBe("신입");
  });

  it("청년·공공 조회가 거절되면 신입 결과만 남긴다", async () => {
    const source = new Work24Source({
      apiKey: "k",
      delayMs: 0,
      getText: async (url) => {
        const params = new URL(url).searchParams;
        if (params.get("callTp") === "D") return `<?xml version="1.0"?><wantedRoot></wantedRoot>`;
        if (params.get("keyword")) {
          return `<?xml version="1.0"?><wantedRoot><message>인증키가 유효하지 않습니다.</message></wantedRoot>`;
        }
        return `<?xml version="1.0"?><wantedRoot><total>1</total><wanted>
          <wantedAuthNo>N1</wantedAuthNo>
          <title>신입 개발</title>
        </wanted></wantedRoot>`;
      },
    });
    const drafts = await source.fetchPostings({ fetchedAt });
    expect(drafts.map((draft) => draft.sources[0]?.externalId)).toEqual(["N1"]);
  });

  it("신입 채용 한 건을 초안으로 연다", async () => {
    const source = new Work24Source({
      apiKey: "k",
      delayMs: 0,
      getText: async (url) => {
        const params = new URL(url).searchParams;
        if (params.get("callTp") === "D" || params.get("keyword")) {
          return `<?xml version="1.0"?><wantedRoot><total>0</total></wantedRoot>`;
        }
        expect(params.get("career")).toBe("N");
        return `<?xml version="1.0"?><wantedRoot><total>1</total><wanted>
          <wantedAuthNo>K123</wantedAuthNo>
          <company>한국고용정보원</company>
          <title>청년 인턴 채용</title>
          <region>서울 중구</region>
          <career>신입</career>
          <minEdubg>대졸</minEdubg>
          <salTpNm>연봉</salTpNm>
          <sal>3000만원</sal>
          <regDt>20261201</regDt>
          <closeDt>20261231</closeDt>
          <wantedInfoUrl>https://www.work24.go.kr/job/K123</wantedInfoUrl>
        </wanted></wantedRoot>`;
      },
    });
    const drafts = await source.fetchPostings({ fetchedAt });
    expect(drafts).toHaveLength(1);
    expect(drafts[0]?.title).toBe("청년 인턴 채용");
    expect(drafts[0]?.sources[0]?.source).toBe("work24");
    expect(drafts[0]?.sources[0]?.externalId).toBe("K123");
    expect(drafts[0]?.applicationEnd).toBe("2026-12-31");
    expect(drafts[0]?.regions[0]?.sido).toBe("서울");
    expect(drafts[0]?.hireTypeId).toBe("intern");
  });

  it("신입 목록과 청년·공공 키워드를 합치고 상세 본문을 붙인다", async () => {
    const source = new Work24Source({
      apiKey: "k",
      delayMs: 0,
      getText: async (url) => {
        const params = new URL(url).searchParams;
        if (params.get("callTp") === "D") {
          expect(params.get("infoSvc")).toBe("VALIDATION");
          if (params.get("wantedAuthNo") === "P1") {
            return `<?xml version="1.0"?><wantedRoot><wanted><jobCont><p>공공기관&nbsp;청년인턴 직무</p></jobCont></wanted></wantedRoot>`;
          }
          return `<?xml version="1.0"?><wantedRoot></wantedRoot>`;
        }
        if (params.get("keyword")) {
          expect(params.get("keyword")).toContain("청년");
          expect(params.get("career")).toBeNull();
          return `<?xml version="1.0"?><wantedRoot><total>1</total><wanted>
            <wantedAuthNo>P1</wantedAuthNo>
            <coNm>한국공기업</coNm>
            <empWantedTitle>공공 청년 인턴</empWantedTitle>
            <workRegion>부산 해운대구</workRegion>
          </wanted></wantedRoot>`;
        }
        return `<?xml version="1.0"?><wantedRoot><total>1</total><wanted>
          <wantedAuthNo>N1</wantedAuthNo>
          <title>신입 개발</title>
          <career>신입</career>
        </wanted></wantedRoot>`;
      },
    });
    const drafts = await source.fetchPostings({ fetchedAt });
    expect(drafts.map((draft) => draft.sources[0]?.externalId)).toEqual(["N1", "P1"]);
    expect(drafts[1]?.organization).toBe("한국공기업");
    expect(drafts[1]?.regions[0]?.sido).toBe("부산");
    expect(drafts[1]?.summary).toContain("공공기관 청년인턴 직무");
  });
});
