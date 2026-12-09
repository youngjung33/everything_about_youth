import '../applicant_profile.dart';
import '../failures.dart';
import '../living_repository.dart';
import '../living_guide.dart';
import 'get_guide_detail.dart';

/// 관심 안내 화면용 요약 목록.
class LoadSavedGuideSummariesUseCase {
  LoadSavedGuideSummariesUseCase(this._repository, this._getDetail);

  final LivingRepository _repository; // domain 저장소 포트
  final GetGuideDetailUseCase _getDetail; // 상세 조회 use case

  Future<SavedGuideList> call({
    required List<String> ids,
    required ApplicantProfile profile,
    required bool isMember,
  }) async {
    if (ids.isEmpty) return const SavedGuideList(items: [], total: 0, today: '');
    if (isMember) return _repository.fetchSaved(profile: profile);

    final results = await Future.wait(
      ids.map((id) async {
        try {
          return await _getDetail(id, profile: profile);
        } on LivingGuideNotFound {
          return null;
        }
      }),
    );
    final items = [for (final d in results) if (d != null) d.summary];
    final missingIds = [for (var i = 0; i < ids.length; i++) if (results[i] == null) ids[i]];
    return SavedGuideList(items: items, total: items.length, today: '', missingIds: missingIds);
  }
}
