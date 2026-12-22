/** LH 청약플러스 상세 HTML 에서 공식 공고상태를 읽는다. */
export function parseLhOfficialStatus(html: string): string | null {
  const text = html.replace(/<[^>]+>/g, " ");
  const match = text.match(/공고상태\s*(접수마감|당첨자발표|계약마감|공고중|접수중|정정공고중)/);
  return match?.[1] ?? null;
}

/** 공식 상세가 접수마감·발표·계약마감이면 true. 상태를 못 읽으면 false. */
export function isLhOfficiallyClosed(html: string): boolean {
  const status = parseLhOfficialStatus(html);
  return status === "접수마감" || status === "당첨자발표" || status === "계약마감";
}
