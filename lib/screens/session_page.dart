import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jitsi_meet_flutter_sdk/jitsi_meet_flutter_sdk.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';

/// Displays details of an accepted session and allows participants to join
/// the live Jitsi video call.
class SessionPage extends StatefulWidget {
  /// The full session_requests record (already fetched from Supabase).
  final Map<String, dynamic> session;

  const SessionPage({super.key, required this.session});

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  final JitsiMeet _jitsiMeet = JitsiMeet();
  bool _isJoining = false;

  Future<void> _showReportDialog({
    required String sessionRequestId,
    required String counterpartUserId,
    required String counterpartName,
  }) async {
    final detailsController = TextEditingController();
    final reasons = [
      'Abusive language',
      'Harassment',
      'Inappropriate behavior',
      'Spam / Scam',
      'Other',
    ];
    String selectedReason = reasons.first;

    final shouldSubmit = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Report User'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Reporting: $counterpartName'),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedReason,
                      decoration: const InputDecoration(
                        labelText: 'Reason',
                        border: OutlineInputBorder(),
                      ),
                      items: reasons
                          .map(
                            (reason) => DropdownMenuItem<String>(
                              value: reason,
                              child: Text(reason),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => selectedReason = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: detailsController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Details (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Report'),
                ),
              ],
            );
          },
        );
      },
    );

    if (shouldSubmit != true || !mounted) {
      detailsController.dispose();
      return;
    }

    try {
      await SupabaseService.submitSessionReport(
        sessionRequestId: sessionRequestId,
        reportedUserId: counterpartUserId,
        reportedUserName: counterpartName,
        reason: selectedReason,
        details: detailsController.text.trim().isEmpty
            ? null
            : detailsController.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Report submitted successfully.'),
          backgroundColor: Colors.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to submit report: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      detailsController.dispose();
    }
  }

  Future<void> _showRatingDialog({
    required String sessionRequestId,
    required String counterpartUserId,
    required String counterpartName,
  }) async {
    int selectedRating = 5;
    final commentController = TextEditingController();

    final shouldSubmit = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Rate User'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Rating: $counterpartName'),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        final starValue = index + 1;
                        return IconButton(
                          onPressed: () {
                            setDialogState(() => selectedRating = starValue);
                          },
                          icon: Icon(
                            starValue <= selectedRating
                                ? Icons.star
                                : Icons.star_border,
                            color: Colors.amber,
                            size: 30,
                          ),
                        );
                      }),
                    ),
                    Center(
                      child: Text(
                        '$selectedRating / 5',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: commentController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Comment (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Rate'),
                ),
              ],
            );
          },
        );
      },
    );

    if (shouldSubmit != true || !mounted) {
      commentController.dispose();
      return;
    }

    try {
      await SupabaseService.submitSessionRating(
        sessionRequestId: sessionRequestId,
        ratedUserId: counterpartUserId,
        rating: selectedRating,
        comment: commentController.text.trim().isEmpty
            ? null
            : commentController.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rating submitted successfully.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to submit rating: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      commentController.dispose();
    }
  }

  // ── Jitsi meeting launcher ────────────────────────────────────────────────

  /// Launches a Jitsi Meet session using the public meet.jit.si server.
  ///
  /// [roomName] – the unique room identifier (e.g. peerlearn_session_101)
  /// [userName] – display name shown to other participants
  Future<void> startMeeting({
    required String roomName,
    required String userName,
  }) async {
    final normalizedRoomName = roomName
        .trim()
        .replaceAll(RegExp(r'\s+'), '_')
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');

    if (normalizedRoomName.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Meeting room is invalid. Please try again later.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    setState(() => _isJoining = true);

    try {
      final options = JitsiMeetConferenceOptions(
        serverURL: 'https://meet.jit.si',
        room: normalizedRoomName,
        userInfo: JitsiMeetUserInfo(displayName: userName),
        configOverrides: {
          // Video starts muted, audio starts active
          'startWithVideoMuted': true,
          'startWithAudioMuted': false,
        },
      );

      await _jitsiMeet.join(options);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to join meeting: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isJoining = false);
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  bool _isWithinPreferredDateRange(List<DateTime>? preferredDates) {
    if (preferredDates == null || preferredDates.isEmpty) {
      return true;
    }

    final sortedDates = [...preferredDates]..sort();
    final startDate = DateUtils.dateOnly(sortedDates.first);
    final endDate = DateUtils.dateOnly(sortedDates.last);

    final now = DateTime.now();
    final rangeStart = DateTime(startDate.year, startDate.month, startDate.day);
    final rangeEnd = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
      23,
      59,
      59,
      999,
    );

    return !now.isBefore(rangeStart) && !now.isAfter(rangeEnd);
  }

  String _peerName() {
    final currentUserId = SupabaseService.currentUser?.id;
    final senderId = widget.session['sender_id'] as String?;

    // If the current user is the sender, "peer" is the receiver profile.
    // If current user is the receiver, "peer" is the sender profile.
    final isSender = currentUserId == senderId;
    final peer = widget.session['profiles'] as Map<String, dynamic>? ?? {};

    // Both getSentRequests and getAcceptedSessions join peer profile as 'profiles'.
    // For sent rows the joined profile is receiver; for received rows it's sender.
    // Since getAcceptedSessions fetches both perspectives the join is always the
    // "other" participant — this is correct as-is.
    return peer['full_name'] as String? ??
        (isSender ? 'Your Mentor' : 'Your Learner');
  }

  int? _parseDurationDays(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value);
    }
    return null;
  }

  List<DateTime>? _parsePreferredDates(dynamic value) {
    if (value is! List) {
      return null;
    }

    final parsedDates = <DateTime>[];
    for (final item in value) {
      if (item is DateTime) {
        parsedDates.add(item);
        continue;
      }

      if (item is String) {
        final parsed = DateTime.tryParse(item);
        if (parsed != null) {
          parsedDates.add(parsed);
        }
      }
    }

    return parsedDates;
  }

  Future<void> _showCounterpartDetails({
    required String counterpartUserId,
    required bool isTeacher,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: FutureBuilder<Map<String, dynamic>>(
              future: SupabaseService.getUserDetailsById(counterpartUserId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(
                    height: 220,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                if (snapshot.hasError || !snapshot.hasData) {
                  return const SizedBox(
                    height: 220,
                    child: Center(child: Text('Failed to load user details.')),
                  );
                }

                final details = snapshot.data!;
                final profile =
                    details['profile'] as Map<String, dynamic>? ?? {};
                final teachingSkills =
                    details['teaching_skills'] as List<Map<String, dynamic>>? ??
                    [];
                final learningSkills =
                    details['learning_skills'] as List<Map<String, dynamic>>? ??
                    [];

                final fullName =
                    profile['full_name'] as String? ?? 'Unknown User';
                final email =
                    profile['email'] as String? ?? 'No email available';
                final bio = profile['bio'] as String? ?? 'No bio provided';
                final availability =
                    profile['availability'] as String? ?? 'Not specified';

                return SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTeacher ? 'Learner Details' : 'Teacher Details',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _DetailRow(label: 'Name', value: fullName),
                      const SizedBox(height: 8),
                      _DetailRow(label: 'Email', value: email),
                      const SizedBox(height: 8),
                      _DetailRow(label: 'Availability', value: availability),
                      const SizedBox(height: 12),
                      const Text(
                        'Bio',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        bio,
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Teaching Skills',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 6),
                      teachingSkills.isEmpty
                          ? const Text(
                              'No teaching skills listed.',
                              style: TextStyle(color: Colors.grey),
                            )
                          : Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: teachingSkills
                                  .map(
                                    (skill) => Chip(
                                      label: Text(
                                        '${skill['skill_name']} • ${skill['skill_level'] ?? 'N/A'}',
                                      ),
                                      backgroundColor: AppColors.surfaceSoft,
                                    ),
                                  )
                                  .toList(),
                            ),
                      const SizedBox(height: 14),
                      const Text(
                        'Learning Skills',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 6),
                      learningSkills.isEmpty
                          ? const Text(
                              'No learning skills listed.',
                              style: TextStyle(color: Colors.grey),
                            )
                          : Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: learningSkills
                                  .map(
                                    (skill) => Chip(
                                      label: Text(
                                        '${skill['skill_name']} • ${skill['preferred_level'] ?? 'N/A'}',
                                      ),
                                      backgroundColor: AppColors.surfaceSoft,
                                    ),
                                  )
                                  .toList(),
                            ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildCounterpartCard({
    required bool isTeacher,
    required String counterpartName,
    required String skillName,
    required String counterpartUserId,
  }) {
    final title = isTeacher ? 'Learner Card' : 'Teacher Card';
    final subtitle = isTeacher
        ? '$counterpartName is learning $skillName in this session.'
        : '$counterpartName is teaching $skillName in this session.';

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _showCounterpartDetails(
        counterpartUserId: counterpartUserId,
        isTeacher: isTeacher,
      ),
      child: _SectionCard(
        icon: isTeacher ? Icons.menu_book_rounded : Icons.school_rounded,
        title: title,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.primary.withValues(alpha: 0.12),
              child: Text(
                SupabaseService.getInitials(counterpartName),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    counterpartName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap to view full details',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  // ── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final currentUserId = SupabaseService.currentUser?.id;
    final senderId = widget.session['sender_id'] as String?;
    final receiverId = widget.session['receiver_id'] as String?;
    final sessionRequestId = widget.session['id'] as String?;
    final meetingRoom = widget.session['meeting_room'] as String?;
    final skillName = widget.session['skill_name'] as String? ?? 'Session';
    final durationDays = _parseDurationDays(widget.session['duration_days']);
    final preferredDates = _parsePreferredDates(
      widget.session['preferred_dates'],
    );
    final isWithinDateRange = _isWithinPreferredDateRange(preferredDates);

    // ── Security: only mentor & learner see the Join button ─────────────────
    final isParticipant =
        currentUserId != null &&
        (currentUserId == senderId || currentUserId == receiverId);
    final isTeacher = currentUserId != null && currentUserId == receiverId;
    final counterpartUserId = isTeacher ? senderId : receiverId;

    final peerName = _peerName();
    final currentUserName =
        SupabaseService.currentUser?.email?.split('@').first ?? 'User';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Live Session'),
        backgroundColor: AppColors.background,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Hero card ──────────────────────────────────────────────────
            _HeroCard(
              skillName: skillName,
              peerName: peerName,
              meetingRoom: meetingRoom,
            ),

            const SizedBox(height: 20),

            if (isParticipant && counterpartUserId != null)
              _buildCounterpartCard(
                isTeacher: isTeacher,
                counterpartName: peerName,
                skillName: skillName,
                counterpartUserId: counterpartUserId,
              ),

            if (isParticipant && counterpartUserId != null)
              const SizedBox(height: 16),

            // ── Session details ────────────────────────────────────────────
            if (durationDays != null ||
                (preferredDates != null && preferredDates.isNotEmpty))
              _SectionCard(
                icon: Icons.calendar_today_outlined,
                title: 'Schedule',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (durationDays != null)
                      _DetailRow(
                        label: 'Duration',
                        value:
                            '$durationDays ${durationDays == 1 ? 'day' : 'days'}',
                      ),
                    if (preferredDates != null &&
                        preferredDates.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Preferred Dates',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: preferredDates
                            .map(
                              (d) => Chip(
                                label: Text(
                                  DateFormat('MMM d, yyyy').format(d),
                                  style: const TextStyle(fontSize: 12),
                                ),
                                backgroundColor: AppColors.primary.withValues(
                                  alpha: 0.1,
                                ),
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

            const SizedBox(height: 32),

            // ── Join Session button (participants only) ─────────────────────
            if (isParticipant && meetingRoom != null)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: (_isJoining || !isWithinDateRange)
                      ? null
                      : () => startMeeting(
                          roomName: meetingRoom,
                          userName: currentUserName,
                        ),
                  icon: _isJoining
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.video_call_rounded),
                  label: Text(
                    _isJoining ? 'Connecting…' : 'Join Session',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                ),
              ),

            if (isParticipant && meetingRoom != null && !isWithinDateRange)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  preferredDates != null && preferredDates.isNotEmpty
                      ? 'Join is available only from '
                            '${DateFormat('MMM d, yyyy').format(preferredDates.reduce((a, b) => a.isBefore(b) ? a : b))} '
                            'to ${DateFormat('MMM d, yyyy').format(preferredDates.reduce((a, b) => a.isAfter(b) ? a : b))}.'
                      : 'Join is currently unavailable for this session.',
                  style: const TextStyle(
                    color: Colors.grey,
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

            if (!isParticipant || meetingRoom == null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    meetingRoom == null
                        ? 'Meeting room not yet generated.'
                        : 'You are not a participant of this session.',
                    style: const TextStyle(
                      color: Colors.grey,
                      fontStyle: FontStyle.italic,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),

            if (isParticipant &&
                sessionRequestId != null &&
                counterpartUserId != null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showReportDialog(
                        sessionRequestId: sessionRequestId,
                        counterpartUserId: counterpartUserId,
                        counterpartName: peerName,
                      ),
                      icon: const Icon(Icons.report_gmailerrorred_rounded),
                      label: const Text('Report'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade600,
                        side: BorderSide(color: Colors.red.shade300),
                        backgroundColor: Colors.red.withValues(alpha: 0.04),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showRatingDialog(
                        sessionRequestId: sessionRequestId,
                        counterpartUserId: counterpartUserId,
                        counterpartName: peerName,
                      ),
                      icon: const Icon(Icons.star_rate_rounded),
                      label: const Text('Rating'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 24),

            // ── Tips ───────────────────────────────────────────────────────
            if (isParticipant && meetingRoom != null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.secondary.withValues(alpha: 0.24),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 16,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Your camera will be muted when you join. '
                        'You can enable it anytime during the session.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Private widgets ──────────────────────────────────────────────────────────

class _HeroCard extends StatelessWidget {
  final String skillName;
  final String peerName;
  final String? meetingRoom;

  const _HeroCard({
    required this.skillName,
    required this.peerName,
    required this.meetingRoom,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary,
            AppColors.primary.withValues(alpha: 0.82),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.videocam_rounded, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              const Text(
                'LIVE SESSION',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.greenAccent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.greenAccent.withValues(alpha: 0.6),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 8, color: Colors.greenAccent),
                    SizedBox(width: 4),
                    Text(
                      'Accepted',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            skillName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'with $peerName',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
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
              Icon(icon, size: 16, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        Text(value, style: const TextStyle(fontSize: 14)),
      ],
    );
  }
}
