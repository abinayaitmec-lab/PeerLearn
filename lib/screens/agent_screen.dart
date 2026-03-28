import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/learning_agent_service.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';

class AgentScreen extends StatefulWidget {
  const AgentScreen({super.key});

  @override
  State<AgentScreen> createState() => _AgentScreenState();
}

class _AgentScreenState extends State<AgentScreen> {
  static const String _cachedResponseKey = 'agent_cached_response_v1';
  static const String _lastSuggestionDateKey = 'agent_last_suggestion_date_v1';

  bool _isLoading = false;
  bool _canGenerateSuggestion = true;
  DateTime? _nextSuggestionTime;
  List<String> _learningSkills = [];
  List<String> _teachingSkills = [];
  AgentCoachingResponse _response = AgentCoachingResponse.empty();

  @override
  void initState() {
    super.initState();
    _initializeScreen();
  }

  Future<void> _initializeScreen() async {
    await _loadSkills();
    await _loadCachedAgentState();
  }

  Future<void> _copySuggestions({
    required List<String> learningSuggestions,
    required List<String> teachingSuggestions,
    required List<AgentSourceLink> sourceLinks,
  }) async {
    final lines = <String>[
      'Learning skill suggestions:',
      ...learningSuggestions.map((item) => '- $item'),
      '',
      'Teaching skill suggestions:',
      ...teachingSuggestions.map((item) => '- $item'),
    ];

    if (sourceLinks.isNotEmpty) {
      lines.add('');
      lines.add('Sources:');
      lines.addAll(sourceLinks.map((item) => '- ${item.title}: ${item.url}'));
    }

    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Suggestions copied.')),
    );
  }

  Future<void> _openSourceLink(AgentSourceLink link) async {
    final uri = Uri.tryParse(link.url);
    if (uri == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Invalid source URL.')));
      return;
    }

    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not open source.')));
    }
  }

  Future<void> _loadSkills() async {
    try {
      final learningRaw = await SupabaseService.getLearningSkills();
      final teachingRaw = await SupabaseService.getTeachingSkills();

      if (!mounted) return;
      setState(() {
        _learningSkills =
            learningRaw
                .map((item) => (item['skill_name'] as String?)?.trim() ?? '')
                .where((item) => item.isNotEmpty)
                .toList();
        _teachingSkills =
            teachingRaw
                .map((item) => (item['skill_name'] as String?)?.trim() ?? '')
                .where((item) => item.isNotEmpty)
                .toList();
      });
    } finally {}
  }

  Future<void> _loadCachedAgentState() async {
    final prefs = await SharedPreferences.getInstance();
    final cachedResponse = prefs.getString(_cachedResponseKey);
    final lastSuggestionDate = prefs.getString(_lastSuggestionDateKey);

    AgentCoachingResponse? parsedResponse;
    if (cachedResponse != null && cachedResponse.isNotEmpty) {
      try {
        final decoded = jsonDecode(cachedResponse);
        if (decoded is Map<String, dynamic>) {
          parsedResponse = AgentCoachingResponse.fromJson(decoded);
        }
      } catch (_) {}
    }

    final limitState = _calculateDailyLimit(lastSuggestionDate);

    if (!mounted) return;
    setState(() {
      if (parsedResponse != null) {
        _response = parsedResponse;
      }
      _canGenerateSuggestion = limitState.canGenerate;
      _nextSuggestionTime = limitState.nextSuggestionTime;
    });
  }

  ({bool canGenerate, DateTime? nextSuggestionTime}) _calculateDailyLimit(
    String? lastSuggestionDate,
  ) {
    if (lastSuggestionDate == null || lastSuggestionDate.isEmpty) {
      return (canGenerate: true, nextSuggestionTime: null);
    }

    final parsed = DateTime.tryParse(lastSuggestionDate);
    if (parsed == null) {
      return (canGenerate: true, nextSuggestionTime: null);
    }

    final today = DateUtils.dateOnly(DateTime.now());
    final lastDay = DateUtils.dateOnly(parsed);

    if (today.isAfter(lastDay)) {
      return (canGenerate: true, nextSuggestionTime: null);
    }

    final nextTime = DateTime(lastDay.year, lastDay.month, lastDay.day + 1);
    return (canGenerate: false, nextSuggestionTime: nextTime);
  }

  Future<void> _saveAgentState(AgentCoachingResponse response) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateUtils.dateOnly(DateTime.now());

    await prefs.setString(_cachedResponseKey, jsonEncode(response.toJson()));
    await prefs.setString(_lastSuggestionDateKey, now.toIso8601String());

    final nextTime = DateTime(now.year, now.month, now.day + 1);

    if (!mounted) return;
    setState(() {
      _response = response;
      _canGenerateSuggestion = false;
      _nextSuggestionTime = nextTime;
    });
  }

  Future<void> _generateSuggestions() async {
    await _loadCachedAgentState();

    if (!_canGenerateSuggestion) {
      if (!mounted) return;
      final nextText = _nextSuggestionTime == null
          ? 'tomorrow'
          : DateFormat('EEE, d MMM').format(_nextSuggestionTime!);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Today\'s suggestion limit reached. Try again on $nextText.',
          ),
        ),
      );
      return;
    }

    await _loadSkills();

    if (_learningSkills.isEmpty && _teachingSkills.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add at least one learning or teaching skill first.',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final result = await LearningAgentService.generateGuidance(
        userPrompt:
            'Based on my current skills, suggest exactly 2 learning skills and exactly 2 teaching skills I should focus on next. '
            'Return concise skill names in the lists.',
        learningSkills: _learningSkills,
        teachingSkills: _teachingSkills,
      );

      if (!mounted) return;
      await _saveAgentState(result);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Agent error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Learning Agent'),
        automaticallyImplyLeading: false,
      ),
      body: RefreshIndicator(
        onRefresh: _initializeScreen,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _buildActionCard(),
            const SizedBox(height: 12),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              _buildResultCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Learning Agent Suggestions',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const Text(
            'Get suggestions for learning and teaching skills.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isLoading || !_canGenerateSuggestion
                  ? null
                  : _generateSuggestions,
              icon: const Icon(Icons.psychology_alt_outlined),
              label: const Text('Get Suggestions'),
            ),
          ),
          if (!_canGenerateSuggestion) ...[
            const SizedBox(height: 8),
            Text(
              _nextSuggestionTime == null
                  ? 'You can get another suggestion tomorrow.'
                  : 'You can get another suggestion on ${DateFormat('EEE, d MMM').format(_nextSuggestionTime!)}.',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
          if (!LearningAgentService.isConfigured) ...[
            const SizedBox(height: 8),
            const Text(
              'Groq API key is not configured. Add it to .env as GROQ_API_KEY or run with --dart-define=GROQ_API_KEY=...',
              style: TextStyle(color: Colors.red),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResultCard() {
    final learningSuggestions = _response.learningTips.take(2).toList();
    final teachingSuggestions = _response.teachingTips.take(2).toList();
    final sourceLinks = _response.sourceLinks;

    if (learningSuggestions.isEmpty && teachingSuggestions.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: const Text(
          'Suggestions will appear here.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Suggested Skills',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy suggestions',
                    onPressed: () => _copySuggestions(
                      learningSuggestions: learningSuggestions,
                      teachingSuggestions: teachingSuggestions,
                      sourceLinks: sourceLinks,
                    ),
                    icon: const Icon(Icons.copy_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (learningSuggestions.isNotEmpty) ...[
                _tipsSection('Learning skill suggestions', learningSuggestions),
                const SizedBox(height: 10),
              ],
              if (teachingSuggestions.isNotEmpty) ...[
                _tipsSection('Teaching skill suggestions', teachingSuggestions),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
        if (sourceLinks.isNotEmpty) ...[
          const SizedBox(height: 10),
          _buildSourcesCard(sourceLinks),
        ],
      ],
    );
  }

  Widget _buildSourcesCard(List<AgentSourceLink> sourceLinks) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.06),
            AppColors.surface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.link_rounded, size: 18, color: AppColors.primary),
              SizedBox(width: 8),
              Text(
                'Learning Sources',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...sourceLinks.map(
            (link) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => _openSourceLink(link),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.school_rounded,
                            color: AppColors.primary,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                link.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                link.url,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.open_in_new_rounded,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tipsSection(String title, List<String> tips) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        ...tips.map((tip) => Text('• $tip')),
      ],
    );
  }
}
