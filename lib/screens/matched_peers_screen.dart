import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/supabase_service.dart';
import '../widgets/request_dialog.dart';

class MatchedPeersScreen extends StatefulWidget {
  const MatchedPeersScreen({super.key});

  @override
  State<MatchedPeersScreen> createState() => _MatchedPeersScreenState();
}

class _MatchedPeersScreenState extends State<MatchedPeersScreen> {
  List<Map<String, dynamic>> _matchedPeers = [];
  Set<String> _sentRequestPeerIds = {};
  String _skillName = '';
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments as String?;
    if (args != null && _skillName != args) {
      _skillName = args;
      _loadData();
    }
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final peers = await SupabaseService.getMatchedPeers(_skillName);
      final sentRequests = await SupabaseService.getSentRequests();
      final sentPeerIds = sentRequests
          .map((request) => request['receiver_id'] as String)
          .toSet();

      if (!mounted) return;
      setState(() {
        _matchedPeers = peers;
        _sentRequestPeerIds = sentPeerIds;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load peers: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _sendRequest(
    String peerId,
    String peerName,
    int durationDays,
    List<DateTime> preferredDates,
  ) async {
    try {
      await SupabaseService.sendSessionRequest(
        peerId: peerId,
        skillName: _skillName,
        durationDays: durationDays,
        preferredDates: preferredDates,
      );

      if (!mounted) return;
      setState(() {
        _sentRequestPeerIds.add(peerId);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Session request sent to $peerName.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to send request: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final visiblePeers = _matchedPeers.where((peer) {
      final peerId = peer['user_id'] as String?;
      if (peerId == null) return false;
      return !_sentRequestPeerIds.contains(peerId);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text('Peers for $_skillName')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _loadData,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : visiblePeers.isEmpty
          ? _buildEmptyState()
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: visiblePeers.length,
              separatorBuilder: (context, index) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final peer = visiblePeers[index];
                final profile = peer['profiles'] as Map<String, dynamic>? ?? {};
                final peerId = peer['user_id'] as String?;
                final peerName =
                    profile['full_name'] as String? ?? 'Unknown User';
                final skillLevel = peer['skill_level'] as String? ?? 'N/A';

                if (peerId == null) {
                  return const SizedBox.shrink();
                }

                return Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 28,
                              backgroundColor: AppColors.primary.withValues(
                                alpha: 0.1,
                              ),
                              child: Text(
                                SupabaseService.getInitials(peerName),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    peerName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Level: $skillLevel',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () async {
                              final result =
                                  await showDialog<Map<String, dynamic>>(
                                context: context,
                                builder: (context) => RequestDialog(
                                  peerName: peerName,
                                  skillName: _skillName,
                                ),
                              );

                              if (result != null) {
                                await _sendRequest(
                                  peerId,
                                  peerName,
                                  result['durationDays'] as int,
                                  result['preferredDates'] as List<DateTime>,
                                );
                              }
                            },
                            child: const Text('Request Session'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            'No mentors available',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          Text(
            'Try searching for a different skill\nor check back later.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
