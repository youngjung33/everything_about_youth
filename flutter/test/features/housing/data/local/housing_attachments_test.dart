import 'package:everything_about_youth/features/housing/data/local/housing_attachments.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('게시판 첨부', () {
    test('파일 크기 표기가 붙은 HWP가 PDF보다 뒤로 가면 실패한다', () {
      final files = parseGhAttachments(
        '<a href="https://apply.gh.or.kr/sb/sr/selectFileDown.do?fileId=pdf">모집공고.pdf (827950 Byte)</a>'
        '<a href="https://apply.gh.or.kr/sb/sr/selectFileDown.do?fileId=hwp">모집공고.hwp (1119744 Byte)</a>',
        'https://apply.gh.or.kr/sb/sr/sr7150/selectPbancDetailView.do?pbancKndCd=01&pbancNo=811',
      );
      expect(files.map((file) => file.filename).toList(), ['모집공고.hwp (1119744 Byte)', '모집공고.pdf (827950 Byte)']);
    });

    test('같은 이름 점수의 PDF가 HWP보다 앞서면 실패한다', () {
      final files = parseGhAttachments(
        '<a href="https://apply.gh.or.kr/sb/sr/selectFileDown.do?fileId=pdf">모집공고.pdf</a>'
        '<a href="https://apply.gh.or.kr/sb/sr/selectFileDown.do?fileId=hwp">모집공고.hwp</a>',
        'https://apply.gh.or.kr/sb/sr/sr7150/selectPbancDetailView.do?pbancKndCd=01&pbancNo=811',
      );
      expect(files.map((file) => file.filename).toList(), ['모집공고.hwp', '모집공고.pdf']);
    });

    test('서식 파일은 공고 첨부에서 뺀다', () {
      final files = parseIhAttachments(
        '<a href="/main/bbs/bbsMsgFileDown.do?file=1">신청서.hwp</a>'
        '<a href="/main/bbs/bbsMsgFileDown.do?file=2">입주자 모집공고.hwp</a>',
      );
      expect(files.map((file) => file.filename).toList(), ['입주자 모집공고.hwp']);
    });

    test('SH downList 공고 PDF를 읽는다', () {
      final files = parseShAttachments(
        '<script>initParam.downList = [{"brdId":"GS0401","seq":"314674","fileSeq":"1","oriFileNm":"모집공고.pdf","fileTp":"A"}];</script>',
      );
      expect(files, hasLength(1));
      expect(files.first.filename, '모집공고.pdf');
      expect(files.first.url, contains('fileSeq=1'));
    });
  });
}
