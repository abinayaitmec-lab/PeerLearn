import 'package:flutter/material.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../request_detail_screen.dart';
import '../../widgets/request_dialog.dart';

class FindMentorsTab extends StatefulWidget {
  final VoidCallback? onRequestSent;

  const FindMentorsTab({super.key, this.onRequestSent});

  @override
  State<FindMentorsTab> createState() => _FindMentorsTabState();
}

class _FindMentorsTabState extends State<FindMentorsTab> {
  List<Map<String, dynamic>> _learningSkills = [];
  List<Map<String, dynamic>> _matchedPeers = [];
  Map<String, Map<String, dynamic>> _peerRatings = {};
  Set<String> _sentRequestPeerIds = {};
  String? _selectedSkill;
  bool _isLoadingSkills = true;
  bool _isLoadingPeers = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    setState(() {
      _isLoadingSkills = true;
      _errorMessage = null;
    });

    try {
      final skills = await SupabaseService.getLearningSkills();
      final sentRequests = await SupabaseService.getSentRequests();

      final sentPeerIds = sentRequests
          .map((r) => r['receiver_id'] as String)
          .toSet();

      if (!mounted) return;
      setState(() {
        _learningSkills = skills;
        _sentRequestPeerIds = sentPeerIds;
        _isLoadingSkills = false;

        if (skills.isNotEmpty) {
          _onSkillSelected(skills.first['skill_name']);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load data: $e';
        _isLoadingSkills = false;
      });
    }
  }

  Future<void> _onSkillSelected(String skillName) async {
    setState(() {
      _selectedSkill = skillName;
      _isLoadingPeers = true;
    });

    try {
      final peers = await SupabaseService.getMatchedPeers(skillName);
      final peerIds = peers
          .map((peer) => peer['user_id'] as String?)
          .whereType<String>()
          .toList();
      final ratings = await SupabaseService.getRatingsForUsers(peerIds);

      peers.sort((a, b) {
        final aId = a['user_id'] as String?;
        final bId = b['user_id'] as String?;

        final aInfo = aId != null ? ratings[aId] : null;
        final bInfo = bId != null ? ratings[bId] : null;

        final aAvg = ((aInfo?['average'] as num?)?.toDouble() ?? 0.0);
        final bAvg = ((bInfo?['average'] as num?)?.toDouble() ?? 0.0);

        final avgCompare = bAvg.compareTo(aAvg);
        if (avgCompare != 0) return avgCompare;

        final aCount = ((aInfo?['count'] as num?)?.toInt() ?? 0);
        final bCount = ((bInfo?['count'] as num?)?.toInt() ?? 0);
        return bCount.compareTo(aCount);
      });

      if (!mounted) return;
      setState(() {
        _matchedPeers = peers;
        _peerRatings = ratings;
        _isLoadingPeers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load peers: $e';
        _isLoadingPeers = false;
      });
    }
  }

  Future<void> _sendRequest(
    String peerId,
    String peerName,
    int durationDays,
    List<DateTime> preferredDates,
  ) async {
    if (_selectedSkill == null) return;

    try {
      await SupabaseService.sendSessionRequest(
        peerId: peerId,
        skillName: _selectedSkill!,
        durationDays: durationDays,
        preferredDates: preferredDates,
      );

      setState(() {
        _sentRequestPeerIds.add(peerId);
      });

      // Notify parent to switch tabs or refresh
      widget.onRequestSent?.call();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Session request sent to $peerName successfully.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send request: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingSkills) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _learningSkills.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadInitialData,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSkillsSection(),
        const Divider(height: 1),
        Expanded(child: _buildPeersSection()),
      ],
    );
  }

  Widget _buildSkillsSection() {
    if (_learningSkills.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16.0),
        child: Center(
          child: Text(
            'No learning skills added yet.\nGo to "Learn" tab to add skills.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What do you want to learn?',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _learningSkills.map((skill) {
                final name = skill['skill_name'] as String;
                final isSelected = name == _selectedSkill;
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ChoiceChip(
                    label: Text(name),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) _onSkillSelected(name);
                    },
                    selectedColor: AppColors.primary.withValues(alpha: 0.2),
                    labelStyle: TextStyle(
                      color: isSelected ? AppColors.primary : Colors.black,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeersSection() {
    if (_selectedSkill == null) {
      return const Center(child: Text('Select a skill to find mentors.'));
    }

    if (_isLoadingPeers) {
      return const Center(child: CircularProgressIndicator());
    }

    // Filter out peers who have already been requested
    final visiblePeers = _matchedPeers.where((peer) {
      final peerId = peer['user_id'] as String;
      return !_sentRequestPeerIds.contains(peerId);
    }).toList();

    if (visiblePeers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
              gradient: LinearGradient(
                colors: [
                  AppColors.secondary.withValues(alpha: 0.08),
                  AppColors.surface,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_search_rounded,
                    color: AppColors.secondary,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'No mentors available',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'No new mentors available for "$_selectedSkill" right now. Try another skill or check again later.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: visiblePeers.length,
      itemBuilder: (context, index) {
        final peerData = visiblePeers[index];
        final profile = peerData['profiles'] as Map<String, dynamic>? ?? {};
        final peerName = profile['full_name'] as String? ?? 'Unknown User';
        final peerId = peerData['user_id'] as String;
        final skillLevel = peerData['skill_level'] as String;
        // isRequested is technically false here due to filtering, but kept for logic consistency if we remove filter later
        final isRequested = _sentRequestPeerIds.contains(peerId);
        final ratingInfo =
            _peerRatings[peerId] ??
            const <String, dynamic>{'average': 0.0, 'count': 0};
        final ratingAverage =
            ((ratingInfo['average'] as num?)?.toDouble() ?? 0.0);
        final ratingCount = ((ratingInfo['count'] as num?)?.toInt() ?? 0);
        final roundedStars = ratingAverage <= 0
            ? 0
            : ratingAverage.round().clamp(1, 5);

        // Build a synthetic map that RequestDetailScreen understands
        final syntheticRequest = {
          'sender_id': peerId,
          'profiles': profile,
          'skill_name': _selectedSkill ?? '',
          'status': isRequested ? 'pending' : 'none',
        };

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        RequestDetailScreen(request: syntheticRequest),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: AppColors.primary.withValues(
                            alpha: 0.12,
                          ),
                          child: Text(
                            SupabaseService.getInitials(peerName),
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      peerName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.secondary.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      skillLevel,
                                      style: const TextStyle(
                                        color: AppColors.secondary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.touch_app_outlined,
                                    size: 12,
                                    color: Colors.grey[500],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Tap to view profile',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey[500],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  ...List.generate(5, (starIndex) {
                                    return Icon(
                                      starIndex < roundedStars
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      color: AppColors.accent,
                                      size: 16,
                                    );
                                  }),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${ratingAverage.toStringAsFixed(1)} ($ratingCount)',
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: isRequested
                            ? null
                            : () async {
                                final result =
                                    await showDialog<Map<String, dynamic>>(
                                      context: context,
                                      builder: (context) => RequestDialog(
                                        peerName: peerName,
                                        skillName: _selectedSkill!,
                                      ),
                                    );

                                if (result != null) {
                                  _sendRequest(
                                    peerId,
                                    peerName,
                                    result['durationDays'] as int,
                                    result['preferredDates'] as List<DateTime>,
                                  );
                                }
                              },
                        icon: Icon(
                          isRequested
                              ? Icons.check_circle_outline_rounded
                              : Icons.send_rounded,
                          size: 18,
                        ),
                        label: Text(
                          isRequested ? 'Requested' : 'Request Session',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isRequested
                              ? AppColors.textSecondary
                              : AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
