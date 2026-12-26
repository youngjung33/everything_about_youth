import { apiHandler, respond } from "@/common/presentation/api/respond";
import { getHousingContainer } from "@/features/housing/housing-container";
import { handleListNotices } from "@/features/housing/presentation/api/handlers";
import { assertHousingEnabled } from "../guard";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";
/** SQLite 등 네이티브 모듈을 쓰므로 Node.js 런타임. */
export const runtime = "nodejs";

/** 공고 목록 (앱용 JSON). 웹은 `page` 만 쓰고, API 는 필터와 `pageSize` 를 받는다. 상태 생략 시 접수중+접수예정. */
export const GET = apiHandler(async (request) => {
  await assertHousingEnabled();
  const housing = getHousingContainer();
  housing.keepFresh.kick();
  return respond(await handleListNotices(new URL(request.url).searchParams, housing));
});


