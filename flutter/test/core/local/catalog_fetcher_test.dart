import 'package:everything_about_youth/core/local/catalog_fetcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('POST 가 연속으로 실패하면 본문을 비운다', () async {
    var calls = 0;
    final fetcher = HttpCatalogFetcher(
      client: MockClient((_) async {
        calls++;
        return http.Response('no', 503);
      }),
    );
    expect(await fetcher.postText(Uri.parse('https://apply.lh.or.kr/list'), {'currPage': '1'}), isNull);
    expect(calls, greaterThan(1));
  });

  test('연속으로 실패하면 본문을 비운다', () async {
    var calls = 0;
    final fetcher = HttpCatalogFetcher(
      client: MockClient((_) async {
        calls++;
        return http.Response('no', 503);
      }),
    );
    expect(await fetcher.getText(Uri.parse('https://www.ih.co.kr/list')), isNull);
    expect(calls, greaterThan(1));
  });

  test('첨부가 상한을 넘으면 바이트를 비운다', () async {
    final fetcher = HttpCatalogFetcher(
      client: MockClient((_) async => http.Response.bytes(List<int>.filled(HttpCatalogFetcher.maxAttachmentBytes + 1, 1), 200)),
    );
    expect(await fetcher.getBytes(Uri.parse('https://www.i-sh.co.kr/file.pdf')), isNull);
  });

  test('첫 요청이 실패해도 다시 시도해서 본문을 읽는다', () async {
    var calls = 0;
    final fetcher = HttpCatalogFetcher(
      client: MockClient((_) async {
        calls++;
        if (calls == 1) return http.Response('no', 503);
        return http.Response('ok-body', 200);
      }),
    );
    expect(await fetcher.getText(Uri.parse('https://www.ih.co.kr/list')), 'ok-body');
    expect(calls, 2);
  });
}
