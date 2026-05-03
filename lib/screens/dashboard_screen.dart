// lib/screens/dashboard_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/scoring_service.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../services/user_service.dart'; 
import '../services/theme_service.dart'; 
import '../models/assessment.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Assessment> _items = [];
  List<Assessment> _filteredItems = []; 
  bool _loading = true;
  bool _isDownloading = false; 
  int _userStreak = 0; 
  final TextEditingController _searchController = TextEditingController(); 

  @override
  void dispose() {
    _searchController.dispose(); 
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    
    final api = Provider.of<ApiService>(context, listen: false);
    final storage = Provider.of<StorageService>(context, listen: false);
    final userService = Provider.of<UserService>(context, listen: false);

    try {
      final streak = await userService.getStreak();
      final localItems = await storage.loadAssessments();
      List<Assessment> backendItems = [];
      
      try {
        final data = await api.fetchAssessments();
        backendItems = data.map((e) {
          // Use the stored total_score directly — works for both NLP (0-100)
          // and legacy slider assessments rather than re-computing from answers.
          final score = (e['total_score'] as num?)?.toInt() ?? 0;
          final created = (e['created_at'] ?? e['taken_at'] ?? e['createdAt'] ?? '').toString();

          DateTime taken = created.isNotEmpty
              ? DateTime.parse(created).toLocal()
              : DateTime.now();

          return Assessment(
            id: (e['id'] ?? DateTime.now().millisecondsSinceEpoch) as int,
            answers: const {},
            totalScore: score,
            takenAt: taken,
            notes: e['notes'],
          );
        }).toList();
      } catch (e) {
        debugPrint('fetchAssessments failed: $e');
      }

      final merged = <Assessment>[...localItems, ...backendItems];
      final seen = <String>{};
      final deduped = <Assessment>[];
      for (var a in merged) {
        final key = '${a.takenAt.toIso8601String()}|${a.totalScore}';
        if (!seen.contains(key)) {
          deduped.add(a);
          seen.add(key);
        }
      }
      deduped.sort((a, b) => b.takenAt.compareTo(a.takenAt));

      if (!mounted) return;

      setState(() {
        _items = deduped;
        _filteredItems = deduped; 
        _userStreak = streak;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      debugPrint('Failed to load assessments: $e');
    }
  }

  void _runFilter(String enteredKeyword) {
    final scoring = Provider.of<ScoringService>(context, listen: false);
    List<Assessment> results = [];
    if (enteredKeyword.isEmpty) {
      results = _items;
    } else {
      results = _items.where((assessment) {
        final band = scoring.fromTotalScore(assessment.totalScore).band.toLowerCase();
        final notes = (assessment.notes ?? "").toLowerCase();
        return band.contains(enteredKeyword.toLowerCase()) ||
               notes.contains(enteredKeyword.toLowerCase());
      }).toList();
    }

    setState(() {
      _filteredItems = results;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  List<FlSpot> _buildSpots(List<double> scores) {
    return List.generate(scores.length, (i) => FlSpot(i.toDouble(), scores[i]));
  }

  Widget _buildHealthStatusHeader(Assessment latest, Color deep) {
    final scoring = Provider.of<ScoringService>(context, listen: false);
    final r = scoring.fromTotalScore(latest.totalScore);
    
    Color statusColor = Colors.green;
    if (r.score > 15) statusColor = Colors.orange;
    if (r.score > 25) statusColor = Colors.redAccent;

    return Container(
      margin: const EdgeInsets.only(bottom: 25),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: statusColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome, color: statusColor, size: 30),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Status: ${r.band}",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: statusColor),
                ),
                const SizedBox(height: 4),
                Text(
                  latest.notes != null && latest.notes!.isNotEmpty 
                    ? "AI Insight: Your recent journal indicates you're feeling ${r.score < 18 ? 'emotionally balanced' : 'slightly overwhelmed'}."
                    : "Tip: Add notes during check-ins for AI mood analysis.",
                  style: TextStyle(color: deep.withValues(alpha: 0.7), fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeService = Provider.of<ThemeService>(context);
    final apiService = Provider.of<ApiService>(context, listen: false);
    final isDark = themeService.isDark;
    
    const primaryBlue = Color(0xFF2196F3);
    final deepBlue = isDark ? Colors.white : const Color(0xFF1A237E);
    final bgColor = Theme.of(context).scaffoldBackgroundColor;
    final cardColor = Theme.of(context).cardColor;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: cardColor,
        title: Text('MindCheck', style: TextStyle(color: deepBlue, fontWeight: FontWeight.bold)),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              children: [
                const Text('🔥', style: TextStyle(fontSize: 20)),
                Text('$_userStreak', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 18)),
              ],
            ),
          ),
          IconButton(
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode, color: deepBlue),
            onPressed: () => themeService.toggle(),
          ),
          IconButton(
            icon: Icon(Icons.logout, color: deepBlue),
            onPressed: () async {
              // PRE-CAPTURE to fix async gap warning
              final userService = Provider.of<UserService>(context, listen: false);
              final navigator = Navigator.of(context);
              
              await userService.logout();
              if (!mounted) return;
              navigator.pushReplacementNamed('/login');
            },
          )
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          // PRE-CAPTURE navigator
          final navigator = Navigator.of(context);
          await navigator.pushNamed('/checkin');
          if (!mounted) return;
          _load();
        },
        backgroundColor: primaryBlue,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Check-in", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: primaryBlue))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Today's Summary", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: deepBlue)),
                      _isDownloading 
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                        : IconButton(
                            onPressed: () async {
                              // PRE-CAPTURE messenger
                              final messenger = ScaffoldMessenger.of(context);
                              setState(() => _isDownloading = true);
                              messenger.showSnackBar(
                                const SnackBar(content: Text("Downloading PDF Report...")),
                              );
                              await apiService.downloadReport();
                              if (!mounted) return;
                              setState(() => _isDownloading = false);
                            }, 
                            icon: const Icon(Icons.picture_as_pdf, color: primaryBlue),
                            tooltip: "Download Report",
                          ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  
                  if (_items.isNotEmpty) _buildHealthStatusHeader(_items.first, deepBlue),

                  _buildLatestCard(primaryBlue, deepBlue),

                  const SizedBox(height: 25),
                  Text('Activity Trend', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: deepBlue)),
                  const SizedBox(height: 15),

                  _buildChartCard(primaryBlue, deepBlue, cardColor),

                  const SizedBox(height: 25),
                  
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => _runFilter(value),
                    style: TextStyle(color: deepBlue),
                    decoration: InputDecoration(
                      hintText: "Search by mood or notes...",
                      hintStyle: TextStyle(color: deepBlue.withValues(alpha: 0.5)),
                      prefixIcon: const Icon(Icons.search, color: primaryBlue),
                      filled: true,
                      fillColor: cardColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  Text('Recent Check-ins', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: deepBlue)),
                  const SizedBox(height: 10),

                  if (_filteredItems.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(20.0),
                      child: Center(child: Text("No results found.")),
                    )
                  else
                    ..._filteredItems.map((a) => _buildHistoryTile(a, primaryBlue, deepBlue)),
                    
                  const SizedBox(height: 80), 
                ],
              ),
            ),
    );
  }

  Widget _buildLatestCard(Color primary, Color deep) {
    if (_items.isEmpty) {
      return Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: const Padding(
          padding: EdgeInsets.all(20.0),
          child: Text('No assessments yet. Take your first check-in!'),
        ),
      );
    }

    final scoring = Provider.of<ScoringService>(context, listen: false);
    final r = scoring.fromTotalScore(_items.first.totalScore);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [primary, const Color(0xFF1A237E)]),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: primary.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(r.band, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                child: Text('Score: ${r.score.toInt()}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(r.message, style: const TextStyle(color: Colors.white70, fontSize: 16)),
          const Divider(color: Colors.white24, height: 24),
          Row(
            children: [
              const Icon(Icons.lightbulb_outline, color: Colors.amber, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(r.tip, style: const TextStyle(color: Colors.white, fontStyle: FontStyle.italic, fontSize: 13))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChartCard(Color primary, Color deep, Color cardColor) {
    return Container(
      height: 220,
      padding: const EdgeInsets.fromLTRB(10, 20, 20, 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: _items.isEmpty
          ? const Center(child: Text('Not enough data'))
          : LineChart(LineChartData(
              gridData: const FlGridData(show: false),
              titlesData: const FlTitlesData(show: false),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: _buildSpots(_items.map((a) => a.totalScore.toDouble()).toList().reversed.toList()),
                  isCurved: true,
                  color: primary,
                  barWidth: 4,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: true),
                  belowBarData: BarAreaData(
                    show: true,
                    color: primary.withValues(alpha: 0.1),
                  ),
                ),
              ],
            )),
    );
  }

  Widget _buildHistoryTile(Assessment a, Color primary, Color deep) {
    final scoring = Provider.of<ScoringService>(context, listen: false);
    final r = scoring.fromTotalScore(a.totalScore);
    
    final dateStr = "${a.takenAt.day}/${a.takenAt.month}/${a.takenAt.year}";
    final timeStr = "${a.takenAt.hour.toString().padLeft(2, '0')}:${a.takenAt.minute.toString().padLeft(2, '0')}";

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: primary.withValues(alpha: 0.1),
          child: Text(r.score.toInt().toString(), style: TextStyle(color: primary, fontWeight: FontWeight.bold)),
        ),
        title: Text(r.band, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text("$dateStr at $timeStr"),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: () => _showDetails(a, r),
      ),
    );
  }

  void _showDetails(Assessment a, dynamic r) {
   showDialog(
    context: context,
    builder: (_) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Check-in Detail'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Risk Level: ${r.band}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Score: ${a.totalScore}', style: const TextStyle(color: Color(0xFF2196F3))),
            const SizedBox(height: 10),
            Text('Advice: ${r.tip}'),
            if (a.notes != null && a.notes!.isNotEmpty) ...[
              const Divider(),
              const Text('Journal Note:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              Text('"${a.notes}"', style: const TextStyle(fontStyle: FontStyle.italic)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context), 
          child: const Text('Close'),
        ),
      ],
    ),
  );
 }
}