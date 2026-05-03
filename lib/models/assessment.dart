// lib/models/assessment.dart
import 'dart:convert';

class Assessment {
  final int id;
  final Map<String, double> answers;
  final int totalScore;
  final DateTime takenAt;
  final String? notes; 

  Assessment({
    required this.id,
    required this.answers,
    required this.totalScore,
    required this.takenAt,
    this.notes,
  });

  factory Assessment.fromJson(Map<String, dynamic> json) {
    // Safely handle the answers map
    final rawAnswers = json['answers'] as Map? ?? {};
    final answers = rawAnswers.map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));

    return Assessment(
      id: json['id'] ?? 0,
      answers: Map<String, double>.from(answers),
      // Matching Django's default snake_case naming
      totalScore: json['total_score'] ?? json['totalScore'] ?? 0,
      // THE FIX: Parse the date and force it to the local timezone
      takenAt: DateTime.parse(json['created_at'] ?? json['takenAt'] ?? DateTime.now().toIso8601String()).toLocal(),
      notes: json['notes'], 
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'answers': answers,
      'totalScore': totalScore,
      'takenAt': takenAt.toIso8601String(),
      'notes': notes, 
    };
  }

  String toJsonString() => jsonEncode(toJson());

  factory Assessment.fromJsonString(String jsonStr) =>
      Assessment.fromJson(jsonDecode(jsonStr));
}