/// 저장된 목록을 먼저 보여주고 뒤에서 새로 받는 저장소.
abstract interface class RefreshableCatalog {
  /// 뒤에서 받은 새 목록이 반영될 때마다 알린다.
  Stream<void> get updates;

  /// 지금 다시 수집한다. 이미 수집 중이면 그 결과를 기다린다.
  Future<void> refresh();
}
