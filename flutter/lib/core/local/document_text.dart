import 'hwp_text.dart';
import 'pdf_text.dart';

/// 공고 첨부(PDF·HWP·HWPX)에서 본문 글자를 꺼낸다. 알 수 없는 형식이면 null.
String? extractDocumentText(List<int> bytes, {String? filename}) {
  if (bytes.length < 8) return null;
  if (bytes[0] == 0x25 && bytes[1] == 0x50 && bytes[2] == 0x44 && bytes[3] == 0x46) {
    return extractPdfText(bytes);
  }
  if (bytes[0] == 0xD0 && bytes[1] == 0xCF && bytes[2] == 0x11 && bytes[3] == 0xE0) {
    return extractHwpText(bytes);
  }
  if (bytes[0] == 0x50 && bytes[1] == 0x4B) {
    return extractHwpText(bytes);
  }
  final lower = (filename ?? '').replaceFirst(RegExp(r'\s*\([\d,]+\s*[Bb]ytes?\)\s*$'), '').trim().toLowerCase();
  if (lower.endsWith('.pdf')) return extractPdfText(bytes);
  if (lower.endsWith('.hwp') || lower.endsWith('.hwpx')) return extractHwpText(bytes);
  return null;
}
