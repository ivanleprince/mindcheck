// lib/screens/feedback_screen.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/scoring_service.dart';
import '../models/assessment.dart';
import '../services/storage_service.dart';
import 'package:provider/provider.dart';

class FeedbackScreen extends StatelessWidget {
  const FeedbackScreen({super.key});

  static const _primaryBlue = Color(0xFF2196F3);
  static const _deepBlue = Color(0xFF1A237E);

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>? ??
            {};
    final ScoreResult result = args['result'] as ScoreResult;
    final Assessment? assessment = args['assessment'] as Assessment?;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        centerTitle: true,
        title: const Text(
          'Assessment Summary',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () =>
              Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false),
        ),
      ),
      body: Stack(children: [
        Container(
          height: double.infinity,
          width: double.infinity,
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/images/sky_bg.jpg'),
              fit: BoxFit.cover,
            ),
          ),
        ),
        Container(color: Colors.black.withValues(alpha: 0.15)),
        SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            child: Column(children: [
              const SizedBox(height: 20),

              // Crisis banner
              if (result.hasCrisisFlag) _CrisisBanner(),

              _buildScoreGauge(result.score),

              const SizedBox(height: 32),

              // Main result card
              _GlassCard(
                child: Column(children: [
                  _BandBadge(band: result.band, isNlp: result.isNlpBased),
                  const SizedBox(height: 18),
                  Text(
                    result.message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      color: _deepBlue,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Divider(),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lightbulb_rounded,
                          color: Colors.orangeAccent),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Recommendation: ${result.tip}',
                          style: TextStyle(
                            color: _deepBlue.withValues(alpha: 0.72),
                            height: 1.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ]),
              ),

              // NLP insights (only when AI analysis was used)
              if (result.isNlpBased) ...[
                const SizedBox(height: 18),
                _NlpInsightsCard(result: result),
              ],

              const SizedBox(height: 32),

              // Save & Finish
              SizedBox(
                width: double.infinity,
                height: 58,
                child: ElevatedButton(
                  onPressed: () async {
                    if (assessment != null) {
                      final storage =
                          Provider.of<StorageService>(context, listen: false);
                      await storage.saveAssessment(assessment);
                    }
                    if (context.mounted) {
                      Navigator.pushNamedAndRemoveUntil(
                          context, '/home', (_) => false);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _primaryBlue,
                    elevation: 5,
                    shadowColor: Colors.black.withValues(alpha: 0.3),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                  child: const Text('Save & Finish',
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                ),
              ),

              const SizedBox(height: 14),

              TextButton(
                onPressed: () => _showEmergencyDialog(context),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'I need immediate help',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      shadows: [Shadow(color: Colors.red, blurRadius: 10)],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _buildScoreGauge(double score) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          height: 180,
          width: 180,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.2),
                blurRadius: 40,
                spreadRadius: 5,
              )
            ],
          ),
        ),
        SizedBox(
          height: 180,
          width: 180,
          child: CircularProgressIndicator(
            value: (score / 100).clamp(0.0, 1.0),
            strokeWidth: 14,
            backgroundColor: Colors.white.withValues(alpha: 0.2),
            color: Colors.white,
            strokeCap: StrokeCap.round,
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              score.toStringAsFixed(0),
              style: const TextStyle(
                fontSize: 54,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                shadows: [Shadow(color: Colors.black26, blurRadius: 10)],
              ),
            ),
            const Text(
              'Risk Score',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _showEmergencyDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(children: [
          Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
          SizedBox(width: 10),
          Text('Immediate Help'),
        ]),
        content: const Text(
          'If you are in immediate danger or experiencing a crisis, '
          'please call your local emergency services or a crisis hotline immediately.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it',
                style: TextStyle(fontWeight: FontWeight.bold)),
          )
        ],
      ),
    );
  }
}

// ─── Reusable sub-widgets ───────────────────────────────────────────────────

class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.87),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _BandBadge extends StatelessWidget {
  const _BandBadge({required this.band, required this.isNlp});
  final String band;
  final bool isNlp;

  @override
  Widget build(BuildContext context) {
    final bandColor = band == 'High'
        ? Colors.red.shade400
        : band == 'Moderate'
            ? Colors.orange.shade400
            : Colors.green.shade500;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: bandColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: bandColor.withValues(alpha: 0.4)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
              band == 'High'
                  ? Icons.warning_rounded
                  : band == 'Moderate'
                      ? Icons.info_outline_rounded
                      : Icons.check_circle_outline_rounded,
              color: bandColor,
              size: 16,
            ),
            const SizedBox(width: 6),
            Text(
              band.toUpperCase(),
              style: TextStyle(
                  color: bandColor,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                  fontSize: 13),
            ),
          ]),
        ),
        if (isNlp) ...[
          const SizedBox(width: 8),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF2196F3).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.psychology_rounded,
                  color: Color(0xFF2196F3), size: 14),
              SizedBox(width: 4),
              Text(
                'AI',
                style: TextStyle(
                    color: Color(0xFF2196F3),
                    fontWeight: FontWeight.bold,
                    fontSize: 11),
              ),
            ]),
          ),
        ],
      ],
    );
  }
}

class _CrisisBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade600.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(children: [
        Icon(Icons.warning_rounded, color: Colors.white),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            'Concerning phrases were detected in your responses. '
            'Please reach out to a crisis helpline or emergency services.',
            style:
                TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }
}

class _NlpInsightsCard extends StatelessWidget {
  const _NlpInsightsCard({required this.result});
  final ScoreResult result;

  static const _deepBlue = Color(0xFF1A237E);
  static const _primaryBlue = Color(0xFF2196F3);

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header
        Row(children: [
          const Icon(Icons.psychology_rounded, color: _primaryBlue, size: 20),
          const SizedBox(width: 8),
          const Text(
            'AI Insights',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: _deepBlue,
            ),
          ),
          const Spacer(),
          if (result.emotion != null) _EmotionChip(emotion: result.emotion!),
        ]),
        const SizedBox(height: 16),

        // Confidence bar
        if (result.confidence != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Confidence',
                  style: TextStyle(
                      color: _deepBlue.withValues(alpha: 0.65),
                      fontSize: 12,
                      fontWeight: FontWeight.w500)),
              Text('${(result.confidence! * 100).toInt()}%',
                  style: const TextStyle(
                      color: _primaryBlue,
                      fontSize: 12,
                      fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: result.confidence!,
              minHeight: 7,
              backgroundColor: _primaryBlue.withValues(alpha: 0.12),
              color: _primaryBlue,
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Sentiment indicator
        if (result.sentiment != null) ...[
          Row(children: [
            Icon(
              result.sentiment == 'positive'
                  ? Icons.sentiment_satisfied_alt_rounded
                  : result.sentiment == 'negative'
                      ? Icons.sentiment_very_dissatisfied_rounded
                      : Icons.sentiment_neutral_rounded,
              color: result.sentiment == 'positive'
                  ? Colors.green
                  : result.sentiment == 'negative'
                      ? Colors.red.shade400
                      : Colors.orange,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              'Overall tone: ${result.sentiment}',
              style: TextStyle(
                  color: _deepBlue.withValues(alpha: 0.75),
                  fontSize: 13,
                  fontWeight: FontWeight.w500),
            ),
          ]),
          const SizedBox(height: 14),
        ],

        // Flagged keywords
        if (result.flaggedKeywords != null &&
            result.flaggedKeywords!.isNotEmpty) ...[
          const Divider(height: 1),
          const SizedBox(height: 14),
          Text(
            'Detected signals',
            style: TextStyle(
                color: _deepBlue.withValues(alpha: 0.65),
                fontSize: 12,
                fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: result.flaggedKeywords!
                .map((kw) => _KeywordChip(keyword: kw))
                .toList(),
          ),
        ],
      ]),
    );
  }
}

class _EmotionChip extends StatelessWidget {
  const _EmotionChip({required this.emotion});
  final String emotion;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (emotion) {
      'crisis' => ('Crisis', Colors.red.shade600, Icons.crisis_alert_rounded),
      'at_risk' => ('At Risk', Colors.orange.shade700, Icons.warning_rounded),
      'depressed' => ('Low Mood', Colors.purple.shade400, Icons.cloud_rounded),
      'anxious' => ('Anxious', Colors.amber.shade700, Icons.bolt_rounded),
      'mild_distress' => (
          'Mild Distress',
          Colors.orange.shade400,
          Icons.sentiment_dissatisfied_rounded
        ),
      _ => ('Calm', Colors.green.shade500, Icons.spa_rounded),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 14),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                color: color, fontSize: 11, fontWeight: FontWeight.bold)),
      ]),
    );
  }
}

class _KeywordChip extends StatelessWidget {
  const _KeywordChip({required this.keyword});
  final String keyword;

  static const _crisis = {
    'suicide', 'suicidal', 'kill myself', 'end my life', 'want to die',
    'hurt myself', 'self harm', 'overdose', 'end it all', 'not worth living',
  };
  static const _substance = {
    'relapse', 'drinking', 'alcohol', 'drunk', 'drugs', 'binge',
    'cravings', 'withdrawal', 'blackout', 'wasted', 'pills',
  };

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color text;
    if (_crisis.contains(keyword)) {
      bg = Colors.red.shade50;
      text = Colors.red.shade700;
    } else if (_substance.contains(keyword)) {
      bg = Colors.orange.shade50;
      text = Colors.orange.shade800;
    } else {
      bg = const Color(0xFFE3F2FD);
      text = const Color(0xFF1565C0);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(keyword,
          style:
              TextStyle(color: text, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}
