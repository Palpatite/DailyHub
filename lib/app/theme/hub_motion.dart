import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

class HubSpring extends Curve {
  const HubSpring({
    required this.ratio,
    required this.stiffness,
    required this.seconds,
  });

  final double ratio;
  final double stiffness;
  final double seconds;

  @override
  double transformInternal(double t) {
    final simulation = SpringSimulation(
      SpringDescription.withDampingRatio(
        mass: 1,
        stiffness: stiffness,
        ratio: ratio,
      ),
      0,
      1,
      0,
    );
    return simulation.x(t * seconds);
  }
}

class HubMotion {
  const HubMotion._();

  static const fast = Duration(milliseconds: 170);
  static const quick = Duration(milliseconds: 280);
  static const normal = Duration(milliseconds: 420);

  static const bouncy = HubSpring(
    ratio: 0.56,
    stiffness: 380,
    seconds: 0.52,
  );
  static const springy = HubSpring(
    ratio: 0.70,
    stiffness: 460,
    seconds: 0.38,
  );
  static const emphasized = Cubic(0.2, 0, 0, 1);

  static const cardRadius = 24.0;
  static const pillRadius = 20.0;
}
