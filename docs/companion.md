# LumiNotch desktop companion

Click the notch to open it. With no active media the first panel is Focus. The selected panel stays available for the rest of the session. Right-click for settings. Double-click the closed notch to tuck it away and double-click the sliver to restore it.

| Panel | How to use it |
| --- | --- |
| Music | Play, pause, skip, drag the timeline, or jump ten seconds. Speaker buttons adjust Windows output volume. Available commands depend on the media session. |
| Lyrics | Follow the current line or open floating lyrics. Online music lookup in Settings → Tools controls both lyrics and missing artwork. It defaults on as in earlier versions. Track metadata goes to LRCLIB and Apple’s search service. Turning it off prevents new requests. Existing cache entries remain. |
| Focus | Choose a duration or the stopwatch. Pause before changing modes. Enter adds a task. Click the running time in the closed notch to return. A finished timer stays visible until reset or restarted. The optional Windows sound is off by default. |
| Shelf | Drop up to 50 filesystem paths on the normal Windows notch. Drag one out to offer a copy or click to copy its path. A move or rename elsewhere can invalidate the reference. Clearing the shelf leaves every original intact. Optional expiry is measured from the last drop. |
| Agenda | Enter a local time and title, such as `16:30 Review`. Select a different day with the arrows. You can also import upcoming local or UTC timed events from the first .ics file on the shelf. Recurring, named-zone and all-day events are skipped. Reminders last for this session only. |
| Clips | Choose **Save clipboard** to read one item. Windows supports plain text up to 65,536 UTF-16 code units and uncompressed 24/32-bit DIB images up to 12 MiB each with a combined 24 MiB image budget. Search and pin locally. Click a result and paste in the destination app. The default limit is 20. Pins survive clearing unpinned items and lowering the limit. |
| System | Windows CPU, physical memory and system drive usage. CPU needs two samples. Closing this panel releases its two-second sampling timer. |

Automatic clipboard history is off by default. The switch in Settings → Tools applies to this session and stops when the notch is paused. Apps can mark clipboard entries as excluded, but unmarked secrets may still appear. Keep history off when handling sensitive information.

In Settings → Notch, **Liquid Glass** applies a refraction shader to the attached notch. The image source is the album cover and local lighting texture. No desktop capture is involved. The original Glass preference selects this style automatically. Liquid Island remains the separate floating shape.

Search and task fields request keyboard focus on click. With the panel focused, Ctrl + number selects a tab in display order and Escape collapses it. These are local shortcuts. Tasks, clipboard selections, file references and timers live in process memory and clear on quit. Preferences use the existing shared preferences store.

## Design research

These observations come from published documentation and release notes. They do not establish comparative CPU or memory measurements.

- [NotchNook](https://lo.cafe/changelog/) documents fixes for hover boundaries, preview costs and multi-display resource use. LumiNotch mounts only the current settings page and starts animated picker previews on hover.
- [Boring Notch](https://github.com/TheBoredTeam/boring.notch) combines a music surface with desktop utilities. [Atoll](https://github.com/Atoll-Labs/Atoll) describes its file dock and calendar lineage, along with richer gestures, per-feature switches and keyboard controls. Visible tabs make the same essentials discoverable with an ordinary mouse.
- [Alcove coverage](https://egemertbalcik.com/notes/best-notch-apps-mac/) describes configurable HUDs, notifications and lock-screen widgets. The comparison author also develops a competing product. [DynamicLake](https://www.dynamiclake.com/) emphasizes live activities and timers. For LumiNotch, a persistent timer badge avoids a second desktop notification stream.
- [Blobi](https://blobi.space/) pairs a timer with tasks on Windows. This is useful even with no music playing. A short session list avoids a separate account or background sync.

## Engineering and release checks

The shell owns the native window geometry and switches between the normal notch and full-display hit-tested overlays. Companion state is in Riverpod. The Windows runner handles filesystem drops, copy-only shell drags, output volume commands and editor activation. The visualizer requests WASAPI bands only while a playing painter listens. The artwork cache is capped at 32 entries and 8 MiB of encoded data.

Run `flutter analyze`, `flutter test` and `flutter build windows --release`. The shell test uses simulated display and window channels. It cannot establish that Explorer or a particular media player accepts a native operation.

For a native smoke test, build with `flutter build windows --debug --target=test/windows_smoke.dart` and run the debug executable with `--multi-instance`. This separate test entry point starts the real shell with in-memory preferences, sends a synthetic drop to its Dart callback, checks that the window grows, reads native memory and disk counters, and quits through the tray service. Exit code 0 indicates success. Rebuild with `flutter build windows --debug --target=lib/main.dart` afterward to restore the normal debug executable.

Before distribution, exercise real Explorer drops, drag cancellation, unplugging a display, mixed DPI, sleep and resume, media session changes, keyboard focus return and tray quit on both Windows 10 and 11. Compare idle, playback, Settings and System CPU and working set over several minutes. Check that the process exits and audio capture stops. Display selection appears in General when multiple monitors are connected. Changes take effect after closing overlays. A disconnected display falls back to the primary display. The Linux runner lacks the Windows integrations.
