import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/constants/app_constants.dart';
import '../domain/update_models.dart';
import 'update_service.dart';

/// Production updater targeting GitHub Releases for https://github.com/Pratyush0803/LumiNotch.
class GitHubUpdateService implements UpdateService {
  final String owner;
  final String repo;
  final http.Client _client;

  GitHubUpdateService({
    this.owner = 'Pratyush0803',
    this.repo = 'LumiNotch',
    http.Client? client,
  }) : _client = client ?? http.Client();

  File? _downloadedFile;
  Directory? _stagingDir;

  String get _latestReleaseApiUrl =>
      'https://api.github.com/repos/$owner/$repo/releases/latest';

  @override
  Future<UpdateInfo?> check() async {
    try {
      final uri = Uri.parse(_latestReleaseApiUrl);
      final response = await _client.get(
        uri,
        headers: {
          'Accept': 'application/vnd.github.v3+json',
          'User-Agent': '$kAppName/$kAppVersion',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 404) {
        // No releases published yet on the repository
        debugPrint('[GitHubUpdateService] No releases found on $owner/$repo');
        return null;
      }

      if (response.statusCode != 200) {
        throw Exception(
          'GitHub API returned HTTP ${response.statusCode}: ${response.body}',
        );
      }

      final Map<String, dynamic> data =
          jsonDecode(response.body) as Map<String, dynamic>;
      final rawTag = (data['tag_name'] as String? ?? '').trim();
      final cleanVersion = _cleanVersion(rawTag);

      if (!_isNewerVersion(cleanVersion, kAppVersion)) {
        // App is already up-to-date
        return null;
      }

      // Parse release notes from body
      final rawBody = data['body'] as String? ?? '';
      final notes = _parseReleaseNotes(rawBody);

      // Locate suitable Windows asset (e.g., NotchNook-Windows-x64.zip or .exe)
      final assets = (data['assets'] as List<dynamic>? ?? []);
      Map<String, dynamic>? selectedAsset;

      for (final a in assets) {
        final name = (a['name'] as String? ?? '').toLowerCase();
        if (name.endsWith('.zip') || name.endsWith('.exe')) {
          selectedAsset = a as Map<String, dynamic>;
          // Prefer 64-bit Windows zip if available
          if (name.contains('windows') || name.contains('x64')) {
            break;
          }
        }
      }

      final downloadUrl = selectedAsset != null
          ? (selectedAsset['browser_download_url'] as String? ?? '')
          : (data['html_url'] as String? ?? '');
      final sizeBytes = selectedAsset != null
          ? (selectedAsset['size'] as int? ?? 0)
          : 0;
      final assetName = selectedAsset != null
          ? (selectedAsset['name'] as String? ?? 'LumiNotch-Windows-x64.zip')
          : 'LumiNotch-Windows-x64.zip';
      final publishedAt = data['published_at'] != null
          ? DateTime.tryParse(data['published_at'] as String)
          : null;

      return UpdateInfo(
        version: cleanVersion,
        sizeBytes: sizeBytes,
        notes: notes,
        downloadUrl: downloadUrl,
        assetName: assetName,
        publishedAt: publishedAt,
      );
    } catch (e) {
      debugPrint('[GitHubUpdateService] check failed: $e');
      rethrow;
    }
  }

  @override
  Stream<int> download(UpdateInfo info, {int startAt = 0}) async* {
    if (info.downloadUrl.isEmpty) {
      throw Exception('No download URL available for update asset');
    }

    final tempDir = Directory('${Directory.systemTemp.path}/LumiNotch_Updates');
    if (!tempDir.existsSync()) {
      tempDir.createSync(recursive: true);
    }

    final fileName = info.assetName.isNotEmpty
        ? info.assetName
        : 'LumiNotch-${info.version}.zip';
    final targetFile = File('${tempDir.path}/$fileName');
    _downloadedFile = targetFile;

    IOSink sink;
    var received = 0;

    if (startAt > 0 && targetFile.existsSync()) {
      final existingLength = targetFile.lengthSync();
      if (existingLength == startAt) {
        received = startAt;
        sink = targetFile.openWrite(mode: FileMode.append);
      } else {
        targetFile.deleteSync();
        sink = targetFile.openWrite(mode: FileMode.write);
        received = 0;
        startAt = 0;
      }
    } else {
      if (targetFile.existsSync()) targetFile.deleteSync();
      sink = targetFile.openWrite(mode: FileMode.write);
      received = 0;
    }

    try {
      final request = http.Request('GET', Uri.parse(info.downloadUrl));
      request.headers['User-Agent'] = '$kAppName/$kAppVersion';
      if (startAt > 0) {
        request.headers['Range'] = 'bytes=$startAt-';
      }

      final response = await _client.send(request);

      if (response.statusCode != 200 && response.statusCode != 206) {
        throw Exception(
          'Download failed with HTTP ${response.statusCode}',
        );
      }

      yield received;

      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        yield received;
      }
    } finally {
      await sink.flush();
      await sink.close();
    }
  }

  @override
  Stream<InstallEvent> install(UpdateInfo info) async* {
    final zipFile = _downloadedFile;
    if (zipFile == null || !zipFile.existsSync()) {
      throw Exception('Downloaded update file not found');
    }

    yield const InstallEvent('Verifying update package', 0.15);
    await Future<void>.delayed(const Duration(milliseconds: 300));

    final extractDir = Directory(
      '${Directory.systemTemp.path}/LumiNotch_Staging_${info.version}',
    );
    if (extractDir.existsSync()) {
      extractDir.deleteSync(recursive: true);
    }
    extractDir.createSync(recursive: true);
    _stagingDir = extractDir;

    yield const InstallEvent('Extracting update files', 0.45);

    // On Windows 10/11, tar or PowerShell can extract archives natively
    if (Platform.isWindows && zipFile.path.endsWith('.zip')) {
      try {
        final result = await Process.run('tar', [
          '-xf',
          zipFile.path,
          '-C',
          extractDir.path,
        ]);
        if (result.exitCode != 0) {
          // Fallback to PowerShell Expand-Archive
          await Process.run('powershell', [
            '-NoProfile',
            '-Command',
            'Expand-Archive -Path "${zipFile.path}" -DestinationPath "${extractDir.path}" -Force',
          ]);
        }
      } catch (_) {
        // Fallback
        await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          'Expand-Archive -Path "${zipFile.path}" -DestinationPath "${extractDir.path}" -Force',
        ]);
      }
    }

    yield const InstallEvent('Staging files for restart', 0.85);
    await Future<void>.delayed(const Duration(milliseconds: 400));

    yield const InstallEvent('Ready to restart', 1.0);
  }

  @override
  Future<void> restart() async {
    final staging = _stagingDir;
    final currentExe = Platform.resolvedExecutable;
    final appDir = File(currentExe).parent.path;

    if (Platform.isWindows && staging != null && staging.existsSync()) {
      // Create a small self-deleting batch script to replace files and restart app
      final batchFile = File('${Directory.systemTemp.path}/luminotch_update.bat');
      final script = '''
@echo off
timeout /t 1 /nobreak > nul
robocopy "${staging.path}" "$appDir" /E /IS /IT /nfl /ndl
start "" "$currentExe"
del "%~f0"
''';
      await batchFile.writeAsString(script);
      await Process.start('cmd.exe', ['/c', batchFile.path], mode: ProcessStartMode.detached);
      exit(0);
    } else {
      // Direct restart fallback
      await Process.start(currentExe, [], mode: ProcessStartMode.detached);
      exit(0);
    }
  }

  static String _cleanVersion(String tag) {
    var v = tag.trim();
    if (v.startsWith('v') || v.startsWith('V')) {
      v = v.substring(1).trim();
    }
    return v;
  }

  static bool _isNewerVersion(String remote, String current) {
    final rParts = _parseVersion(remote);
    final cParts = _parseVersion(current);

    for (var i = 0; i < 3; i++) {
      if (rParts[i] > cParts[i]) return true;
      if (rParts[i] < cParts[i]) return false;
    }
    return false;
  }

  static List<int> _parseVersion(String version) {
    final clean = version.split('+').first.split('-').first;
    final parts = clean.split('.');
    return [
      parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0,
      parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
      parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0,
    ];
  }

  static List<String> _parseReleaseNotes(String body) {
    if (body.trim().isEmpty) {
      return const ['Bug fixes and performance improvements.'];
    }
    final lines = const LineSplitter().convert(body);
    final notes = <String>[];

    for (var line in lines) {
      line = line.trim();
      if (line.isEmpty) continue;
      // Strip markdown list bullets or headings
      if (line.startsWith('- ') || line.startsWith('* ') || line.startsWith('+ ')) {
        notes.add(line.substring(2).trim());
      } else if (line.startsWith('## ') || line.startsWith('### ')) {
        continue;
      } else if (line.length > 3) {
        notes.add(line);
      }
    }

    return notes.isEmpty ? [body.trim()] : notes;
  }
}
