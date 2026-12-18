import 'dart:convert';
import 'dart:io';

/// Metadata for an available GitHub release update.
class UpdateInfo {
  const UpdateInfo({
    required this.latestVersion,
    required this.releaseUrl,
    required this.releaseNotes,
  });

  final String latestVersion;
  final String releaseUrl;
  final String releaseNotes;
}

/// Checks GitHub Releases for a newer semantic version without blocking startup.
///
/// Pass `--dart-define=GITHUB_REPO=owner/repo` at build time to enable live
/// GitHub Release checks. When unconfigured, checks return `null` safely.
class UpdateService {
  static const String currentVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '1.0.10',
  );

  static const String configuredRepo = String.fromEnvironment(
    'GITHUB_REPO',
    defaultValue: '',
  );

  /// Compares two semantic version strings (e.g. `1.0.1` vs `1.0.0`).
  static bool isNewerVersion(String candidate, String current) {
    final cParts = _parseVersion(candidate);
    final curParts = _parseVersion(current);
    for (var i = 0; i < 3; i++) {
      if (cParts[i] > curParts[i]) return true;
      if (cParts[i] < curParts[i]) return false;
    }
    return false;
  }

  static List<int> _parseVersion(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
    final parts = cleaned.split('.');
    return List<int>.generate(3, (i) {
      if (i >= parts.length) return 0;
      return int.tryParse(parts[i].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    });
  }

  Future<UpdateInfo?> checkForUpdate({String? repoOverride}) async {
    final repo = (repoOverride ?? configuredRepo).trim();
    if (repo.isEmpty || !repo.contains('/')) return null;

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final uri = Uri.https('api.github.com', '/repos/$repo/releases/latest');
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      req.headers.set(HttpHeaders.userAgentHeader, 'Antigravity-Auto-Focus-Sound');

      final res = await req.close();
      if (res.statusCode != 200) return null;

      final body = await utf8.decodeStream(res);
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) return null;

      final tag = (json['tag_name'] as String? ?? '').trim();
      final htmlUrl = (json['html_url'] as String? ?? '').trim();
      final notes = (json['body'] as String? ?? '').trim();

      if (tag.isEmpty || !htmlUrl.startsWith('https://')) return null;
      if (!isNewerVersion(tag, currentVersion)) return null;

      return UpdateInfo(
        latestVersion: tag.replaceFirst(RegExp(r'^[vV]'), ''),
        releaseUrl: htmlUrl,
        releaseNotes: notes,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
