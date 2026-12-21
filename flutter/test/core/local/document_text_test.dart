import 'dart:convert';
import 'dart:typed_data';

import 'package:everything_about_youth/core/local/document_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('빈 바이트는 본문을 만들지 않는다', () {
    expect(extractDocumentText(const []), isNull);
  });

  test('PDF·HWP 가 아니면 텍스트를 비운다', () {
    expect(extractDocumentText(utf8.encode('not a document')), isNull);
  });

  test('잘린 PDF 는 텍스트를 비운다', () {
    expect(extractDocumentText(utf8.encode('%PDF-1.4\n1 0 obj\n')), isNull);
  });

  test('잘린 HWP 는 텍스트를 비운다', () {
    expect(extractDocumentText(const [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]), isNull);
  });

  test('밑줄 글꼴 이름만 있고 ToUnicode 가 없으면 한글을 만들지 않는다', () {
    expect(extractDocumentText(_cidPdf('접수기간', withCmap: false)), isNull);
  });

  test('암호화된 HWP 는 텍스트를 비운다', () {
    expect(extractDocumentText(_minimalHwp('접수기간 : 2026. 12. 01. ~ 2026. 12. 31.', encrypted: true)), isNull);
  });

  test('PDF 공고문에서 접수기간 글자를 읽는다', () {
    final text = extractDocumentText(_minimalPdf('접수기간 : 2026. 12. 01. ~ 2026. 12. 31.'));
    expect(text, contains('접수기간'));
    expect(text, contains('2026. 12. 01.'));
  });

  test('HWP 공고문에서 접수기간 글자를 읽는다', () {
    final text = extractDocumentText(_minimalHwp('접수기간 : 2026. 12. 01. ~ 2026. 12. 31.'));
    expect(text, contains('접수기간'));
    expect(text, contains('2026. 12. 31.'));
  });

  test('밑줄이 있는 CID 글꼴 PDF 에서 한글 접수기간을 읽는다', () {
    final text = extractDocumentText(_cidPdf('접수기간 : 2026. 12. 01. ~ 2026. 12. 31.'));
    expect(text, contains('접수기간'));
    expect(text, contains('2026. 12. 31.'));
  });
}

List<int> _cidPdf(String text, {bool withCmap = true}) {
  final chars = <int>[];
  for (final unit in text.codeUnits) {
    if (!chars.contains(unit)) chars.add(unit);
  }
  final cmap = StringBuffer('begincmap\n1 beginbfchar\n');
  // 실제 개수는 아래에서 다시 쓴다.
  final pairs = StringBuffer();
  for (var i = 0; i < chars.length; i++) {
    final cid = (i + 1).toRadixString(16).padLeft(4, '0').toUpperCase();
    final uni = chars[i].toRadixString(16).padLeft(4, '0').toUpperCase();
    pairs.write('<$cid> <$uni>\n');
  }
  final cmapBody = 'begincmap\n${chars.length} beginbfchar\n$pairs${chars.length} endbfchar\nendcmap\n';
  cmap.write(cmapBody);
  final hex = StringBuffer();
  for (final unit in text.codeUnits) {
    hex.write((chars.indexOf(unit) + 1).toRadixString(16).padLeft(4, '0').toUpperCase());
  }
  final stream = 'BT /C0_0 12 Tf 10 700 Td <$hex> Tj ET';
  final toUnicode = withCmap ? '/ToUnicode 6 0 R' : '';
  final objects = <String>[
    '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
    '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
    '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /C0_0 5 0 R >> >> >>\nendobj\n',
    '4 0 obj\n<< /Length ${stream.length} >>\nstream\n$stream\nendstream\nendobj\n',
    '5 0 obj\n<< /Type /Font /Subtype /Type0 /BaseFont /CIDFont /Encoding /Identity-H $toUnicode >>\nendobj\n',
    if (withCmap) '6 0 obj\n<< /Length ${cmapBody.length} >>\nstream\n$cmapBody\nendstream\nendobj\n',
  ];
  final buffer = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[0];
  for (final object in objects) {
    offsets.add(utf8.encode(buffer.toString()).length);
    buffer.write(object);
  }
  final count = objects.length;
  final xrefAt = utf8.encode(buffer.toString()).length;
  buffer.write('xref\n0 ${count + 1}\n');
  buffer.write('0000000000 65535 f \n');
  for (var i = 1; i <= count; i++) {
    buffer.write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
  }
  buffer.write('trailer\n<< /Size ${count + 1} /Root 1 0 R >>\nstartxref\n$xrefAt\n%%EOF\n');
  return utf8.encode(buffer.toString());
}

List<int> _minimalPdf(String text) {
  final hex = StringBuffer('FEFF');
  for (final unit in text.codeUnits) {
    hex.write(unit.toRadixString(16).padLeft(4, '0').toUpperCase());
  }
  final stream = 'BT /F1 12 Tf 10 700 Td <$hex> Tj ET';
  final objects = <String>[
    '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
    '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
    '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>\nendobj\n',
    '4 0 obj\n<< /Length ${stream.length} >>\nstream\n$stream\nendstream\nendobj\n',
    '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n',
  ];
  final buffer = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[0];
  for (final object in objects) {
    offsets.add(utf8.encode(buffer.toString()).length);
    buffer.write(object);
  }
  final xrefAt = utf8.encode(buffer.toString()).length;
  buffer.write('xref\n0 6\n');
  buffer.write('0000000000 65535 f \n');
  for (var i = 1; i <= 5; i++) {
    buffer.write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
  }
  buffer.write('trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n$xrefAt\n%%EOF\n');
  return utf8.encode(buffer.toString());
}

List<int> _minimalHwp(String text, {bool encrypted = false}) {
  final header = Uint8List(256);
  header.setAll(0, ascii.encode('HWP Document File'));
  header[32] = 0;
  header[33] = 0;
  header[34] = 0;
  header[35] = 5;
  if (encrypted) header[36] = 0x02;

  final payload = BytesBuilder();
  final utf16 = <int>[];
  for (final unit in text.codeUnits) {
    utf16.add(unit & 0xff);
    utf16.add(unit >> 8);
  }
  utf16.addAll(const [0x0d, 0x00]);
  final recSize = utf16.length;
  final headerWord = 67 | (recSize << 20);
  payload.addByte(headerWord & 0xff);
  payload.addByte((headerWord >> 8) & 0xff);
  payload.addByte((headerWord >> 16) & 0xff);
  payload.addByte((headerWord >> 24) & 0xff);
  payload.add(utf16);

  return _oleFile({
    'FileHeader': header,
    'BodyText/Section0': payload.takeBytes(),
  });
}

List<int> _oleFile(Map<String, List<int>> streams) {
  const sectorSize = 512;
  const minRegular = 4096;
  final padded = <String, Uint8List>{};
  for (final entry in streams.entries) {
    final bytes = Uint8List.fromList(entry.value);
    final raw = bytes.length < minRegular ? minRegular : bytes.length;
    final size = ((raw + sectorSize - 1) ~/ sectorSize) * sectorSize;
    final out = Uint8List(size);
    out.setAll(0, bytes);
    padded[entry.key] = out;
  }

  final names = ['FileHeader', 'BodyText', 'Section0'];
  final fat = List<int>.filled(128, 0xFFFFFFFF);
  fat[0] = 0xFFFFFFFD;
  fat[1] = 0xFFFFFFFE;

  var nextSector = 2;
  final starts = <String, int>{};
  final sizes = <String, int>{};
  final dataSectors = <Uint8List>[];

  void addStream(String key, Uint8List bytes) {
    starts[key] = nextSector;
    sizes[key] = bytes.length;
    final count = bytes.length ~/ sectorSize;
    for (var i = 0; i < count; i++) {
      final sector = nextSector + i;
      fat[sector] = i == count - 1 ? 0xFFFFFFFE : sector + 1;
      dataSectors.add(bytes.sublist(i * sectorSize, (i + 1) * sectorSize));
    }
    nextSector += count;
  }

  addStream('FileHeader', padded['FileHeader']!);
  addStream('BodyText/Section0', padded['BodyText/Section0']!);

  final header = Uint8List(sectorSize);
  header.setAll(0, const [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]);
  void u16(int offset, int value) {
    header[offset] = value & 0xff;
    header[offset + 1] = (value >> 8) & 0xff;
  }

  void u32(int offset, int value) {
    header[offset] = value & 0xff;
    header[offset + 1] = (value >> 8) & 0xff;
    header[offset + 2] = (value >> 16) & 0xff;
    header[offset + 3] = (value >> 24) & 0xff;
  }

  u16(0x1A, 0x003E);
  u16(0x1C, 0xFFFE);
  u16(0x1E, 9);
  u16(0x20, 6);
  u32(0x2C, 1);
  u32(0x30, 1);
  u32(0x38, 4096);
  u32(0x3C, 0xFFFFFFFE);
  u32(0x40, 0);
  u32(0x44, 0xFFFFFFFE);
  u32(0x48, 0);
  u32(0x4C, 0);
  for (var i = 1; i < 109; i++) {
    u32(0x4C + i * 4, 0xFFFFFFFF);
  }

  final fatSector = Uint8List(sectorSize);
  for (var i = 0; i < fat.length; i++) {
    fatSector[i * 4] = fat[i] & 0xff;
    fatSector[i * 4 + 1] = (fat[i] >> 8) & 0xff;
    fatSector[i * 4 + 2] = (fat[i] >> 16) & 0xff;
    fatSector[i * 4 + 3] = (fat[i] >> 24) & 0xff;
  }

  Uint8List dirEntry({
    required String name,
    required int type,
    required int child,
    required int left,
    required int right,
    required int start,
    required int size,
  }) {
    final entry = Uint8List(128);
    final encoded = name.codeUnits;
    for (var i = 0; i < encoded.length; i++) {
      entry[i * 2] = encoded[i] & 0xff;
      entry[i * 2 + 1] = encoded[i] >> 8;
    }
    entry[64] = (encoded.length + 1) * 2;
    entry[66] = type;
    entry[67] = 1;
    void u32(int offset, int value) {
      entry[offset] = value & 0xff;
      entry[offset + 1] = (value >> 8) & 0xff;
      entry[offset + 2] = (value >> 16) & 0xff;
      entry[offset + 3] = (value >> 24) & 0xff;
    }

    u32(68, left);
    u32(72, right);
    u32(76, child);
    u32(116, start);
    u32(120, size);
    return entry;
  }

  final directory = Uint8List(sectorSize);
  directory.setAll(0, dirEntry(name: 'Root Entry', type: 5, child: 1, left: 0xFFFFFFFF, right: 0xFFFFFFFF, start: 0xFFFFFFFE, size: 0));
  directory.setAll(128, dirEntry(name: names[0], type: 2, child: 0xFFFFFFFF, left: 0xFFFFFFFF, right: 2, start: starts['FileHeader']!, size: sizes['FileHeader']!));
  directory.setAll(256, dirEntry(name: names[1], type: 1, child: 3, left: 0xFFFFFFFF, right: 0xFFFFFFFF, start: 0xFFFFFFFE, size: 0));
  directory.setAll(384, dirEntry(name: names[2], type: 2, child: 0xFFFFFFFF, left: 0xFFFFFFFF, right: 0xFFFFFFFF, start: starts['BodyText/Section0']!, size: sizes['BodyText/Section0']!));

  return [...header, ...fatSector, ...directory, ...dataSectors.expand((s) => s)];
}
