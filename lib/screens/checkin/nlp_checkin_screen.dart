import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/api_service.dart';
import '../../services/scoring_service.dart';
import '../../services/storage_service.dart';
import '../../services/user_service.dart';
import '../../models/assessment.dart';

class NlpCheckinScreen extends StatefulWidget {
  const NlpCheckinScreen({super.key});

  @override
  State<NlpCheckinScreen> createState() => _NlpCheckinScreenState();
}

class _NlpCheckinScreenState extends State<NlpCheckinScreen>
    with TickerProviderStateMixin {
  static const _primaryBlue = Color(0xFF2196F3);
  static const _deepBlue = Color(0xFF1A237E);

  final PageController _pc = PageController();
  final TextEditingController _notesCtrl = TextEditingController();
  final Map<String, TextEditingController> _answerCtrl = {};

  List<Map<String, dynamic>> _questions = [];
  bool _loading = true;
  bool _analyzing = false;
  int _step = 0;

  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;
  late AnimationController _progressCtrl;
  late Animation<double> _progressAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _pulseAnim =
        Tween<double>(begin: 0.92, end: 1.08).animate(CurvedAnimation(
      parent: _pulseCtrl,
      curve: Curves.easeInOut,
    ));
    _progressCtrl = AnimationController(
        vsync: this, duration: const Duration(seconds: 4));
    _progressAnim = Tween<double>(begin: 0, end: 0.92).animate(CurvedAnimation(
      parent: _progressCtrl,
      curve: Curves.easeOut,
    ));
    _loadQuestions();
  }

  @override
  void dispose() {
    _pc.dispose();
    _notesCtrl.dispose();
    for (final c in _answerCtrl.values) {
      c.dispose();
    }
    _pulseCtrl.dispose();
    _progressCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    try {
      final api = Provider.of<ApiService>(context, listen: false);
      final questions = await api.getQuestions();
      if (!mounted) return;
      if (questions.isEmpty) {
        setState(() => _loading = false);
        return;
      }
      setState(() {
        _questions = questions;
        for (final q in questions) {
          final text = (q['text'] ?? q['question'] ?? '') as String;
          _answerCtrl[text] = TextEditingController();
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load questions: $e')),
      );
    }
  }

  void _next() {
    final totalSteps = _questions.length + 1;
    if (_step < totalSteps - 1) {
      _pc.nextPage(
          duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
    } else {
      _submit();
    }
  }

  Future<void> _submit() async {
    setState(() => _analyzing = true);
    _progressCtrl.forward();

    final answers = <String, String>{};
    final questionIds = <String, int>{};
    for (final q in _questions) {
      final text = (q['text'] ?? q['question'] ?? '') as String;
      answers[text] = _answerCtrl[text]?.text.trim() ?? '';
      questionIds[text] = q['id'] as int;
    }

    try {
      final api = Provider.of<ApiService>(context, listen: false);
      final nlp = await api.analyzeTextAssessment(
        answers: answers,
        notes: _notesCtrl.text,
        questionIds: questionIds,
      );
      if (!mounted) return;

      final result = ScoreResult(
        score: (nlp['score'] as num).toDouble(),
        band: nlp['risk_band'] as String,
        message: nlp['analysis_message'] as String,
        tip: nlp['tip'] as String,
        flaggedKeywords: List<String>.from(nlp['flagged_keywords'] ?? []),
        confidence: (nlp['confidence'] as num).toDouble(),
        sentiment: nlp['sentiment'] as String?,
        emotion: nlp['emotion'] as String?,
        hasCrisisFlag: nlp['has_crisis_flag'] as bool? ?? false,
      );

      // Persist updated streak so dashboard shows it immediately
      final newStreak = nlp['current_streak'] as int? ?? 0;
      if (mounted) {
        await Provider.of<UserService>(context, listen: false).saveStreak(newStreak);
      }

      // Save locally
      final assessment = Assessment(
        id: DateTime.now().millisecondsSinceEpoch,
        answers: {},
        totalScore: result.score.toInt(),
        takenAt: DateTime.now(),
        notes: _notesCtrl.text,
      );
      if (mounted) {
        final storage = Provider.of<StorageService>(context, listen: false);
        await storage.saveAssessment(assessment);
      }
      if (!mounted) return;

      if (result.hasCrisisFlag) await _showCrisisDialog();
      if (!mounted) return;

      Navigator.pushReplacementNamed(context, '/feedback', arguments: {
        'result': result,
        'assessment': assessment,
      });
    } catch (e) {
      if (!mounted) return;
      _progressCtrl.reset();
      setState(() => _analyzing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Analysis failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showCrisisDialog() {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.red.shade50,
        title: const Row(children: [
          Icon(Icons.warning_rounded, color: Colors.redAccent, size: 28),
          SizedBox(width: 10),
          Text("We're concerned about you",
              style: TextStyle(fontSize: 18, color: Colors.redAccent)),
        ]),
        content: const Text(
          'Some of your answers suggest you may be in significant distress.\n\n'
          'Please reach out to a crisis helpline or emergency services immediately.\n\n'
          'You are not alone, and help is available right now.',
          style: TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('I understand — continue',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: _primaryBlue)),
      );
    }

    final totalSteps = _questions.length + 1;

    return Stack(
      children: [
        Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            elevation: 0,
            backgroundColor: Colors.transparent,
            leading: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () =>
                  Navigator.pushReplacementNamed(context, '/home'),
            ),
            title: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: (_step + 1) / totalSteps,
                minHeight: 8,
                backgroundColor: Colors.white.withValues(alpha: 0.3),
                color: Colors.white,
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Text(
                    '${_step + 1} / $totalSteps',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
          body: Stack(children: [
            // Sky background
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
            Container(color: Colors.black.withValues(alpha: 0.12)),
            Column(children: [
              Expanded(
                child: PageView.builder(
                  controller: _pc,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (i) => setState(() => _step = i),
                  itemCount: totalSteps,
                  itemBuilder: (_, i) => i < _questions.length
                      ? _buildQuestionStep(_questions[i])
                      : _buildNotesStep(),
                ),
              ),
              _buildBottomNav(totalSteps),
            ]),
          ]),
        ),

        // Analyzing overlay
        if (_analyzing) _buildAnalyzingOverlay(),
      ],
    );
  }

  Widget _buildQuestionStep(Map<String, dynamic> q) {
    final qText = (q['text'] ?? q['question'] ?? '') as String;
    final ctrl = _answerCtrl[qText]!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            qText,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              shadows: [Shadow(color: Colors.black26, blurRadius: 10)],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Write in your own words — there are no right or wrong answers.',
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75), fontSize: 13),
          ),
          const SizedBox(height: 28),
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(22),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    TextField(
                      controller: ctrl,
                      maxLines: 5,
                      minLines: 3,
                      maxLength: 300,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(
                          color: _deepBlue, fontSize: 15, height: 1.5),
                      decoration: InputDecoration(
                        hintText: _hintFor(qText),
                        hintStyle: TextStyle(
                            color: _deepBlue.withValues(alpha: 0.4),
                            fontSize: 14),
                        border: InputBorder.none,
                        counterStyle: TextStyle(
                            color: _primaryBlue.withValues(alpha: 0.6),
                            fontSize: 11),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (ctrl.text.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_awesome,
                              color: _primaryBlue, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            'AI will analyse this',
                            style: TextStyle(
                                color: _primaryBlue.withValues(alpha: 0.7),
                                fontSize: 11),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(
              child: Text('📝', style: TextStyle(fontSize: 48))),
          const SizedBox(height: 18),
          const Text(
            'Anything else on your mind?',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              shadows: [Shadow(color: Colors.black26, blurRadius: 10)],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Optional — your private journal. The AI won\'t judge you here.',
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75), fontSize: 13),
          ),
          const SizedBox(height: 24),
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(22),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.3)),
                ),
                child: TextField(
                  controller: _notesCtrl,
                  maxLines: 7,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(
                      color: _deepBlue, fontSize: 15, height: 1.5),
                  decoration: const InputDecoration(
                    hintText: 'Write freely…',
                    hintStyle:
                        TextStyle(color: Color(0x661A237E), fontSize: 14),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNav(int totalSteps) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 0, 28, 44),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (_step > 0)
            TextButton.icon(
              onPressed: () => _pc.previousPage(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.ease),
              icon: const Icon(Icons.arrow_back, color: Colors.white, size: 18),
              label: const Text('Back',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            )
          else
            const SizedBox(),
          ElevatedButton(
            onPressed: _next,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: _primaryBlue,
              padding:
                  const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
              elevation: 6,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            child: Text(
              _step == totalSteps - 1 ? 'Analyse' : 'Next',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalyzingOverlay() {
    return Container(
      color: const Color(0xFF1A237E).withValues(alpha: 0.92),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _pulseAnim,
              builder: (_, __) => Transform.scale(
                scale: _pulseAnim.value,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.1),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3), width: 2),
                  ),
                  child: const Icon(Icons.psychology_rounded,
                      color: Colors.white, size: 58),
                ),
              ),
            ),
            const SizedBox(height: 36),
            const Text(
              'Analysing your responses…',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Our AI is building insights about you',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7), fontSize: 14),
            ),
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 60),
              child: AnimatedBuilder(
                animation: _progressAnim,
                builder: (_, __) => Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _progressAnim.value,
                        minHeight: 6,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${(_progressAnim.value * 100).toInt()}%',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _hintFor(String questionText) {
    final q = questionText.toLowerCase();
    if (q.contains('drink') || q.contains('alcohol')) {
      return 'e.g. "I\'ve been drinking more lately to deal with stress…"';
    }
    if (q.contains('stress') || q.contains('anxious') || q.contains('worry')) {
      return 'e.g. "Feeling really overwhelmed with work this week…"';
    }
    if (q.contains('sleep')) {
      return 'e.g. "I\'ve been struggling to fall asleep most nights…"';
    }
    if (q.contains('mood') || q.contains('feel')) {
      return 'e.g. "Pretty low today, not sure why…"';
    }
    if (q.contains('drug') || q.contains('substance')) {
      return 'e.g. "Haven\'t used anything this week, feeling proud of that…"';
    }
    return 'Describe how you\'ve been feeling in your own words…';
  }
}
