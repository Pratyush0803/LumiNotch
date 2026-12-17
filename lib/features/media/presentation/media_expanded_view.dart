import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dart:io';
import '../../../core/window/window_service.dart';
import 'package:flutter/services.dart';
import '../../companion/state/session.dart';
import '../../companion/presentation/agenda_panel.dart';
import '../../companion/presentation/focus_panel.dart';
import '../../companion/presentation/system_panel.dart';
import '../../companion/presentation/stash_panel.dart';
import '../../../core/theme/app_theme.dart';

import '../../lyrics/presentation/lyrics_view.dart';
import '../../settings/state/settings_notifier.dart';
import '../data/audio_spectrum_service.dart';
import '../domain/media_state.dart';
import '../state/media_notifier.dart';
import 'audio_visualizer.dart';
import 'media_progress_bar.dart';
import 'music_banner.dart';

class _MediaHint extends StatelessWidget {
  const _MediaHint({required this.lyrics});
  final bool lyrics;
  @override
  Widget build(BuildContext context) => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(lyrics ? Icons.lyrics_outlined : Icons.headphones_rounded,
            size: 28, color: Colors.white70),
        const SizedBox(height: 10),
        Text(lyrics ? 'Lyrics follow your music' : 'Nothing playing',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 5),
        Text(
            lyrics
                ? 'Play a song to see available lyrics.'
                : 'Start playback in a compatible app to control it here.',
            style: const TextStyle(fontSize: 12, color: Colors.white70))
      ]));
}

class MediaExpandedView extends ConsumerWidget {
  final MediaState media;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onOpenSettings;
  final VoidCallback onCollapse;
  final VoidCallback onToggleFloatingLyrics;

  const MediaExpandedView({
    super.key,
    required this.media,
    required this.onTogglePlayPause,
    required this.onNext,
    required this.onPrevious,
    required this.onSeek,
    required this.onOpenSettings,
    required this.onCollapse,
    required this.onToggleFloatingLyrics,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final accent = AppColors.resolveAccent(
        dominantColor: media.dominantColor, accentMode: settings.accentMode);
    final selected = ref.watch(workspaceProvider) ??
        (media.hasMedia ? Workspace.player : Workspace.focus);
    final tabs = {
      Workspace.player: ('Music', Icons.album_outlined),
      Workspace.lyrics: ('Lyrics', Icons.lyrics_outlined),
      Workspace.focus: ('Focus', Icons.timer_outlined),
      if (Platform.isWindows) Workspace.shelf: ('Shelf', Icons.folder_outlined),
      Workspace.clips: ('Clips', Icons.content_paste_rounded),
      if (Platform.isWindows) Workspace.system: ('System', Icons.memory),
      Workspace.agenda: ('Agenda', Icons.today_outlined)
    };
    final duration =
        settings.reduceMotion || MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180);
    void select(Workspace tab) =>
        ref.read(workspaceProvider.notifier).state = tab;
    return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): onCollapse,
          for (final (i, tab) in tabs.keys.indexed)
            SingleActivator(
                LogicalKeyboardKey(LogicalKeyboardKey.digit1.keyId + i),
                control: true): () => select(tab),
        },
        child: Focus(
            autofocus: true,
            child: Container(
                decoration: BoxDecoration(
                    gradient: RadialGradient(
                        center: const Alignment(-.82, -1.3),
                        radius: 1.55,
                        colors: [
                      accent.withValues(alpha: .14),
                      accent.withValues(alpha: 0)
                    ])),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(children: [
                              for (final entry in tabs.entries)
                                Semantics(
                                    selected: selected == entry.key,
                                    child: TextButton.icon(
                                        style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7),
                                            minimumSize: const Size(0, 36),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            backgroundColor: selected == entry.key
                                                ? accent.withValues(alpha: .18)
                                                : Colors.transparent,
                                            foregroundColor: selected == entry.key
                                                ? Colors.white
                                                : Colors.white60),
                                        onPressed: () => select(entry.key),
                                        icon: entry.key != selected
                                            ? null
                                            : Icon(entry.value.$2,
                                                size: 16,
                                                color: entry.key == selected
                                                    ? accent
                                                    : null),
                                        label: Text(entry.value.$1,
                                            style:
                                                const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))))
                            ]))),
                    IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Settings',
                        onPressed: onOpenSettings,
                        icon: const Icon(Icons.tune_rounded, size: 18)),
                    IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Collapse',
                        onPressed: onCollapse,
                        icon: const Icon(Icons.keyboard_arrow_up_rounded,
                            size: 20)),
                  ]),
                  const Divider(height: 8, color: Colors.white12),
                  Expanded(
                      child: AnimatedSwitcher(
                          duration: duration,
                          switchInCurve: Curves.easeOutCubic,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                      position: Tween(
                                              begin: const Offset(0, .05),
                                              end: Offset.zero)
                                          .animate(animation),
                                      child: child)),
                          child: KeyedSubtree(
                              key: ValueKey(selected),
                              child: switch (selected) {
                                Workspace.player => media.hasMedia
                                    ? _buildPlayerView(accent)
                                    : const _MediaHint(lyrics: false),
                                Workspace.lyrics => !media.hasMedia
                                    ? const _MediaHint(lyrics: true)
                                    : LyricsView(
                                        accentColor: accent,
                                        onToggleFloatingLyrics:
                                            onToggleFloatingLyrics),
                                Workspace.focus => FocusPanel(accent),
                                Workspace.agenda => const AgendaPanel(),
                                Workspace.system => SystemPanel(accent),
                                Workspace.shelf ||
                                Workspace.clips =>
                                  StashPanel(
                                      files: selected == Workspace.shelf),
                              })))
                ]))));
  }

  Widget _jump(int delta) => Consumer(
      builder: (context, ref, child) => IconButton(
          tooltip: delta < 0 ? 'Back 10 seconds' : 'Forward 10 seconds',
          icon: Icon(delta < 0 ? Icons.replay_10 : Icons.forward_10, size: 19),
          onPressed: media.duration <= Duration.zero
              ? null
              : () {
                  final target =
                      ref.read(positionProvider) + Duration(seconds: delta);
                  onSeek(Duration(
                      milliseconds: target.inMilliseconds
                          .clamp(0, media.duration.inMilliseconds)));
                }));

  Widget _buildPlayerView(Color accent) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Album art banner with ambient glow
        MusicBanner(
          size: 108,
          media: media,
          borderRadius: BorderRadius.circular(10),
          showGlow: true,
        ),
        const SizedBox(width: 14),
        // Details & controls safely wrapped with LayoutBuilder & FittedBox
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              media.title.isNotEmpty
                                  ? media.title
                                  : 'No Media Playing',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Consumer(
                            builder: (context, ref, _) => AudioVisualizer(
                              isPlaying: media.isPlaying,
                              barColor: accent,
                              height: 13,
                              barWidth: 2.2,
                              style: ref.watch(settingsProvider
                                  .select((s) => s.visualizerStyle)),
                              spectrum: AudioSpectrumService.instance.spectrum,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        media.artist.isNotEmpty
                            ? (media.album.isNotEmpty
                                ? '${media.artist} — ${media.album}'
                                : media.artist)
                            : media.album.isNotEmpty
                                ? media.album
                                : 'Now playing',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Only this subtree rebuilds on position ticks.
                      Consumer(
                        builder: (context, ref, _) {
                          final position = ref.watch(positionProvider);
                          return MediaProgressBar(
                            position: position,
                            duration: media.duration,
                            accentColor: accent,
                            onSeek: onSeek,
                          );
                        },
                      ),
                      const SizedBox(height: 4),
                      // Keep all seven controls within the media column.
                      IconButtonTheme(
                          data: IconButtonThemeData(
                              style: IconButton.styleFrom(
                                  visualDensity: VisualDensity.compact)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (Platform.isWindows)
                                IconButton(
                                    tooltip: 'Volume down',
                                    onPressed: () =>
                                        WindowService.volume(up: false),
                                    icon: const Icon(Icons.volume_down_outlined,
                                        size: 18)),
                              _jump(-10),
                              IconButton(
                                tooltip: "Previous track",
                                icon: const Icon(Icons.skip_previous_rounded),
                                iconSize: 22,
                                color: Colors.white,
                                splashRadius: 16,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                    minWidth: 28, minHeight: 28),
                                onPressed: onPrevious,
                              ),
                              IconButton.filled(
                                tooltip: media.isPlaying ? 'Pause' : 'Play',
                                style: IconButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor: Colors.black),
                                onPressed: onTogglePlayPause,
                                icon: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 150),
                                    child: Icon(
                                        media.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        key: ValueKey(media.isPlaying))),
                              ),
                              IconButton(
                                tooltip: "Next track",
                                icon: const Icon(Icons.skip_next_rounded),
                                iconSize: 22,
                                color: Colors.white,
                                splashRadius: 16,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                    minWidth: 28, minHeight: 28),
                                onPressed: onNext,
                              ),
                              _jump(10),
                              if (Platform.isWindows)
                                IconButton(
                                    tooltip: 'Volume up',
                                    onPressed: () =>
                                        WindowService.volume(up: true),
                                    icon: const Icon(Icons.volume_up_outlined,
                                        size: 18)),
                            ],
                          )),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
