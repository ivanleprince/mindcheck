// lib/services/storage_service.dart
import 'package:shared_preferences/shared_preferences.dart';
import '../models/assessment.dart';

class StorageService {
  static const _key = 'mindcheck_assessments_v1';
  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  /// Load all saved assessments (newest-first)
  Future<List<Assessment>> loadAssessments() async {
    final list = _prefs.getStringList(_key) ?? [];
    final out = <Assessment>[];
    for (final s in list) {
      try {
        out.add(Assessment.fromJsonString(s));
      } catch (_) {
        // skip corrupt entry
      }
    }
    return out;
  }

  /// Save assessment (prepends newest)
  Future<void> saveAssessment(Assessment a) async {
    final list = _prefs.getStringList(_key) ?? [];
    list.insert(0, a.toJsonString());
    await _prefs.setStringList(_key, list);
  }

  Future<void> deleteAssessmentAt(int index) async {
    final list = _prefs.getStringList(_key) ?? [];
    if (index >= 0 && index < list.length) {
      list.removeAt(index);
      await _prefs.setStringList(_key, list);
    }
  }

  Future<void> clearAll() async {
    await _prefs.remove(_key);
  }

  /// last N total scores (double) newest-first
  Future<List<double>> loadLastNScores(int n) async {
    final items = await loadAssessments();
    final scores = items.map((a) => a.totalScore.toDouble()).toList();
    return scores.take(n).toList();
  }
}
