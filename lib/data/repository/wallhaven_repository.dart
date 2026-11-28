import 'dart:async';
import 'dart:math';

import 'package:haven/data/api/unsplash_api_client.dart';
import 'package:haven/data/api/wallhaven_api_client.dart';
import 'package:haven/data/models/models.dart';

enum SearchProvider { wallhaven, unsplash }

class WallhavenRepository {
  WallhavenRepository({
    WallhavenApiClient? wallhavenApiClient,
    UnsplashApiClient? unsplashApiClient,
  })  : _wallhavenApiClient = wallhavenApiClient ?? WallhavenApiClient(),
        _unsplashApiClient = unsplashApiClient ?? UnsplashApiClient();

  final WallhavenApiClient _wallhavenApiClient;
  final UnsplashApiClient _unsplashApiClient;
  String? _apiKey;
  String? _unsplashAccessKey;
  SearchProvider _provider = SearchProvider.wallhaven;

  bool get hasApiKey => _apiKey?.isNotEmpty ?? false;
  bool get hasUnsplashKey => _unsplashAccessKey?.isNotEmpty ?? false;
  SearchProvider get provider => _provider;

  void updateApiKey(String? apiKey) => _apiKey = apiKey;
  void updateUnsplashAccessKey(String? key) => _unsplashAccessKey = key;
  void setProvider(SearchProvider provider) => _provider = provider;

  Future<WallpaperList> searchWallpapers(WallpaperQuery query) async {
    if (_provider == SearchProvider.unsplash) {
      final key = _unsplashAccessKey;
      if (key == null || key.isEmpty) {
        throw const WallhavenInvalidApiKeyFailure();
      }
      return _unsplashApiClient.searchPhotos(
        query: query.query,
        accessKey: key,
        page: query.page,
        orientation: 'landscape',
      );
    }

    final list = await _wallhavenApiClient.searchWallpapers(
      query,
      apiKey: _apiKey,
    );
    final shuffled = List<Wallpaper>.from(list.data)..shuffle(Random());
    return WallpaperList(data: shuffled, meta: list.meta);
  }

  Future<Wallpaper> getWallpaper(String id) async {
    if (id.startsWith('unsplash-')) {
      throw const WallhavenNotFoundFailure(
        'Unsplash detail fetch is not supported; use the path URL directly.',
      );
    }
    return _wallhavenApiClient.getWallpaper(id, apiKey: _apiKey);
  }

  Future<UserSettings> validateApiKey(String apiKey) async {
    return _wallhavenApiClient.getUserSettings(apiKey: apiKey);
  }
}
