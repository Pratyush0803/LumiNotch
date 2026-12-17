import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/features/notch/presentation/notch_style.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NotchStyle Tests', () {
    test('NotchStyle.fromName parses known styles and falls back to classic',
        () {
      expect(NotchStyle.fromName('classic'), equals(NotchStyle.classic));
      expect(NotchStyle.fromName('island'), equals(NotchStyle.island));
      expect(NotchStyle.fromName('islandMesh'), equals(NotchStyle.islandMesh));
      expect(NotchStyle.fromName('slim'), equals(NotchStyle.slim));
      expect(
          NotchStyle.fromName('liquidGlass'), equals(NotchStyle.liquidGlass));
      expect(NotchStyle.fromName('glass'), equals(NotchStyle.liquidGlass));
      expect(NotchStyle.fromName('mesh'), equals(NotchStyle.mesh));
      expect(NotchStyle.fromName('outline'), equals(NotchStyle.outline));
      expect(NotchStyle.fromName('liquidGlassIsland'),
          equals(NotchStyle.liquidGlassIsland));
      expect(NotchStyle.fromName('unknown'), equals(NotchStyle.classic));
      expect(NotchStyle.fromName(null), equals(NotchStyle.classic));
    });

    test('NotchStyle labels are user friendly', () {
      expect(NotchStyle.classic.label, equals('Classic'));
      expect(NotchStyle.island.label, equals('Island'));
      expect(NotchStyle.islandMesh.label, equals('Artwork Island'));
      expect(NotchStyle.slim.label, equals('Slim'));
      expect(NotchStyle.liquidGlass.label, equals('Liquid Glass'));
      expect(NotchStyle.mesh.label, equals('Artwork'));
      expect(NotchStyle.outline.label, equals('Outline'));
      expect(NotchStyle.liquidGlassIsland.label, equals('Liquid Island'));
    });
  });
}
