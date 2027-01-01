import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// 기관 공개 페이지를 가져온다. 실패하면 null. 키·토큰은 붙이지 않는다.
abstract interface class CatalogFetcher {
  Future<String?> getText(Uri uri);

  Future<String?> postText(Uri uri, Map<String, String> body);

  Future<List<int>?> getBytes(Uri uri);
}

/// HTTP GET. 시간 초과·비정상 상태·CORS 실패는 null 이다.
class HttpCatalogFetcher implements CatalogFetcher {
  HttpCatalogFetcher({
    http.Client? client,
    Duration? timeout,
    int? attempts,
  }) : _client = client ?? http.Client(),
       timeout = timeout ?? (kIsWeb ? const Duration(seconds: 8) : const Duration(seconds: 20)),
       attempts = attempts ?? (kIsWeb ? 1 : 3);

  final http.Client _client; // _client
  final Duration timeout; // timeout
  final int attempts; // attempts

  static const maxAttachmentBytes = 16 * 1024 * 1024; // maxAttachmentBytes

  @override
  Future<String?> getText(Uri uri) {
    return _retry(() async {
      final response = await _client
          .get(
            uri,
            headers: const {
              'Accept': 'text/html,application/xhtml+xml,text/plain;q=0.9,*/*;q=0.8',
              'User-Agent': 'everything-about-youth-local/0.1',
            },
          )
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      return response.body;
    });
  }

  @override
  Future<String?> postText(Uri uri, Map<String, String> body) {
    return _retry(() async {
      final response = await _client
          .post(
            uri,
            headers: const {
              'Accept': 'text/html,application/xhtml+xml,text/plain;q=0.9,*/*;q=0.8',
              'Content-Type': 'application/x-www-form-urlencoded',
              'User-Agent': 'everything-about-youth-local/0.1',
            },
            body: body,
          )
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      return response.body;
    });
  }

  @override
  Future<List<int>?> getBytes(Uri uri) async {
    for (var i = 0; i < attempts; i++) {
      try {
        final response = await _client
            .get(
              uri,
              headers: const {
                'Accept': '*/*',
                'User-Agent': 'everything-about-youth-local/0.1',
              },
            )
            .timeout(timeout);
        if (response.statusCode < 200 || response.statusCode >= 300) continue;
        if (response.bodyBytes.length > maxAttachmentBytes) return null;
        return response.bodyBytes;
      } on Object {
        // 다음 시도에서 다시 받는다.
      }
    }
    return null;
  }

  Future<T?> _retry<T>(Future<T?> Function() run) async {
    for (var i = 0; i < attempts; i++) {
      try {
        final value = await run();
        if (value != null) return value;
      } on Object {
        // 다음 시도에서 다시 받는다.
      }
    }
    return null;
  }
}

/// 테스트용. 주소별 본문 또는 실패를 미리 넣는다.
class MemoryCatalogFetcher implements CatalogFetcher {
  MemoryCatalogFetcher(this.pages, {this.failHosts = const {}, this.files = const {}});

  final Map<String, String> pages; // pages
  final Set<String> failHosts; // failHosts
  final Map<String, List<int>> files; // files
  final requested = <Uri>[]; // requested
  final posted = <Map<String, String>>[]; // POST 본문

  @override
  Future<String?> getText(Uri uri) async {
    requested.add(uri);
    if (failHosts.contains(uri.host)) return null;
    return pages[uri.toString()];
  }

  @override
  Future<String?> postText(Uri uri, Map<String, String> body) async {
    requested.add(uri);
    posted.add(Map<String, String>.from(body));
    if (failHosts.contains(uri.host)) return null;
    final page = body['currPage'] ?? body['pageIndex'];
    if (page != null && page != '1') {
      final keyed = pages['${uri.toString()}#page=$page'];
      if (keyed != null) return keyed;
    }
    return pages[uri.toString()];
  }

  @override
  Future<List<int>?> getBytes(Uri uri) async {
    requested.add(uri);
    if (failHosts.contains(uri.host)) return null;
    return files[uri.toString()];
  }
}
