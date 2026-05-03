class ScoreResult {
  final double score;
  final String band;
  final String message;
  final String tip;

  // NLP-only fields — null when produced by the slider-based flow
  final List<String>? flaggedKeywords;
  final double? confidence;
  final String? sentiment;
  final String? emotion;
  final bool hasCrisisFlag;

  const ScoreResult({
    required this.score,
    required this.band,
    required this.message,
    required this.tip,
    this.flaggedKeywords,
    this.confidence,
    this.sentiment,
    this.emotion,
    this.hasCrisisFlag = false,
  });

  bool get isNlpBased => confidence != null;
}

class ScoringService {
  /// Derives a ScoreResult directly from a stored total score (0–100 NLP scale).
  ScoreResult fromTotalScore(int totalScore) {
    final s = totalScore.toDouble();
    final band = s <= 40 ? 'Low' : s <= 65 ? 'Moderate' : 'High';
    final msg = band == 'High'
        ? 'High risk — consider talking to a professional.'
        : band == 'Moderate'
            ? 'Moderate risk — small changes may help.'
            : 'Low risk — keep going!';
    final tip = band == 'High'
        ? 'Seek help from a counselor or healthcare provider.'
        : band == 'Moderate'
            ? 'Try small lifestyle changes and track progress.'
            : 'Keep maintaining your healthy habits!';
    return ScoreResult(score: s, band: band, message: msg, tip: tip);
  }

  ScoreResult compute(Map<String, double> answers) {
    final score = answers.values.fold(0.0, (a, b) => a + b);
    final band = score <= 15 ? 'Low' : score <= 25 ? 'Moderate' : 'High';
    final msg = band == 'High'
        ? 'High risk — consider talking to a professional.'
        : band == 'Moderate'
            ? 'Moderate risk — small changes may help.'
            : 'Low risk — keep going!';
    final tip = band == 'High'
        ? 'Seek help from a counselor or healthcare provider.'
        : band == 'Moderate'
            ? 'Try small lifestyle changes and track progress.'
            : 'Keep maintaining your healthy habits!';
    return ScoreResult(score: score, band: band, message: msg, tip: tip);
  }
}
