import 'dart:convert';
import 'dart:math';

import 'package:haven/data/api/wallhaven_api_client.dart';
import 'package:haven/data/models/models.dart';
import 'package:http/http.dart' as http;

class UnsplashApiClient {
  UnsplashApiClient({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  static const _baseUrl = 'api.unsplash.com';
  static const requestTimeout = Duration(seconds: 20);

  final http.Client _httpClient;

  Future<WallpaperList> searchPhotos({
    required String query,
    required String accessKey,
    int page = 1,
    int perPage = 24,
    String orientation = 'landscape',
  }) async {
    final q = query.trim().isEmpty ? 'wallpaper' : query.trim();
    final uri = Uri.https(_baseUrl, '/search/photos', {
      'query': q,
      'page': '$page',
      'per_page': '$perPage',
      'orientation': orientation,
      'content_filter': 'high',
    });

    final response = await _httpClient
        .get(
          uri,
          headers: {
            'Authorization': 'Client-ID $accessKey',
            'Accept-Version': 'v1',
          },
        )
        .timeout(requestTimeout);

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final results = (json['results'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      final total = json['total'] as int? ?? results.length;
      final totalPages = json['total_pages'] as int? ?? 1;
      final shuffled = List<Map<String, dynamic>>.from(results)
        ..shuffle(Random());
      final wallpapers = shuffled.map(_mapPhoto).toList();
      return WallpaperList(
        data: wallpapers,
        meta: Meta(
          currentPage: page,
          lastPage: totalPages,
          perPage: perPage,
          total: total,
          query: q,
          seed: null,
        ),
      );
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const WallhavenInvalidApiKeyFailure();
    }
    if (response.statusCode == 429) {
      throw const WallhavenRateLimitFailure();
    }
    throw WallhavenRequestFailure(response.statusCode);
  }

  Wallpaper _mapPhoto(Map<String, dynamic> json) {
    final urls = json['urls'] as Map<String, dynamic>? ?? {};
    final user = json['user'] as Map<String, dynamic>? ?? {};
    final links = json['links'] as Map<String, dynamic>? ?? {};
    final profileImage =
        user['profile_image'] as Map<String, dynamic>? ?? {};
    final width = json['width'] as int? ?? 0;
    final height = json['height'] as int? ?? 0;
    final id = json['id'] as String? ?? '';
    final description =
        (json['description'] as String?) ??
        (json['alt_description'] as String?) ??
        '';
    final mediumAvatar = profileImage['medium'] as String? ?? '';

    return Wallpaper(
      id: 'unsplash-$id',
      url: links['html'] as String? ?? 'https://unsplash.com/photos/$id',
      shortUrl: links['html'] as String? ?? '',
      uploader: Uploader(
        username: user['username'] as String? ?? '',
        group: 'unsplash',
        avatar: Avatar(
          px200: mediumAvatar,
          px128: mediumAvatar,
          px32: profileImage['small'] as String? ?? mediumAvatar,
          px20: profileImage['small'] as String? ?? mediumAvatar,
        ),
      ),
      views: 0,
      favorites: (json['likes'] as int?) ?? 0,
      source: links['html'] as String? ?? '',
      purity: 'sfw',
      category: 'general',
      dimensionX: width,
      dimensionY: height,
      resolution: width > 0 && height > 0 ? '${width}x$height' : '',
      ratio: width > 0 && height > 0
          ? (width / height).toStringAsFixed(2)
          : '',
      fileSize: 0,
      fileType: 'image/jpeg',
      createdAt: json['created_at'] as String? ?? '',
      colors: const [],
      path: urls['raw'] as String? ?? urls['full'] as String? ?? '',
      thumbs: Thumbs(
        large: urls['regular'] as String? ?? '',
        original: urls['full'] as String? ?? '',
        small: urls['small'] as String? ?? '',
      ),
      tags: description.isEmpty
          ? const <Tag>[]
          : [
              Tag(
                id: 0,
                name: description.length > 40
                    ? '${description.substring(0, 40)}…'
                    : description,
                alias: '',
                categoryId: 0,
                category: 'unsplash',
                purity: 'sfw',
                createdAt: '',
              ),
            ],
    );
  }
}
