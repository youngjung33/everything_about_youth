/** 로그인 뒤 이동 경로. 같은 사이트 상대 경로만 허용한다. */
export function safeAdminNextPath(nextPath: string): string {
  const value = nextPath.trim();
  if (!value.startsWith("/")) return "/admin";
  if (value.startsWith("//") || value.startsWith("/\\")) return "/admin";
  if (value.includes("\\") || value.includes("://")) return "/admin";
  return value;
}
