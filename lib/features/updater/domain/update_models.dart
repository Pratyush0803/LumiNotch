enum UpdateStatus {
  upToDate,
  checking,
  available,
  downloading,
  paused,
  ready,
  installing,
  installed,
  error,
}

class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.sizeBytes,
    this.notes = const [],
    this.downloadUrl = '',
    this.assetName = '',
    this.publishedAt,
  });

  final String version;
  final int sizeBytes;
  final List<String> notes;
  final String downloadUrl;
  final String assetName;
  final DateTime? publishedAt;

  String get formattedSize {
    if (sizeBytes <= 0) return 'Unknown size';
    const mb = 1024 * 1024;
    if (sizeBytes >= mb) {
      return '${(sizeBytes / mb).toStringAsFixed(1)} MB';
    }
    const kb = 1024;
    return '${(sizeBytes / kb).toStringAsFixed(0)} KB';
  }
}

/// One progress event while installing. [progress] is null when the installer
/// cannot report real progress (the UI then shows an indeterminate bar).
class InstallEvent {
  const InstallEvent(this.stage, [this.progress]);

  final String stage;
  final double? progress;
}

class UpdateState {
  const UpdateState({
    this.status = UpdateStatus.upToDate,
    this.info,
    this.downloadedBytes = 0,
    this.bytesPerSecond = 0,
    this.installProgress,
    this.installStage = '',
    this.error,
    this.lastChecked,
  });

  final UpdateStatus status;
  final UpdateInfo? info;
  final int downloadedBytes;
  final double bytesPerSecond;
  final double? installProgress;
  final String installStage;
  final String? error;
  final DateTime? lastChecked;

  /// 0.0 to 1.0
  double get downloadProgress {
    final total = info?.sizeBytes ?? 0;
    if (total == 0) return 0;
    return (downloadedBytes / total).clamp(0.0, 1.0).toDouble();
  }

  Duration? get eta {
    final total = info?.sizeBytes ?? 0;
    if (bytesPerSecond <= 0 || total == 0) return null;
    final remainingBytes = total - downloadedBytes;
    if (remainingBytes <= 0) return Duration.zero;
    return Duration(
      seconds: (remainingBytes / bytesPerSecond).ceil(),
    );
  }

  String get formattedSpeed {
    if (bytesPerSecond <= 0) return '';
    const mb = 1024 * 1024;
    if (bytesPerSecond >= mb) {
      return '${(bytesPerSecond / mb).toStringAsFixed(1)} MB/s';
    }
    const kb = 1024;
    return '${(bytesPerSecond / kb).toStringAsFixed(0)} KB/s';
  }

  UpdateState copyWith({
    UpdateStatus? status,
    UpdateInfo? info,
    int? downloadedBytes,
    double? bytesPerSecond,
    double? installProgress,
    String? installStage,
    String? error,
    DateTime? lastChecked,
    bool clearInfo = false,
    bool clearError = false,
    bool clearInstallProgress = false,
  }) {
    return UpdateState(
      status: status ?? this.status,
      info: clearInfo ? null : (info ?? this.info),
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      bytesPerSecond: bytesPerSecond ?? this.bytesPerSecond,
      installProgress: clearInstallProgress
          ? null
          : (installProgress ?? this.installProgress),
      installStage: installStage ?? this.installStage,
      error: clearError ? null : (error ?? this.error),
      lastChecked: lastChecked ?? this.lastChecked,
    );
  }
}
