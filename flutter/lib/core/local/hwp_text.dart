import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'ole_reader.dart';

/// HWP·HWPX 공개 첨부에서 본문 글자를 꺼낸다. 실패하면 null.
String? extractHwpText(List<int> bytes) {
  if (bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B) {
    return _hwpxText(bytes);
  }
  final ole = OleReader.parse(bytes);
  if (ole == null) return null;
  final header = ole.stream('FileHeader');
  if (header == null || header.length < 40) return null;
  final signature = ascii.decode(header.sublist(0, 32), allowInvalid: true);
  if (!signature.startsWith('HWP Document File')) return null;
  final flags = header[36] | (header[37] << 8) | (header[38] << 16) | (header[39] << 24);
  if ((flags & 0x02) != 0) return null;
  final compressed = (flags & 0x01) != 0;

  final texts = <String>[];
  for (var i = 0; i < 32; i++) {
    final section = ole.stream('BodyText/Section$i') ?? ole.stream('Section$i');
    if (section == null) {
      if (i == 0) continue;
      break;
    }
    final raw = compressed ? _inflateRaw(section) : section;
    if (raw == null) continue;
    final text = _sectionText(raw);
    if (text.isNotEmpty) texts.add(text);
  }
  if (texts.isEmpty) {
    final preview = ole.stream('PrvText');
    if (preview != null && preview.length >= 2) {
      texts.add(_utf16(preview));
    }
  }
  final joined = texts.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return joined.isEmpty ? null : joined;
}

String? _hwpxText(List<int> bytes) {
  try {
    final archive = ZipDecoder().decodeBytes(bytes);
    final preview = archive.findFile('Preview/PrvText.txt');
    if (preview != null) {
      final text = utf8.decode(preview.content, allowMalformed: true).trim();
      if (text.isNotEmpty) return text.replaceAll(RegExp(r'\s+'), ' ');
    }
    final parts = <String>[];
    for (final file in archive.files) {
      final name = file.name.replaceAll('\\', '/');
      if (!name.contains('section') || !name.endsWith('.xml')) continue;
      final xml = utf8.decode(file.content, allowMalformed: true);
      parts.add(xml.replaceAll(RegExp(r'<[^>]+>'), ' '));
    }
    final joined = parts.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return joined.isEmpty ? null : joined;
  } on Object {
    return null;
  }
}

Uint8List? _inflateRaw(List<int> bytes) {
  try {
    return const ZLibDecoder().decodeBytes(bytes, raw: true);
  } on Object {
    try {
      return const ZLibDecoder().decodeBytes(bytes);
    } on Object {
      return null;
    }
  }
}

String _sectionText(Uint8List data) {
  final out = StringBuffer();
  var offset = 0;
  while (offset + 4 <= data.length) {
    final header = data[offset] | (data[offset + 1] << 8) | (data[offset + 2] << 16) | (data[offset + 3] << 24);
    offset += 4;
    final tag = header & 0x3FF;
    var size = (header >> 20) & 0xFFF;
    if (size == 0xFFF) {
      if (offset + 4 > data.length) break;
      size = data[offset] | (data[offset + 1] << 8) | (data[offset + 2] << 16) | (data[offset + 3] << 24);
      offset += 4;
    }
    if (size < 0 || offset + size > data.length) break;
    if (tag == 67) {
      out.write(_paraText(data.sublist(offset, offset + size)));
      out.write(' ');
    }
    offset += size;
  }
  return out.toString();
}

String _paraText(Uint8List data) {
  final codes = <int>[];
  var i = 0;
  while (i + 1 < data.length) {
    final unit = data[i] | (data[i + 1] << 8);
    i += 2;
    if (unit >= 32) {
      codes.add(unit);
      continue;
    }
    if (unit == 9 || unit == 10 || unit == 13) {
      codes.add(32);
      continue;
    }
    // 글자 모양·표 등 확장 제어는 8 WCHAR 를 차지한다.
    i += 14;
  }
  return String.fromCharCodes(codes);
}

String _utf16(Uint8List data) {
  final codes = <int>[];
  for (var i = 0; i + 1 < data.length; i += 2) {
    final unit = data[i] | (data[i + 1] << 8);
    if (unit == 0) continue;
    codes.add(unit >= 32 || unit == 9 || unit == 10 || unit == 13 ? unit : 32);
  }
  return String.fromCharCodes(codes);
}
