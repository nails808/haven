import 'dart:convert';

import 'package:http/http.dart' as http;

/// Base URL of the deployed haven-key-bridge Cloudflare Worker.
/// Replace after `wrangler deploy` with your workers.dev hostname.
const String kKeyBridgeBaseUrl = String.fromEnvironment(
  'KEY_BRIDGE_BASE_URL',
  defaultValue: 'https://haven-key-bridge.<your-subdomain>.workers.dev',
);

class KeyBridgeSession {
  const KeyBridgeSession({
    required this.sessionId,
    required this.url,
    required this.expiresAt,
  });

  final String sessionId;
  final String url;
  final DateTime expiresAt;
}

class KeyBridgeResult {
  const KeyBridgeResult({required this.provider, required this.key});

  /// `wallhaven` or `unsplash`
  final String provider;
  final String key;
}

class KeyBridgeClient {
  KeyBridgeClient({http.Client? httpClient, String? baseUrl})
      : _http = httpClient ?? http.Client(),
        _base = (baseUrl ?? kKeyBridgeBaseUrl).replaceAll(RegExp(r'/$'), '');

  final http.Client _http;
  final String _base;

  Future<KeyBridgeSession> createSession() async {
    final res = await _http
        .post(Uri.parse('$_base/session'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw Exception('Key bridge session failed (${res.statusCode})');
    }
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return KeyBridgeSession(
      sessionId: json['sessionId'] as String,
      url: json['url'] as String,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        (json['expiresAt'] as num).toInt(),
      ),
    );
  }

  /// Returns null while still pending, result when ready, throws if expired.
  Future<KeyBridgeResult?> poll(String sessionId) async {
    final res = await _http
        .get(Uri.parse('$_base/api/session/$sessionId'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode == 404) {
      throw Exception('Session expired');
    }
    if (res.statusCode != 200) {
      throw Exception('Poll failed (${res.statusCode})');
    }
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final status = json['status'] as String? ?? '';
    if (status == 'pending') return null;
    if (status == 'ready') {
      return KeyBridgeResult(
        provider: json['provider'] as String? ?? 'wallhaven',
        key: json['key'] as String? ?? '',
      );
    }
    throw Exception('Unexpected status: $status');
  }
}
