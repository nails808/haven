import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:haven/data/api/key_bridge_client.dart';
import 'package:haven/data/models/wallpaper_query.dart';
import 'package:haven/features/settings/cubit/settings_cubit.dart';
import 'package:haven/features/wallpaper_search/cubit/search_cubit.dart';
import 'package:haven/l10n/l10n.dart';
import 'package:qr_flutter/qr_flutter.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  SettingsCubit get settingsCubit => context.read<SettingsCubit>();

  final _apiKeyController = TextEditingController();
  final _unsplashKeyController = TextEditingController();
  bool _obscureKey = true;
  bool _obscureUnsplash = true;

  @override
  void initState() {
    super.initState();
    _apiKeyController.text = settingsCubit.state.apikey;
    _unsplashKeyController.text = settingsCubit.state.unsplashAccessKey;
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _unsplashKeyController.dispose();
    super.dispose();
  }

  String _resolutionLabel(String value) =>
      value.isEmpty ? 'Any' : value;

  Future<void> _openQrBridge() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _QrKeyDialog(
        onKeyReceived: (provider, key) async {
          await settingsCubit.applyBridgedKey(provider: provider, key: key);
          if (provider == 'wallhaven') {
            _apiKeyController.text = key;
          } else {
            _unsplashKeyController.text = key;
          }
          if (mounted) {
            await context.read<SearchCubit>().refresh(query: '');
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 64, 16, 32),
          children: [
            Text(
              context.l10n.settingsTitle,
              style: const TextStyle(
                fontSize: 50,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.settingsSubtitle,
              style: const TextStyle(fontSize: 20, color: Colors.grey),
            ),
            const SizedBox(height: 24),

            // QR entry — primary path
            FilledButton.icon(
              onPressed: _openQrBridge,
              icon: const Icon(Icons.qr_code_2),
              label: const Text('Scan QR to enter API key on phone'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Opens a short-lived page on your phone with the key field and '
              'guides for Wallhaven / Unsplash. The app picks up the key '
              'automatically.',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 32),

            const Text(
              'Image provider',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            BlocBuilder<SettingsCubit, SettingsState>(
              builder: (context, state) {
                return SegmentedButton<ImageProviderSource>(
                  segments: const [
                    ButtonSegment(
                      value: ImageProviderSource.wallhaven,
                      label: Text('Wallhaven'),
                      icon: Icon(Icons.wallpaper),
                    ),
                    ButtonSegment(
                      value: ImageProviderSource.unsplash,
                      label: Text('Unsplash'),
                      icon: Icon(Icons.camera_alt_outlined),
                    ),
                  ],
                  selected: {state.provider},
                  onSelectionChanged: (set) async {
                    settingsCubit.setProvider(set.first);
                    await context.read<SearchCubit>().refresh(query: '');
                  },
                );
              },
            ),
            const SizedBox(height: 32),

            const Text(
              'Minimum resolution',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            BlocBuilder<SettingsCubit, SettingsState>(
              builder: (context, state) {
                final current = state.atleast;
                final index = kResolutionPresets.indexOf(current);
                return DropdownButtonFormField<String>(
                  initialValue: index >= 0 ? current : '',
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(16)),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  items: kResolutionPresets
                      .map(
                        (r) => DropdownMenuItem(
                          value: r,
                          child: Text(_resolutionLabel(r)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) async {
                    if (value == null) return;
                    settingsCubit.setAtleast(value);
                    await context.read<SearchCubit>().refresh(query: '');
                  },
                );
              },
            ),
            const SizedBox(height: 32),

            // Optional manual entry (fallback)
            ExpansionTile(
              title: const Text('Manual key entry (optional)'),
              childrenPadding: const EdgeInsets.only(bottom: 16),
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Wallhaven API key',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _apiKeyController,
                        obscureText: _obscureKey,
                        decoration: InputDecoration(
                          hintText: context.l10n.settingsApiKeyHint,
                          border: const OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(16)),
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureKey
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _obscureKey = !_obscureKey),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () async {
                        final data = await Clipboard.getData('text/plain');
                        if (data?.text != null) {
                          _apiKeyController.text = data!.text!;
                        }
                      },
                      icon: const Icon(Icons.content_paste),
                    ),
                    IconButton(
                      onPressed: () {
                        _apiKeyController.clear();
                        settingsCubit.clearApikey();
                      },
                      icon: const Icon(Icons.clear),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () =>
                        settingsCubit.validateApikey(_apiKeyController.text),
                    child: Text(context.l10n.settingsValidate),
                  ),
                ),
                const SizedBox(height: 8),
                BlocBuilder<SettingsCubit, SettingsState>(
                  builder: (context, state) {
                    switch (state.userStatus) {
                      case UserStatus.initial:
                        return const SizedBox.shrink();
                      case UserStatus.loading:
                        return const CircularProgressIndicator.adaptive();
                      case UserStatus.failure:
                        return Text(
                          context.l10n.settingsKeyInvalid,
                          style: const TextStyle(color: Colors.red),
                        );
                      case UserStatus.unavailable:
                        return Text(
                          context.l10n.settingsUnavailable,
                          style: const TextStyle(color: Colors.orange),
                        );
                      case UserStatus.success:
                        return Text(
                          context.l10n.settingsKeyValid,
                          style: const TextStyle(color: Colors.green),
                        );
                    }
                  },
                ),
                const SizedBox(height: 16),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Unsplash access key',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _unsplashKeyController,
                  obscureText: _obscureUnsplash,
                  decoration: InputDecoration(
                    hintText: 'Unsplash Access Key',
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(16)),
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureUnsplash
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setState(
                        () => _obscureUnsplash = !_obscureUnsplash,
                      ),
                    ),
                  ),
                  onChanged: settingsCubit.setUnsplashAccessKey,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog: create bridge session, show QR, poll until key arrives.
class _QrKeyDialog extends StatefulWidget {
  const _QrKeyDialog({required this.onKeyReceived});

  final Future<void> Function(String provider, String key) onKeyReceived;

  @override
  State<_QrKeyDialog> createState() => _QrKeyDialogState();
}

class _QrKeyDialogState extends State<_QrKeyDialog> {
  final _client = KeyBridgeClient();
  KeyBridgeSession? _session;
  String? _error;
  bool _loading = true;
  bool _received = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _loading = true;
      _error = null;
      _received = false;
    });
    try {
      final session = await _client.createSession();
      if (!mounted) return;
      setState(() {
        _session = session;
        _loading = false;
      });
      _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Could not reach key bridge.\nSet KEY_BRIDGE_BASE_URL / kKeyBridgeBaseUrl to your worker.\n$e';
      });
    }
  }

  Future<void> _poll() async {
    final session = _session;
    if (session == null || _received) return;
    try {
      final result = await _client.poll(session.sessionId);
      if (result == null || !mounted) return;
      _pollTimer?.cancel();
      setState(() => _received = true);
      await widget.onKeyReceived(result.provider, result.key);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _pollTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _session = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Scan with phone'),
      content: SizedBox(
        width: 320,
        child: _buildBody(),
      ),
      actions: [
        TextButton(
          onPressed: () {
            _pollTimer?.cancel();
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
        if (_error != null)
          TextButton(
            onPressed: _start,
            child: const Text('Retry'),
          ),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (_error != null) {
      return Text(_error!, style: const TextStyle(color: Colors.redAccent));
    }
    if (_received) {
      return const Text('Key received — saving…');
    }
    final session = _session!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Scan this QR with your phone camera. The page has the key field '
          'and step-by-step guides for Wallhaven and Unsplash.',
          style: TextStyle(fontSize: 13, color: Colors.grey),
        ),
        const SizedBox(height: 16),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: QrImageView(
            data: session.url,
            version: QrVersions.auto,
            size: 220,
            backgroundColor: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        SelectableText(
          session.url,
          style: const TextStyle(fontSize: 11, color: Colors.grey),
        ),
        const SizedBox(height: 8),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 8),
            Text('Waiting for phone…', style: TextStyle(fontSize: 13)),
          ],
        ),
      ],
    );
  }
}
