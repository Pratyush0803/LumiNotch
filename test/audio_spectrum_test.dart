import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/features/media/data/audio_spectrum_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AudioSpectrumService Tests', () {
    test('AudioSpectrumService initializes and exposes spectrum listenable', () {
      final service = AudioSpectrumService.instance;
      expect(service.spectrum, isNotNull);
      expect(service.spectrum.value, isA<List<double>>());
    });
  });
}
