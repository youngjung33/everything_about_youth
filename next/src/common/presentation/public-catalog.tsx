import Link from "next/link";
import type { ReactNode } from "react";
import { catalogPage } from "./catalog-page";
import { stripMarkdown } from "./format";
import { CATALOG_SITE_FOOTER, MISSING_SUMMARY_BODY } from "./service-copy";

export { catalogPage };

function CatalogSiteFooter() {
  return <footer className="site-footer">{CATALOG_SITE_FOOTER}</footer>;
}

/** 없는 상세 id 의 404. 섹션마다 not-found.tsx 가 이 화면을 쓴다. */
export function PublicCatalogNotFound(props: { message: string; listHref: string }) {
  return (
    <>
      <div className="empty">
        <p>{props.message}</p>
        <Link href={props.listHref}>목록으로 돌아가기</Link>
      </div>
      <CatalogSiteFooter />
    </>
  );
}

/** 꺼진 섹션 안내. */
export function PublicCatalogDisabled(props: { title: string }) {
  return (
    <>
      <div className="empty">
        <h1>{props.title}</h1>
        <p>이 섹션은 지금 꺼져 있습니다.</p>
      </div>
      <CatalogSiteFooter />
    </>
  );
}

/** 공개 목록 카드. */
export interface CatalogListItem {
  href: string; // 상세 경로
  title: string; // 카드 제목
  organization: string; // 운영·주관 기관
  badge: string; // 상태·유형
  meta: string; // 지역·기간
  summary: string | null; // 카드 본문 요약. 없으면 안내 문구로 대체
}

/** 다섯 섹션이 같이 쓰는 공개 목록. */
export function PublicCatalogList(props: {
  heading: string; // 목록 제목
  total: number; // 전체 건수
  page: number; // 현재 페이지
  totalPages: number; // 전체 페이지 수
  basePath: string; // 목록 경로
  emptyCommand: string; // 비었을 때 실행할 npm 명령
  items: CatalogListItem[]; // 현재 페이지에 그릴 카드
}) {
  return (
    <>
      <section className="results">
        <div className="results-head">
          <h1>
            {props.heading} <span className="count">{props.total.toLocaleString("ko-KR")}건</span>
          </h1>
        </div>
        {props.total === 0 ? (
          <div className="empty">
            <p>아직 수집된 항목이 없습니다.</p>
            <p>
              터미널에서 <code>{props.emptyCommand}</code> 를 실행하세요.
            </p>
          </div>
        ) : props.items.length === 0 ? (
          <div className="empty">
            <p>이 페이지에는 항목이 없습니다.</p>
            <p>
              <Link href={props.basePath}>첫 페이지로</Link>
            </p>
          </div>
        ) : (
          <div className="cards">
            {props.items.map((item) => (
              <article key={item.href} className="card">
                <div className="card-head">
                  <span className="badge">{item.badge}</span>
                </div>
                <h2 className="card-title">
                  <Link href={item.href}>{item.title}</Link>
                </h2>
                <p className="hint">
                  {item.organization} · {item.meta}
                </p>
                <p>{item.summary?.trim() ? stripMarkdown(item.summary) : MISSING_SUMMARY_BODY}</p>
              </article>
            ))}
          </div>
        )}
        {props.totalPages > 1 && (
          <p className="hint">
            {props.page > 1 && (
              <>
                <Link href={props.page === 2 ? props.basePath : `${props.basePath}?page=${props.page - 1}`}>이전</Link>
                {" · "}
              </>
            )}
            {props.page} / {props.totalPages}
            {props.page < props.totalPages && (
              <>
                {" · "}
                <Link href={`${props.basePath}?page=${props.page + 1}`}>다음</Link>
              </>
            )}
          </p>
        )}
      </section>
      <CatalogSiteFooter />
    </>
  );
}

/** 공개 상세. */
export function PublicCatalogDetail(props: {
  listHref: string; // 목록 경로
  title: string; // 공고·안내 제목
  badges: string[]; // 상태·유형
  summary: string | null; // 상세 요약. 없으면 안내 문구로 대체
  facts: { label: string; value: string }[]; // 개요 표 행
  url: string | null; // 기관 안내 주소
  footer: string; // 하단 면책 문구
  children?: ReactNode; // 체크리스트 등
}) {
  return (
    <>
      <article className="detail">
        <p>
          <Link href={props.listHref}>← 목록으로</Link>
        </p>
        <div className="card-head">
          {props.badges.map((badge) => (
            <span key={badge} className="badge">
              {badge}
            </span>
          ))}
        </div>
        <h1>{props.title}</h1>
        <p className="collected-body">{props.summary?.trim() ? stripMarkdown(props.summary) : MISSING_SUMMARY_BODY}</p>
        <section className="panel">
          <h2>개요</h2>
          <dl className="meta wide">
            {props.facts.map((fact) => (
              <div key={fact.label}>
                <dt>{fact.label}</dt>
                <dd>{fact.value}</dd>
              </div>
            ))}
          </dl>
        </section>
        {props.children}
        {props.url && (
          <p>
            <a href={props.url} target="_blank" rel="noreferrer">
              기관 공식 안내
            </a>
          </p>
        )}
        <p className="hint">{props.footer}</p>
      </article>
      <CatalogSiteFooter />
    </>
  );
}
