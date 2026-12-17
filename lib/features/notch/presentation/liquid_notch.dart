import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// The Windows compositor is outside Flutter's scene. Provide a local texture
/// for the lens, so it never needs screen capture or a continuously running tick.
class LiquidNotch extends StatefulWidget {
  const LiquidNotch(
      {super.key,
      required this.wing,
      required this.radius,
      required this.scale,
      required this.accent,
      required this.child,
      this.artwork});
  final double wing, radius, scale;
  final Color accent;
  final Uint8List? artwork;
  final Widget child;

  @override
  State<LiquidNotch> createState() => _LiquidNotchState();
}

class _LiquidNotchState extends State<LiquidNotch> {
  static final _program =
      ui.FragmentProgram.fromAsset('shaders/notch_glass.frag');
  final _light = ValueNotifier<Offset?>(null);
  ui.FragmentShader? _shader;
  late ui.Image _scene;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scene = _environment();
    _loadArtwork();
    _loadShader();
  }

  Future<void> _loadShader() async {
    try {
      final program = await _program;
      if (!mounted) return;
      final shader = program.fragmentShader()
        ..setImageSampler(0, _scene, filterQuality: FilterQuality.low);
      setState(() => _shader = shader);
    } catch (error) {
      debugPrint('[LiquidNotch] Shader unavailable: $error');
    }
  }

  // Low-resolution texture supplies diffuse, softly focused illumination.
  // Only this texture is warped. Text and hit targets remain pixel sharp.
  ui.Image _environment([ui.Image? art]) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const rect = Rect.fromLTWH(0, 0, 128, 64);
    canvas.drawColor(const Color(0xff101622), BlendMode.src);
    if (art != null) {
      canvas.drawImageRect(
          art,
          Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
          rect,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..color = const Color(0x66ffffff)
            ..imageFilter = ui.ImageFilter.blur(
                sigmaX: 5, sigmaY: 5, tileMode: TileMode.clamp));
    }
    void spot(Offset at, double radius, Color hue) {
      canvas.drawRect(
          rect,
          Paint()
            ..shader = ui.Gradient.radial(
                at, radius, [hue, hue.withValues(alpha: 0)]));
    }

    spot(const Offset(12, -14), 72, widget.accent.withValues(alpha: .38));
    spot(const Offset(115, 75), 59, const Color(0x915578bc));
    spot(const Offset(75, 63), 20, const Color(0x6054dbe6));
    spot(const Offset(22, 14), 24, const Color(0x35d5ebff));
    // A broad light source behind the lens makes the edge displacement
    // visible even without album art.
    canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(
              const Offset(0, 0), const Offset(106, 48), const [
            Color(0x00c5d9ff),
            Color(0x28c5d9ff),
            Color(0x00c5d9ff),
            Color(0x00c5d9ff),
            Color(0x1db6ebff),
            Color(0x00b6ebff)
          ], const [
            0,
            .17,
            .23,
            .70,
            .89,
            1
          ]));
    final picture = recorder.endRecording();
    final result = picture.toImageSync(128, 64);
    picture.dispose();
    return result;
  }

  void _replace(ui.Image next) {
    final previous = _scene;
    _scene = next;
    _shader?.setImageSampler(0, next, filterQuality: FilterQuality.low);
    previous.dispose();
  }

  Future<void> _loadArtwork() async {
    final generation = ++_generation;
    final bytes = widget.artwork;
    if (bytes == null || bytes.isEmpty) return;
    ui.Codec? codec;
    ui.Image? frame;
    try {
      codec = await ui.instantiateImageCodec(bytes,
          targetWidth: 64, targetHeight: 32);
      if (!mounted || generation != _generation) return;
      frame = (await codec.getNextFrame()).image;
      if (!mounted || generation != _generation) return;
      final next = _environment(frame);
      setState(() => _replace(next));
    } catch (_) {
      // Missing or invalid cover art leaves the default scene intact.
    } finally {
      frame?.dispose();
      codec?.dispose();
    }
  }

  @override
  void didUpdateWidget(LiquidNotch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.artwork != oldWidget.artwork ||
        widget.accent != oldWidget.accent) {
      _replace(_environment());
      _loadArtwork();
    }
  }

  @override
  void dispose() {
    _light.dispose();
    _shader?.dispose();
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    return MouseRegion(
        onHover: MediaQuery.disableAnimationsOf(context)
            ? null
            : (event) => _light.value = event.localPosition,
        onExit: (_) => _light.value = null,
        child: Stack(fit: StackFit.expand, children: [
          RepaintBoundary(
              child: shader == null
                  ? const ColoredBox(color: Colors.black)
                  : CustomPaint(
                      painter: _LensPainter(shader, _scene, _light, widget.wing,
                          widget.radius, widget.scale))),
          widget.child,
        ]));
  }
}

class _LensPainter extends CustomPainter {
  _LensPainter(
      this.shader, this.scene, this.light, this.wing, this.radius, this.scale)
      : super(repaint: light);
  final ui.FragmentShader shader;
  final ui.Image scene;
  final ValueNotifier<Offset?> light;
  final double wing, radius, scale;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final at = light.value ?? Offset(size.width * .22, -size.height * .45);
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, wing)
      ..setFloat(3, radius)
      ..setFloat(4, at.dx)
      ..setFloat(5, at.dy)
      ..setFloat(6, scale);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_LensPainter old) =>
      scene != old.scene ||
      wing != old.wing ||
      radius != old.radius ||
      scale != old.scale ||
      shader != old.shader;
}
