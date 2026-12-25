import 'package:daily_hub/app/theme/hub_motion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('HubMotion bouncy spring starts at 0, overshoots > 1, settles near 1', () {
    expect(HubMotion.bouncy.transform(0.0), closeTo(0.0, 0.001));
    expect(HubMotion.bouncy.transform(1.0), closeTo(1.0, 0.08));

    var peak = 0.0;
    for (var i = 1; i < 20; i++) {
      final value = HubMotion.bouncy.transform(i / 20);
      if (value > peak) peak = value;
    }
    expect(peak, greaterThan(1.02));
  });

  test('HubMotion exposes Streak-like durations and radii', () {
    expect(HubMotion.fast.inMilliseconds, lessThan(HubMotion.quick.inMilliseconds));
    expect(HubMotion.quick.inMilliseconds, lessThan(HubMotion.normal.inMilliseconds));
    expect(HubMotion.cardRadius, 24.0);
  });
}
