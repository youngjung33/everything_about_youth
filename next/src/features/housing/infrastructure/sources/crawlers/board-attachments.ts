/** 게시판 상세 HTML 에서 찾은 공개 첨부. */
export interface BoardAttachment {
  url: string; // 다운로드 URL
  filename: string; // 파일 이름
}

const SKIP_NAME = /(서식|신청서|제출|동의서|위임장|각서)/;
const PREFER_NAME = /(공고|모집|입주자)/;

function attachmentName(filename: string): string {
  return filename.replace(/\s*\([\d,]+\s*bytes?\)\s*$/i, "").trim();
}

function score(filename: string): number {
  const name = attachmentName(filename);
  if (SKIP_NAME.test(name) && !PREFER_NAME.test(name)) return -1;
  let value = 0;
  if (PREFER_NAME.test(name)) value += 2;
  const lower = name.toLowerCase();
  if (lower.endsWith(".hwp") || lower.endsWith(".hwpx")) value += 2;
  else if (lower.endsWith(".pdf")) value += 1;
  return value;
}

function rank(items: BoardAttachment[]): BoardAttachment[] {
  const unique = new Map<string, BoardAttachment>();
  for (const item of items) {
    if (!unique.has(item.url)) unique.set(item.url, item);
  }
  return [...unique.values()]
    .filter((item) => score(item.filename) >= 0)
    .sort((a, b) => score(b.filename) - score(a.filename))
    .slice(0, 2);
}

/** SH `initParam.downList` 첨부를 읽는다. */
export function parseShAttachments(html: string): BoardAttachment[] {
  const match = /initParam\.downList\s*=\s*(\[[\s\S]*?\]);/.exec(html);
  if (!match) return [];
  try {
    const decoded = JSON.parse(match[1]!) as unknown;
    if (!Array.isArray(decoded)) return [];
    const items: BoardAttachment[] = [];
    for (const raw of decoded) {
      if (!raw || typeof raw !== "object") continue;
      const row = raw as Record<string, unknown>;
      const brdId = String(row.brdId ?? "");
      const seq = String(row.seq ?? "");
      const fileSeq = String(row.fileSeq ?? "");
      const fileTp = String(row.fileTp ?? "A");
      const name = String(row.oriFileNm ?? "");
      if (!brdId || !seq || !fileSeq) continue;
      items.push({
        filename: name,
        url: `https://www.i-sh.co.kr/main/com/file/innoFD.do?brdId=${brdId}&seq=${seq}&fileTp=${fileTp}&fileSeq=${fileSeq}`,
      });
    }
    return rank(items);
  } catch {
    return [];
  }
}

/** GH 청약센터 첨부 다운로드 링크를 읽는다. */
export function parseGhAttachments(html: string): BoardAttachment[] {
  const items: BoardAttachment[] = [];
  const pattern = /href=["']([^"']*selectFileDown\.do\?[^"']+)["'][^>]*>([\s\S]*?)<\/a>/gi;
  for (const match of html.matchAll(pattern)) {
    const href = (match[1] ?? "").replace(/&amp;/g, "&");
    const url = href.startsWith("http") ? href : `https://apply.gh.or.kr${href.startsWith("/") ? href : `/${href}`}`;
    const name = (match[2] ?? "").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
    items.push({ url, filename: name });
  }
  return rank(items);
}

/** iH 첨부 다운로드 링크를 읽는다. */
export function parseIhAttachments(html: string): BoardAttachment[] {
  const items: BoardAttachment[] = [];
  const pattern = /href=["']([^"']*bbsMsgFileDown\.do\?[^"']+)["'][^>]*>([\s\S]*?)<\/a>/gi;
  for (const match of html.matchAll(pattern)) {
    const href = (match[1] ?? "").replace(/&amp;/g, "&");
    const url = href.startsWith("http") ? href : `https://www.ih.co.kr${href}`;
    const name = (match[2] ?? "").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
    items.push({ url, filename: name });
  }
  return rank(items);
}
