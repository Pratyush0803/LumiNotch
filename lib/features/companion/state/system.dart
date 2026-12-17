import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:win32/win32.dart';

typedef Usage = ({double? cpu, double? ram, double? disk, String drive});

// Native resources live for one sample. No timer survives the last viewer.
final usageProvider = StreamProvider.autoDispose<Usage>((ref) {
  final stream = StreamController<Usage>();
  int? previousTotal, previousIdle;
  final drive = Platform.environment['SystemDrive'] ?? 'C:';
  void sample() {
    try {
      stream.add(using((arena) {
        final times = arena<Uint64>(3);
        final memory = arena<MEMORYSTATUSEX>();
        memory.ref.dwLength = sizeOf<MEMORYSTATUSEX>();
        final disk = arena<Uint64>(2);
        double? cpu, ram, storage;
        if (GetSystemTimes(
                times.cast(), (times + 1).cast(), (times + 2).cast()) !=
            0) {
          final total = times[1] + times[2];
          if (previousTotal != null && total > previousTotal!) {
            cpu = (1 - (times[0] - previousIdle!) / (total - previousTotal!))
                .clamp(0.0, 1.0);
          }
          previousTotal = total;
          previousIdle = times[0];
        }
        if (GlobalMemoryStatusEx(memory) != 0) {
          ram = memory.ref.dwMemoryLoad / 100;
        }
        if (GetDiskFreeSpaceEx('$drive\\'.toNativeUtf16(allocator: arena),
                    nullptr, disk, disk + 1) !=
                0 &&
            disk[0] > 0) {
          storage = 1 - disk[1] / disk[0];
        }
        return (cpu: cpu, ram: ram, disk: storage, drive: drive);
      }));
    } catch (e, st) {
      stream.addError(e, st);
    }
  }

  sample();
  final timer = Timer.periodic(const Duration(seconds: 2), (_) => sample());
  ref.onDispose(() {
    timer.cancel();
    stream.close();
  });
  return stream.stream;
});
