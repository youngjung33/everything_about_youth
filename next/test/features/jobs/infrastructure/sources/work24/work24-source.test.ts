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

  it("신입 채용 한 건을 초안으로 연다", async () => {
    const source = new Work24Source({
      apiKey: "k",
      delayMs: 0,
      getText: async (url) => {
        expect(url).toContain("career=N");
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
});
