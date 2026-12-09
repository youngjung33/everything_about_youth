import 'package:meta/meta.dart';

/// 가이드 한 건의 체크리스트 진행. 단계는 [ChecklistStep.order] 로 가리킨다.
@immutable
class ChecklistProgress {
  const ChecklistProgress({required this.doneOrders, required this.total});

  static const empty = ChecklistProgress(doneOrders: {}, total: 0);

  final Set<int> doneOrders; // 끝낸 단계 번호
  final int total; // 체크할 때 본 단계 수. 상세를 열기 전 카드에서 "n/total" 로 쓴다

  /// 지금 단계 목록 기준으로 끝낸 수. 사라진 단계 번호는 세지 않는다.
  int doneAmong(Iterable<int> orders) => orders.where(doneOrders.contains).length;

  /// 저장된 단계 수 기준 끝낸 수.
  int get doneCount => doneOrders.length > total ? total : doneOrders.length;

  bool get isEmpty => doneOrders.isEmpty;

  /// [order] 를 체크하거나 푼다. [total] 은 지금 단계 수로 바꾼다.
  ChecklistProgress toggle(int order, {required int total}) {
    if (total <= 0) throw ArgumentError.value(total, 'total', '단계 수는 1 이상이어야 합니다.');
    final next = {...doneOrders};
    if (!next.remove(order)) next.add(order);
    return ChecklistProgress(doneOrders: next, total: total);
  }

  /// 저장 형식이 아니면 null.
  static ChecklistProgress? fromJson(Object? json) {
    if (json is! Map) return null;
    final total = json['total'];
    final done = json['done'];
    if (total is! int || total <= 0 || done is! List) return null;
    final orders = <int>{
      for (final e in done)
        if (e is int) e,
    };
    if (orders.isEmpty) return null;
    return ChecklistProgress(doneOrders: orders, total: total);
  }

  Map<String, Object> toJson() => {'total': total, 'done': (doneOrders.toList()..sort())};

  @override
  bool operator ==(Object other) =>
      other is ChecklistProgress &&
      other.total == total &&
      other.doneOrders.length == doneOrders.length &&
      other.doneOrders.containsAll(doneOrders);

  @override
  int get hashCode => Object.hash(total, Object.hashAllUnordered(doneOrders));
}
