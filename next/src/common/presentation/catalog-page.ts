/** 목록 `?page=` 값. 1 이상 1000 이하 정수가 아니면 1. */
export function catalogPage(raw: string | string[] | undefined): number {
  const value = Array.isArray(raw) ? raw[0] : raw;
  if (value == null || !/^[1-9]\d*$/.test(value)) return 1;
  const page = Number(value);
  if (page > 1000) return 1;
  return page;
}
