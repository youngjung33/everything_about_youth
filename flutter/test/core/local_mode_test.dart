import 'package:everything_about_youth/core/auth/auth_mode.dart';
import 'package:everything_about_youth/core/config/app_config.dart';
import 'package:everything_about_youth/core/config/app_env.dart';
import 'package:everything_about_youth/core/local/local_mode_adapters.dart';
import 'package:everything_about_youth/core/providers/core_providers.dart';
import 'package:everything_about_youth/core/security/cipher_key_store.dart';
import 'package:everything_about_youth/core/security/field_cipher.dart';
import 'package:everything_about_youth/core/update/update_requirement.dart';
import 'package:everything_about_youth/features/housing/data/local/local_housing_repository.dart';
import 'package:everything_about_youth/features/housing/data/mapping_housing_repository.dart';
import 'package:everything_about_youth/core/feature/feature_flags.dart';
import 'package:everything_about_youth/features/benefits/data/local/local_benefits_repository.dart';
import 'package:everything_about_youth/features/benefits/presentation/providers.dart';
import 'package:everything_about_youth/features/finance/data/local/local_finance_repository.dart';
import 'package:everything_about_youth/features/finance/presentation/providers.dart';
import 'package:everything_about_youth/features/housing/presentation/providers.dart';
import 'package:everything_about_youth/features/jobs/data/local/local_jobs_repository.dart';
import 'package:everything_about_youth/features/jobs/presentation/providers.dart';
import 'package:everything_about_youth/features/living/data/local/local_living_repository.dart';
import 'package:everything_about_youth/features/living/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_feature.dart';

void main() {
  test('로컬 모드에서 서버 클라이언트를 읽으면 실패한다', () {
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(apiBaseUrl: 'http://localhost:3000', env: AppEnv.dev, dataMode: DataMode.local),
        ),
      ],
    );
    addTearDown(container.dispose);
    expect(
      () => container.read(apiClientProvider),
      throwsA(predicate((e) => e.toString().contains('서버 클라이언트를 만들지 않습니다'))),
    );
    expect(
      () => container.read(plainApiClientProvider),
      throwsA(predicate((e) => e.toString().contains('서버 클라이언트를 만들지 않습니다'))),
    );
  });

  test('로컬 기능 설정은 서버를 부르지 않고 비어 있다', () async {
    expect(await LocalFeatureConfigRemote().fetch(), isEmpty);
  });

  test('로컬 업데이트 확인은 막지 않는다', () async {
    final info = await LocalAppUpdateRemote().fetch();
    expect(info.status, UpdateStatus.none);
  });

  test('기본 DATA_MODE 는 서버다', () {
    final config = AppConfig.resolve(apiBaseUrlRaw: '', appEnvRaw: '', releaseMode: false);
    expect(config.isLocal, isFalse);
  });

  test('로컬 모드는 기기에 남은 서버 기능 설정으로 서비스를 끄지 않는다', () async {
    SharedPreferences.setMockInitialValues({
      'eay.features.v1': '{"housing":false,"benefits":false}',
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(apiBaseUrl: 'http://localhost:3000', env: AppEnv.dev, dataMode: DataMode.local),
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
        fieldCipherProvider.overrideWithValue(AesGcmFieldCipher(MemoryCipherKeyStore())),
        featureModulesProvider.overrideWithValue(const [FakeFeature('housing'), FakeFeature('benefits')]),
      ],
    );
    addTearDown(container.dispose);
    expect(container.read(featureFlagsProvider), isEmpty);
  });

  test('로컬 모드는 guest 로 시작하고 서버 클라이언트 없이 로컬 저장소를 고른다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cipher = AesGcmFieldCipher(MemoryCipherKeyStore());
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(apiBaseUrl: 'http://localhost:3000', env: AppEnv.dev, dataMode: DataMode.local),
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
        fieldCipherProvider.overrideWithValue(cipher),
      ],
    );
    addTearDown(container.dispose);
    expect(container.read(authModeProvider), AuthMode.guest);
    expect(container.read(housingContainerProvider).repository, isA<LocalHousingRepository>());
    expect(container.read(livingContainerProvider).repository, isA<LocalLivingRepository>());
    expect(container.read(financeContainerProvider).repository, isA<LocalFinanceRepository>());
    expect(container.read(jobsContainerProvider).repository, isA<LocalJobsRepository>());
    expect(container.read(benefitsContainerProvider).repository, isA<LocalBenefitsRepository>());
    expect(container.exists(apiClientProvider), isFalse);
    expect(container.exists(plainApiClientProvider), isFalse);
  });

  test('서버 모드는 지금 API 저장소를 고른다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cipher = AesGcmFieldCipher(MemoryCipherKeyStore());
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(apiBaseUrl: 'http://localhost:3000', env: AppEnv.dev),
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
        fieldCipherProvider.overrideWithValue(cipher),
      ],
    );
    addTearDown(container.dispose);
    expect(container.read(housingContainerProvider).repository, isA<MappingHousingRepository>());
    expect(container.exists(apiClientProvider), isTrue);
  });
}
