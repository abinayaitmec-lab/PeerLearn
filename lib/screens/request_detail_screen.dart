import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/request_dialog.dart';
import 'session_page.dart';

class RequestDetailScreen extends StatefulWidget {
  final Map<String, dynamic> request;

  const RequestDetailScreen({super.key, required this.request});

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _userDetails;
  double _averageRating = 0.0;
  int _ratingCount = 0;

  @override
  void initState() {
    super.initState();
    _loadUserDetails();
  }

  Future<void> _loadUserDetails() async {
    // sender_id is stored directly on the request record
    final senderId = widget.request['sender_id'] as String?;
    if (senderId == null) {
      setState(() {
        _errorMessage = 'Sender information not available.';
        _isLoading = false;
      });
      return;
    }

    try {
      final results = await Future.wait([
        SupabaseService.getUserDetailsById(senderId),
        SupabaseService.getUserRatingSummary(senderId),
      ]);

      final details = results[0];
      final ratingSummary = results[1];

      if (!mounted) return;
      setState(() {
        _userDetails = details;
        _averageRating =
            ((ratingSummary['average'] as num?)?.toDouble() ?? 0.0);
        _ratingCount = ((ratingSummary['count'] as num?)?.toInt() ?? 0);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load user details: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _updateStatus(String status) async {
    final requestId = widget.request['id'] as String;
    try {
      if (status == 'accepted') {
        // Generate meeting_room and accept atomically
        await SupabaseService.acceptSessionWithRoom(requestId);
      } else {
        await SupabaseService.updateRequestStatus(requestId, status);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Request $status successfully'),
          backgroundColor: status == 'accepted' ? Colors.green : Colors.grey,
        ),
      );
      Navigator.of(context).pop(true); // return true to signal refresh
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update request: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _changeDate() async {
    final sender = widget.request['profiles'] as Map<String, dynamic>? ?? {};
    final senderName = sender['full_name'] as String? ?? 'User';

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => RequestDialog(
        peerName: senderName,
        skillName: widget.request['skill_name'] as String? ?? 'Skill',
      ),
    );

    if (result != null) {
      final requestId = widget.request['id'] as String;
      try {
        await SupabaseService.updateRequestDates(
          requestId: requestId,
          durationDays: result['durationDays'] as int,
          preferredDates: result['preferredDates'] as List<DateTime>,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Dates updated successfully'),
            backgroundColor: Colors.blue,
          ),
        );
        Navigator.of(context).pop(true); // signal refresh
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update dates: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Grab basic info already available from the request's joined profile
    final sender = widget.request['profiles'] as Map<String, dynamic>? ?? {};
    final senderName = sender['full_name'] as String? ?? 'Unknown User';
    final requestedSkill = widget.request['skill_name'] as String? ?? '';
    final status = widget.request['status'] as String? ?? 'pending';

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: AppBar(title: const Text('Request Details'), elevation: 0),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _isLoading = true;
                          _errorMessage = null;
                        });
                        _loadUserDetails();
                      },
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : _buildBody(senderName, requestedSkill, status),
    );
  }

  Widget _buildBody(String senderName, String requestedSkill, String status) {
    final profile = _userDetails?['profile'] as Map<String, dynamic>? ?? {};
    final teachingSkills =
        _userDetails?['teaching_skills'] as List<Map<String, dynamic>>? ?? [];
    final learningSkills =
        _userDetails?['learning_skills'] as List<Map<String, dynamic>>? ?? [];

    final bio = profile['bio'] as String? ?? '';
    final availability = profile['availability'] as String? ?? '';
    final fullName = profile['full_name'] as String? ?? senderName;

    final durationDays = widget.request['duration_days'] as int?;
    final preferredDatesRaw =
        widget.request['preferred_dates'] as List<dynamic>?;
    final preferredDates = preferredDatesRaw
        ?.map((d) => DateTime.parse(d as String))
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Profile Header ──────────────────────────────────────
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                  child: Text(
                    SupabaseService.getInitials(fullName),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  fullName,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ...List.generate(5, (index) {
                      final fillCount = _averageRating <= 0
                          ? 0
                          : _averageRating.round().clamp(1, 5);
                      return Icon(
                        index < fillCount ? Icons.star : Icons.star_border,
                        color: Colors.amber,
                        size: 18,
                      );
                    }),
                    const SizedBox(width: 6),
                    Text(
                      '${_averageRating.toStringAsFixed(1)} ($_ratingCount)',
                      style: TextStyle(
                        color: Colors.grey[700],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _StatusBadge(status: status),
                const SizedBox(height: 4),
                Text(
                  'Requested to learn: $requestedSkill',
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ── Session Details (Duration & Dates) ──────────────────
          if (durationDays != null ||
              (preferredDates != null && preferredDates.isNotEmpty))
            _SectionCard(
              icon: Icons.calendar_today,
              title: 'Session Details',
              trailing: () {
                final lastUpdatedBy =
                    widget.request['last_updated_by'] as String?;
                final currentUser = SupabaseService.currentUser;

                // Only show the "Date Changed" indicator to the recipient of the change
                if (lastUpdatedBy == null || lastUpdatedBy == currentUser?.id) {
                  return null;
                }

                final receiverId = widget.request['receiver_id'] as String?;
                final isMentorProposal = lastUpdatedBy == receiverId;

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.info_outline,
                        size: 12,
                        color: Colors.orange,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isMentorProposal ? "Mentor Proposed" : "Updated",
                        style: const TextStyle(
                          color: Colors.orange,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                );
              }(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (durationDays != null)
                    Row(
                      children: [
                        const Text(
                          'Duration: ',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '$durationDays ${durationDays == 1 ? 'day' : 'days'}',
                        ),
                      ],
                    ),
                  if (durationDays != null &&
                      preferredDates != null &&
                      preferredDates.isNotEmpty)
                    const SizedBox(height: 8),
                  if (preferredDates != null && preferredDates.isNotEmpty) ...[
                    const Text(
                      'Preferred Dates:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: preferredDates
                          .map(
                            (date) => Chip(
                              label: Text(
                                DateFormat('MMM d, yyyy').format(date),
                              ),
                              backgroundColor: AppColors.primary.withValues(
                                alpha: 0.1,
                              ),
                              labelStyle: const TextStyle(fontSize: 12),
                              padding: EdgeInsets.zero,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),

          const SizedBox(height: 28),

          // ── Bio ─────────────────────────────────────────────────
          _SectionCard(
            icon: Icons.person_outline,
            title: 'Bio',
            child: bio.isNotEmpty
                ? Text(bio, style: const TextStyle(fontSize: 15, height: 1.5))
                : _emptyText('No bio provided.'),
          ),

          const SizedBox(height: 16),

          // ── Availability ────────────────────────────────────────
          _SectionCard(
            icon: Icons.schedule,
            title: 'Availability',
            child: availability.isNotEmpty
                ? Text(
                    availability,
                    style: const TextStyle(fontSize: 15, height: 1.5),
                  )
                : _emptyText('Not specified.'),
          ),

          const SizedBox(height: 16),

          // ── Tech Stack (Teaching Skills) ─────────────────────────
          _SectionCard(
            icon: Icons.code,
            title: 'Tech Stack They Know',
            child: teachingSkills.isEmpty
                ? _emptyText('No teaching skills listed.')
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: teachingSkills
                        .map(
                          (s) => _SkillChip(
                            label: s['skill_name'] as String? ?? '',
                            sublabel: s['skill_level'] as String?,
                            color: AppColors.primary,
                          ),
                        )
                        .toList(),
                  ),
          ),

          const SizedBox(height: 16),

          // ── What They Want to Learn ──────────────────────────────
          _SectionCard(
            icon: Icons.school_outlined,
            title: 'What They Want to Learn',
            child: learningSkills.isEmpty
                ? _emptyText('No learning skills listed.')
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: learningSkills
                        .map(
                          (s) => _SkillChip(
                            label: s['skill_name'] as String? ?? '',
                            sublabel: s['preferred_level'] as String?,
                            color: Colors.teal,
                          ),
                        )
                        .toList(),
                  ),
          ),

          const SizedBox(height: 28),

          // ── Accept / Reject / Change Date Buttons ─────────────────
          if (status == 'pending') ...[
            Builder(
              builder: (context) {
                final currentUser = SupabaseService.currentUser;
                final senderId = widget.request['sender_id'] as String?;
                final receiverId = widget.request['receiver_id'] as String?;
                final lastUpdatedBy =
                    widget.request['last_updated_by'] as String?;

                final isSender = currentUser?.id == senderId;
                final isReceiver = currentUser?.id == receiverId;

                // Who is supposed to take action?
                // If lastUpdatedBy is null, it's the receiver (Mentor).
                // If lastUpdatedBy is receiverId, it's the sender (Student).
                // If lastUpdatedBy is senderId, it's the receiver (Mentor).
                final bool canAction =
                    (lastUpdatedBy == null && isReceiver) ||
                    (lastUpdatedBy == senderId && isReceiver) ||
                    (lastUpdatedBy == receiverId && isSender);

                if (!canAction) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'Waiting for ${isSender ? 'mentor' : 'student'} to respond...',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  );
                }

                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _updateStatus('rejected'),
                            icon: const Icon(Icons.close),
                            label: const Text('Reject'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _updateStatus('accepted'),
                            icon: const Icon(Icons.check),
                            label: const Text('Accept'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (isReceiver) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _changeDate,
                          icon: const Icon(Icons.event_note),
                          label: const Text('Change Date'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: BorderSide(color: AppColors.primary),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
          ],

          // ── Join Session (accepted sessions only) ─────────────────
          if (status == 'accepted') ...[
            Builder(
              builder: (context) {
                final currentUserId = SupabaseService.currentUser?.id;
                final senderId = widget.request['sender_id'] as String?;
                final receiverId = widget.request['receiver_id'] as String?;
                final meetingRoom =
                    widget.request['meeting_room'] as String?;

                final isParticipant =
                    currentUserId != null &&
                    (currentUserId == senderId ||
                        currentUserId == receiverId);

                if (!isParticipant || meetingRoom == null) {
                  return const SizedBox.shrink();
                }

                return SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              SessionPage(session: widget.request),
                        ),
                      );
                    },
                    icon: const Icon(Icons.video_call_rounded),
                    label: const Text(
                      'Join Session',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
          ],
        ],
      ),
    );
  }

  Widget _emptyText(String text) => Text(
    text,
    style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
  );
}

// ── Small helpers ────────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.grey[700],
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _SkillChip extends StatelessWidget {
  final String label;
  final String? sublabel;
  final Color color;

  const _SkillChip({required this.label, required this.color, this.sublabel});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        sublabel != null ? '$label • $sublabel' : label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;
    switch (status) {
      case 'accepted':
        color = Colors.green;
        label = 'Accepted';
        break;
      case 'rejected':
        color = Colors.red;
        label = 'Rejected';
        break;
      default:
        color = Colors.orange;
        label = 'Pending';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }
}
