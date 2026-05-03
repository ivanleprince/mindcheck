// lib/screens/checkin/checkin_start.dart
import 'dart:ui'; // Required for BackdropFilter (Blur effect)
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/storage_service.dart';
import '../../services/scoring_service.dart';
import '../../models/assessment.dart';
import '../../services/api_service.dart';

class CheckInStart extends StatefulWidget {
  const CheckInStart({super.key});

  @override
  State<CheckInStart> createState() => _CheckInStartState();
}

class _CheckInStartState extends State<CheckInStart> {
  final PageController _pc = PageController();
  final TextEditingController _notesController = TextEditingController();
  int _step = 0;

  List<Map<String, dynamic>> _questionData = []; 
  Map<String, double> _answers = {}; 
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  @override
  void dispose() {
    _pc.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    try {
      final api = Provider.of<ApiService>(context, listen: false);
      final questions = await api.getQuestions();

      // GUARD: Check if user navigated away while questions were loading
      if (!mounted) return;

      if (questions.isEmpty) {
        setState(() => _loading = false);
        return;
      }

      setState(() {
        _questionData = questions;
        _answers = {
          for (var q in questions) (q['text'] ?? q['question'] ?? 'Question') as String: 5.0
        };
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
    final totalSteps = _answers.keys.length + 1; 
    
    if (_step < totalSteps - 1) {
      _pc.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    } else {
      _submit();
    }
  }

  Future<void> _submit() async {
    setState(() => _loading = true);

    try {
      final scoring = Provider.of<ScoringService>(context, listen: false);
      final scoreResult = scoring.compute(_answers);

      final responses = <Map<String, dynamic>>[];
      for (var q in _questionData) {
        final qText = (q['text'] ?? q['question'] ?? '') as String;
        responses.add({
          'question': q['id'], 
          'answer': _answers[qText]?.toInt() ?? 5
        });
      }
      
      final payload = {
        'responses': responses,
        'notes': _notesController.text,
        'total_score': scoreResult.score.toInt(),
      };

      final api = Provider.of<ApiService>(context, listen: false);
      final response = await api.submitAssessment(payload);

      // GUARD: Check if user closed the screen during submission
      if (!mounted) return;

      if (response.statusCode == 201 || response.statusCode == 200) {
        final assessment = Assessment(
          id: DateTime.now().millisecondsSinceEpoch,
          answers: Map.from(_answers),
          totalScore: scoreResult.score.toInt(),
          takenAt: DateTime.now(),
          notes: _notesController.text,
        );

        final storage = Provider.of<StorageService>(context, listen: false);
        await storage.saveAssessment(assessment);

        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/feedback', arguments: {
          'result': scoreResult,
          'assessment': assessment,
        });
      } else {
        throw Exception('Server returned ${response.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF2196F3);
    const deepBlue = Color(0xFF1A237E);

    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator(color: primaryBlue)));

    final keys = _answers.keys.toList();
    final totalSteps = keys.length + 1;

    return Scaffold(
      extendBodyBehindAppBar: true, 
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent, 
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white), 
          onPressed: () => Navigator.pushReplacementNamed(context, '/home'),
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
      ),
      body: Stack(
        children: [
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
          
          Container(color: Colors.black.withValues(alpha: 0.1)),

          Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pc,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (i) => setState(() => _step = i),
                  itemCount: totalSteps,
                  itemBuilder: (_, i) {
                    if (i < keys.length) {
                      return _buildQuestionStep(keys[i], primaryBlue, deepBlue);
                    } else {
                      return _buildNotesStep(primaryBlue, deepBlue);
                    }
                  },
                ),
              ),
              _buildBottomNav(primaryBlue, deepBlue, totalSteps),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionStep(String questionText, Color primary, Color deep) {
    double currentVal = _answers[questionText] ?? 5.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            questionText,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26, 
              fontWeight: FontWeight.bold, 
              color: Colors.white,
              shadows: [Shadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 2))],
            ),
          ),
          const SizedBox(height: 50),
          ClipRRect(
            borderRadius: BorderRadius.circular(25),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                padding: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: [
                    Slider(
                      value: currentVal,
                      min: 0,
                      max: 10,
                      divisions: 10,
                      activeColor: primary,
                      inactiveColor: primary.withValues(alpha: 0.2),
                      onChanged: (v) => setState(() => _answers[questionText] = v),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("0", style: TextStyle(fontWeight: FontWeight.bold, color: primary)),
                              Text("None/Never", style: TextStyle(fontSize: 10, color: deep.withValues(alpha: 0.6))),
                            ],
                          ),
                          Text(
                            currentVal.toInt().toString(),
                            style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: primary),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text("10", style: TextStyle(fontWeight: FontWeight.bold, color: primary)),
                              Text("Extremely", style: TextStyle(fontSize: 10, color: deep.withValues(alpha: 0.6))),
                            ],
                          ),
                        ],
                      ),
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

  Widget _buildNotesStep(Color primary, Color deep) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(child: Text("📝", style: TextStyle(fontSize: 50))),
          const SizedBox(height: 20),
          const Text(
            "Daily Journal",
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 10),
          Text(
            "How are you feeling today? (Optional)",
            style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 16),
          ),
          const SizedBox(height: 30),
          TextField(
            controller: _notesController,
            maxLines: 6,
            style: const TextStyle(color: Colors.black),
            decoration: InputDecoration(
              hintText: "Write your thoughts here...",
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.9),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNav(Color primary, Color deep, int totalSteps) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 0, 30, 40),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (_step > 0)
            TextButton(
              onPressed: () => _pc.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.ease),
              child: const Text("Back", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            )
          else
            const SizedBox(),
          ElevatedButton(
            onPressed: _next,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white, 
              foregroundColor: primary,
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
              elevation: 5,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
            child: Text(
              _step == totalSteps - 1 ? 'Finish' : 'Next',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}