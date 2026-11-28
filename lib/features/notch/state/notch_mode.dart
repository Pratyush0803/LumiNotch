/// Visual modes of the Notch overlay.
enum NotchMode {
  /// Closed notch resting at top of screen (idle pill or richer pill with slots).
  idle,

  /// Hidden thin sliver at top edge (double-tap to hide/show).
  hidden,

  /// Hover peek: widens to display current playing lyric line + visualizer.
  hoverPeek,

  /// Compact alert/status banner (e.g. 2.5s battery HUD on plug/unplug).
  compact,

  /// Full media view (playback controls + synced lyrics column).
  expandedMedia,

  /// Settings and multi-tab overlay panel.
  largePanel,
}
