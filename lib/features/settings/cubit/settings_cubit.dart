import 'package:equatable/equatable.dart';
import 'package:haven/data/data.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:logging/logging.dart';

part 'settings_state.dart';

class SettingsCubit extends HydratedCubit<SettingsState> {
  SettingsCubit(this._wallhavenRepository) : super(const SettingsState()) {
    _wallhavenRepository.updateApiKey(
      state.userStatus == UserStatus.success ? state.apikey : null,
    );
    _wallhavenRepository.updateUnsplashAccessKey(
      state.unsplashAccessKey.isEmpty ? null : state.unsplashAccessKey,
    );
    _wallhavenRepository.setProvider(
      state.provider == ImageProviderSource.unsplash
          ? SearchProvider.unsplash
          : SearchProvider.wallhaven,
    );
  }

  final WallhavenRepository _wallhavenRepository;
  static final _logger = Logger('SettingsCubit');

  Future<void> validateApikey(String apikey) async {
    final trimmed = apikey.trim();
    if (trimmed.isEmpty) {
      clearApikey();
      return;
    }
    emit(state.copyWith(userStatus: UserStatus.loading));
    try {
      await _wallhavenRepository.validateApiKey(trimmed);
      _wallhavenRepository.updateApiKey(trimmed);
      emit(state.copyWith(userStatus: UserStatus.success, apikey: trimmed));
    } on WallhavenInvalidApiKeyFailure {
      _wallhavenRepository.updateApiKey(null);
      emit(state.copyWith(userStatus: UserStatus.failure, apikey: ''));
    } on Exception catch (e, s) {
      _logger.severe('Failed to validate apikey', e, s);
      emit(state.copyWith(userStatus: UserStatus.unavailable));
    }
  }

  void clearApikey() {
    _wallhavenRepository.updateApiKey(null);
    emit(state.copyWith(userStatus: UserStatus.initial, apikey: ''));
  }

  void setUnsplashAccessKey(String key) {
    final trimmed = key.trim();
    _wallhavenRepository.updateUnsplashAccessKey(
      trimmed.isEmpty ? null : trimmed,
    );
    emit(state.copyWith(unsplashAccessKey: trimmed));
  }

  void setAtleast(String resolution) {
    emit(state.copyWith(atleast: resolution));
  }

  void setProvider(ImageProviderSource provider) {
    _wallhavenRepository.setProvider(
      provider == ImageProviderSource.unsplash
          ? SearchProvider.unsplash
          : SearchProvider.wallhaven,
    );
    emit(state.copyWith(provider: provider));
  }

  /// Apply a key delivered via the QR / phone bridge.
  Future<void> applyBridgedKey({
    required String provider,
    required String key,
  }) async {
    if (provider == 'unsplash') {
      setUnsplashAccessKey(key);
      setProvider(ImageProviderSource.unsplash);
      return;
    }
    setProvider(ImageProviderSource.wallhaven);
    await validateApikey(key);
  }

  @override
  SettingsState fromJson(Map<String, dynamic> json) =>
      SettingsState.fromJson(json);

  @override
  Map<String, dynamic> toJson(SettingsState state) => state.toJson();
}
