part of 'settings_cubit.dart';

enum UserStatus { initial, loading, success, failure, unavailable }

enum ImageProviderSource { wallhaven, unsplash }

class SettingsState extends Equatable {
  const SettingsState({
    this.userStatus = UserStatus.initial,
    this.apikey = '',
    this.unsplashAccessKey = '',
    this.atleast = '',
    this.provider = ImageProviderSource.wallhaven,
  });

  factory SettingsState.fromJson(Map<String, dynamic> json) {
    final status =
        (json['userStatus'] == 'success' || json['userStatus'] == 2)
            ? UserStatus.success
            : UserStatus.initial;
    final apikey =
        status == UserStatus.success ? (json['apikey'] as String? ?? '') : '';
    final atleast = json['atleast'] as String? ?? '';
    final unsplashAccessKey = json['unsplashAccessKey'] as String? ?? '';
    final providerName = json['provider'] as String? ?? 'wallhaven';
    final provider = ImageProviderSource.values.asNameMap()[providerName] ??
        ImageProviderSource.wallhaven;
    return SettingsState(
      userStatus: status,
      apikey: apikey,
      unsplashAccessKey: unsplashAccessKey,
      atleast: atleast,
      provider: provider,
    );
  }

  final UserStatus userStatus;
  final String apikey;
  final String unsplashAccessKey;
  final String atleast;
  final ImageProviderSource provider;

  SettingsState copyWith({
    UserStatus? userStatus,
    String? apikey,
    String? unsplashAccessKey,
    String? atleast,
    ImageProviderSource? provider,
  }) {
    return SettingsState(
      userStatus: userStatus ?? this.userStatus,
      apikey: apikey ?? this.apikey,
      unsplashAccessKey: unsplashAccessKey ?? this.unsplashAccessKey,
      atleast: atleast ?? this.atleast,
      provider: provider ?? this.provider,
    );
  }

  Map<String, dynamic> toJson() => {
    'userStatus': userStatus.name,
    'apikey': apikey,
    'unsplashAccessKey': unsplashAccessKey,
    'atleast': atleast,
    'provider': provider.name,
  };

  @override
  List<Object?> get props =>
      [userStatus, apikey, unsplashAccessKey, atleast, provider];
}
