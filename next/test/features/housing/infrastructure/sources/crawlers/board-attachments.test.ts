import { describe, expect, it } from "vitest";
import { parseGhAttachments, parseIhAttachments, parseShAttachments } from "@/features/housing/infrastructure/sources/crawlers/board-attachments";

describe("게시판 첨부", () => {
  it("파일 크기 표기가 붙은 HWP가 PDF보다 뒤로 가면 실패한다", () => {
    const files = parseGhAttachments(
      `<a href="https://apply.gh.or.kr/sb/sr/selectFileDown.do?fileId=pdf">모집공고.pdf (827950 Byte)</a>
       <a href="https://apply.gh.or.kr/sb/sr/selectFileDown.do?fileId=hwp">모집공고.hwp (1119744 Byte)</a>`,
    );
    expect(files.map((file) => file.filename)).toEqual(["모집공고.hwp (1119744 Byte)", "모집공고.pdf (827950 Byte)"]);
  });

  it("같은 이름 점수의 PDF가 HWP보다 앞서면 실패한다", () => {
    const files = parseGhAttachments(
      `<a href="https://apply.gh.or.kr/sb/sr/selectFileDown.do?fileId=pdf">모집공고.pdf</a>
       <a href="https://apply.gh.or.kr/sb/sr/selectFileDown.do?fileId=hwp">모집공고.hwp</a>`,
    );
    expect(files.map((file) => file.filename)).toEqual(["모집공고.hwp", "모집공고.pdf"]);
  });

  it("서식 파일은 공고 첨부에서 뺀다", () => {
    const files = parseIhAttachments(
      `<a href="/main/bbs/bbsMsgFileDown.do?file=1">신청서.hwp</a>
       <a href="/main/bbs/bbsMsgFileDown.do?file=2">입주자 모집공고.hwp</a>`,
    );
    expect(files.map((file) => file.filename)).toEqual(["입주자 모집공고.hwp"]);
  });

  it("SH downList 공고 PDF를 읽는다", () => {
    const files = parseShAttachments(
      `<script>initParam.downList = [{"brdId":"GS0401","seq":"314674","fileSeq":"1","oriFileNm":"모집공고.pdf","fileTp":"A"}];</script>`,
    );
    expect(files).toHaveLength(1);
    expect(files[0]?.filename).toBe("모집공고.pdf");
    expect(files[0]?.url).toContain("fileSeq=1");
  });
});
