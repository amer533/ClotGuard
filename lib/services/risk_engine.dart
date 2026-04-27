// lib/services/risk_engine.dart
class RiskSnapshot {
  final int score;
  final String label;
  final String tip;
  const RiskSnapshot(this.score, this.label, this.tip);
}

class RiskEngine {
  /// score ∈ [0..100]
  static int compute({
    required Duration sedentaryStreak,
    required Duration threshold,
    required int sedentaryMinToday,
    required int activeMinToday,
    required int dailyGoal,
  }) {
    final double s1 =
        (sedentaryStreak.inSeconds /
                (threshold.inSeconds == 0 ? 1 : threshold.inSeconds))
            .clamp(0.0, 1.0);
    final double s2 = (sedentaryMinToday / 120.0).clamp(
      0.0,
      1.0,
    ); // 120د سقف آمن مبدئي
    final double lack = dailyGoal <= 0
        ? 0.0
        : 1.0 - (activeMinToday / dailyGoal);
    final double s3 = lack.clamp(0.0, 1.0);

    final int score = (100.0 * (0.5 * s1 + 0.3 * s2 + 0.2 * s3)).round();
    return score.clamp(0, 100);
  }

  static String label(int s) => s < 33 ? 'Low' : (s < 66 ? 'Medium' : 'High');

  static String tip(int s) {
    if (s < 33) return 'Keep microbreaks going 👟';
    if (s < 66) return 'Stand and walk 2–3 minutes now.';
    return 'High risk! Do 90s calf raises + short walk.';
  }

  static RiskSnapshot snapshot({
    required Duration sedentaryStreak,
    required Duration threshold,
    required int sedentaryMinToday,
    required int activeMinToday,
    required int dailyGoal,
  }) {
    final sc = compute(
      sedentaryStreak: sedentaryStreak,
      threshold: threshold,
      sedentaryMinToday: sedentaryMinToday,
      activeMinToday: activeMinToday,
      dailyGoal: dailyGoal,
    );
    return RiskSnapshot(sc, label(sc), tip(sc));
  }
}
