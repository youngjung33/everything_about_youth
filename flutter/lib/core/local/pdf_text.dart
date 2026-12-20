import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// PDF 공개 첨부에서 본문 글자를 꺼낸다. 실패하면 null.
String? extractPdfText(List<int> bytes) {
  if (bytes.length < 8) return null;
  final head = ascii.decode(bytes.sublist(0, 5), allowInvalid: true);
  if (head != '%PDF-') return null;

  final objects = _parseObjects(bytes);
  final cmaps = <int, Map<int, String>>{};
  for (final object in objects.values) {
    final toUnicode = RegExp(r'/ToUnicode\s+(\d+)\s+0\s+R').firstMatch(object.dict);
    if (toUnicode == null) continue;
    final cmapStream = objects[int.parse(toUnicode.group(1)!)]?.stream;
    if (cmapStream == null) continue;
    cmaps[object.id] = _parseCmap(cmapStream);
  }

  final fontNames = <String, int>{};
  for (final object in objects.values) {
    for (final block in RegExp(r'/Font\s*<<([^>]*)>>').allMatches(object.dict)) {
      for (final font in RegExp(r'/(F\w+|TT\w+|C\w+)\s+(\d+)\s+0\s+R').allMatches(block.group(1)!)) {
        fontNames[font.group(1)!] = int.parse(font.group(2)!);
      }
    }
  }

  final parts = <String>[];
  for (final object in objects.values) {
    final stream = object.stream;
    if (stream == null || !_isContentStream(object.dict, stream)) continue;
    final text = _contentText(stream, fontNames, cmaps);
    if (text.trim().isNotEmpty) parts.add(text);
  }
  final joined = parts.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (joined.isEmpty) return _fallbackText(bytes);
  return joined;
}

class _PdfObject {
  const _PdfObject({required this.id, required this.dict, this.stream});
  final int id; // id
  final String dict; // dict
  final Uint8List? stream; // stream
}

Map<int, _PdfObject> _parseObjects(List<int> bytes) {
  final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  final latin = latin1.decode(data, allowInvalid: true);
  final objects = <int, _PdfObject>{};
  final header = RegExp(r'(\d+)\s+0\s+obj');
  for (final match in header.allMatches(latin)) {
    final id = int.parse(match.group(1)!);
    final start = match.end;
    final end = latin.indexOf('endobj', start);
    if (end < 0) continue;
    final body = latin.substring(start, end);
    final streamAt = body.indexOf('stream');
    String dict = body;
    Uint8List? stream;
    if (streamAt >= 0) {
      dict = body.substring(0, streamAt);
      var dataAt = match.end + streamAt + 6;
      if (dataAt < data.length && data[dataAt] == 13) dataAt++;
      if (dataAt < data.length && data[dataAt] == 10) dataAt++;
      final endAt = latin.indexOf('endstream', dataAt);
      if (endAt > dataAt) {
        var rawEnd = endAt;
        if (rawEnd > dataAt && data[rawEnd - 1] == 10) rawEnd--;
        if (rawEnd > dataAt && data[rawEnd - 1] == 13) rawEnd--;
        stream = data.sublist(dataAt, rawEnd.clamp(dataAt, data.length));
        if (dict.contains('/FlateDecode')) {
          stream = _inflate(stream) ?? stream;
        }
      }
    }
    objects[id] = _PdfObject(id: id, dict: dict, stream: stream);
    if (stream != null && dict.contains('/ObjStm')) {
      _readObjectStream(stream, dict, objects);
    }
  }
  return objects;
}

void _readObjectStream(Uint8List stream, String dict, Map<int, _PdfObject> objects) {
  final n = int.tryParse(RegExp(r'/N\s+(\d+)').firstMatch(dict)?.group(1) ?? '') ?? 0;
  final first = int.tryParse(RegExp(r'/First\s+(\d+)').firstMatch(dict)?.group(1) ?? '') ?? 0;
  if (n <= 0 || first <= 0 || first >= stream.length) return;
  final latin = latin1.decode(stream, allowInvalid: true);
  final header = latin.substring(0, first).trim().split(RegExp(r'\s+'));
  for (var i = 0; i < n && (i * 2 + 1) < header.length; i++) {
    final id = int.tryParse(header[i * 2]);
    final offset = int.tryParse(header[i * 2 + 1]);
    if (id == null || offset == null) continue;
    final start = first + offset;
    final nextOffset = i + 1 < n && (i * 2 + 3) < header.length ? int.tryParse(header[i * 2 + 3]) : null;
    final end = nextOffset == null ? latin.length : first + nextOffset;
    if (start < 0 || start >= latin.length) continue;
    objects.putIfAbsent(id, () => _PdfObject(id: id, dict: latin.substring(start, end.clamp(start, latin.length))));
  }
}

bool _isContentStream(String dict, Uint8List stream) {
  if (dict.contains('/ObjStm') || dict.contains('/Image') || dict.contains('/Length1')) return false;
  final text = latin1.decode(stream, allowInvalid: true);
  if (text.contains('begincmap') || text.contains('beginbfchar')) return false;
  return text.contains('BT') && (text.contains('Tj') || text.contains('TJ')) && (text.contains('Tf') || text.contains('Tm'));
}

Map<int, String> _parseCmap(Uint8List stream) {
  final cmap = <int, String>{};
  final text = latin1.decode(stream, allowInvalid: true);
  for (final block in RegExp(r'beginbfchar([\s\S]*?)endbfchar').allMatches(text)) {
    for (final pair in RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>').allMatches(block.group(1)!)) {
      cmap[int.parse(pair.group(1)!, radix: 16)] = _utf16Hex(pair.group(2)!);
    }
  }
  for (final block in RegExp(r'beginbfrange([\s\S]*?)endbfrange').allMatches(text)) {
    final body = block.group(1)!;
    for (final triple in RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>').allMatches(body)) {
      final start = int.parse(triple.group(1)!, radix: 16);
      final end = int.parse(triple.group(2)!, radix: 16);
      var dest = int.parse(triple.group(3)!, radix: 16);
      for (var code = start; code <= end && code - start < 2048; code++) {
        cmap[code] = String.fromCharCode(dest);
        dest++;
      }
    }
  }
  return cmap;
}

String _contentText(Uint8List stream, Map<String, int> fontNames, Map<int, Map<int, String>> cmaps) {
  final text = latin1.decode(stream, allowInvalid: true);
  final out = StringBuffer();
  Map<int, String> current = const {};
  final token = RegExp(r'/([A-Za-z][A-Za-z0-9]*)\s+[\d.]+\s+Tf|\((?:\\.|[^\\)])*\)|<[0-9A-Fa-f\s]+>|\[(?:[^\]]*)\]\s*TJ');
  for (final match in token.allMatches(text)) {
    final value = match.group(0)!;
    if (value.startsWith('/')) {
      final name = match.group(1)!;
      final fontId = fontNames[name];
      current = fontId == null ? const {} : (cmaps[fontId] ?? const {});
      continue;
    }
    if (value.startsWith('(')) {
      out.write(_pdfLiteral(value.substring(1, value.length - 1)));
    } else if (value.startsWith('<') && !value.startsWith('<<')) {
      out.write(_pdfHex(value.substring(1, value.length - 1), current));
    } else if (value.startsWith('[')) {
      final inner = value.substring(1, value.lastIndexOf(']'));
      for (final piece in RegExp(r'\((?:\\.|[^\\)])*\)|<[0-9A-Fa-f\s]+>').allMatches(inner)) {
        final item = piece.group(0)!;
        if (item.startsWith('(')) {
          out.write(_pdfLiteral(item.substring(1, item.length - 1)));
        } else {
          out.write(_pdfHex(item.substring(1, item.length - 1), current));
        }
      }
    }
    out.write(' ');
  }
  return out.toString();
}

String? _fallbackText(List<int> bytes) {
  final objects = _parseObjects(bytes);
  final parts = <String>[];
  for (final object in objects.values) {
    final stream = object.stream;
    if (stream == null || !_isContentStream(object.dict, stream)) continue;
    final text = latin1.decode(stream, allowInvalid: true);
    for (final match in RegExp(r'\((?:\\.|[^\\)])*\)').allMatches(text)) {
      parts.add(_pdfLiteral(match.group(0)!.substring(1, match.group(0)!.length - 1)));
    }
    for (final match in RegExp(r'<FEFF[0-9A-Fa-f]+>').allMatches(text)) {
      parts.add(_pdfHex(match.group(0)!.substring(1, match.group(0)!.length - 1), const {}));
    }
  }
  final joined = parts.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return joined.isEmpty ? null : joined;
}

Uint8List? _inflate(Uint8List bytes) {
  try {
    return const ZLibDecoder().decodeBytes(bytes);
  } on Object {
    try {
      return const ZLibDecoder().decodeBytes(bytes, raw: true);
    } on Object {
      return null;
    }
  }
}

String _pdfLiteral(String raw) {
  final codes = <int>[];
  for (var i = 0; i < raw.length; i++) {
    final c = raw.codeUnitAt(i);
    if (c != 92) {
      codes.add(c);
      continue;
    }
    if (i + 1 >= raw.length) break;
    final next = raw.codeUnitAt(++i);
    switch (next) {
      case 110:
        codes.add(10);
      case 114:
        codes.add(13);
      case 116:
        codes.add(9);
      default:
        codes.add(next);
    }
  }
  if (codes.length >= 2 && codes[0] == 0xFE && codes[1] == 0xFF) {
    return _utf16be(codes.sublist(2));
  }
  return latin1.decode(codes, allowInvalid: true);
}

String _pdfHex(String raw, Map<int, String> cmap) {
  final hex = raw.replaceAll(RegExp(r'\s+'), '');
  if (hex.isEmpty || hex.length.isOdd) return '';
  final bytes = <int>[];
  for (var i = 0; i < hex.length; i += 2) {
    bytes.add(int.parse(hex.substring(i, i + 2), radix: 16));
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _utf16be(bytes.sublist(2));
  }
  if (cmap.isNotEmpty) {
    final mapped = StringBuffer();
    final width = hex.length % 4 == 0 ? 2 : 1;
    for (var i = 0; i < bytes.length; i += width) {
      final code = width == 2 ? ((bytes[i] << 8) | bytes[i + 1]) : bytes[i];
      mapped.write(cmap[code] ?? '');
    }
    return mapped.toString();
  }
  return '';
}

String _utf16Hex(String hex) {
  final clean = hex.replaceAll(RegExp(r'\s+'), '');
  final bytes = <int>[];
  for (var i = 0; i + 1 < clean.length; i += 2) {
    bytes.add(int.parse(clean.substring(i, i + 2), radix: 16));
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _utf16be(bytes.sublist(2));
  }
  return _utf16be(bytes);
}

String _utf16be(List<int> bytes) {
  final codes = <int>[];
  for (var i = 0; i + 1 < bytes.length; i += 2) {
    codes.add((bytes[i] << 8) | bytes[i + 1]);
  }
  return String.fromCharCodes(codes);
}
