import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static final SupabaseClient _client = Supabase.instance.client;

  // Minimal Sign Up
  static Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    final AuthResponse response = await _client.auth.signUp(
      email: email,
      password: password,
    );

    if (response.user != null) {
      try {
        // Create minimal profile record with email
        final insertResponse = await _client.from('profiles').insert({
          'id': response.user!.id,
          'full_name': fullName,
          'email': email,
        }).select();

        debugPrint('Profile created successfully: $insertResponse');
      } catch (e) {
        debugPrint('ERROR creating profile: $e');
        // Re-throw with more context
        throw Exception(
          'Failed to create profile in database. This is likely due to Row Level Security (RLS) policies. Error: $e',
        );
      }
    }

    return response;
  }

  // Update Profile (Bio and Availability)
  static Future<void> updateProfile({
    required String bio,
    required String availability,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('No user logged in');

    await _client
        .from('profiles')
        .update({'bio': bio, 'availability': availability})
        .eq('id', user.id);
  }

  // Sign In
  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );

    final isReported = await isCurrentUserReported();
    if (isReported) {
      await _client.auth.signOut();
      throw Exception('Your account is restricted. Contact support.');
    }

    return response;
  }

  // Sign Out
  static Future<void> signOut() async {
    await _client.auth.signOut();
  }

  // Get Current User
  static User? get currentUser => _client.auth.currentUser;

  // Get User Profile
  static Future<Map<String, dynamic>?> getUserProfile() async {
    final user = currentUser;
    if (user == null) return null;

    try {
      final response = await _client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .single();

      return response;
    } catch (e) {
      debugPrint('ERROR fetching user profile: $e');
      return null;
    }
  }

  // Check whether the current user is flagged as reported
  static Future<bool> isCurrentUserReported() async {
    final user = currentUser;
    if (user == null) return false;

    try {
      final row = await _client
          .from('profiles')
          .select('reported')
          .eq('id', user.id)
          .maybeSingle();

      if (row == null) return false;
      return (row['reported'] ?? false) == true;
    } catch (e) {
      debugPrint('ERROR checking reported status: $e');
      return false;
    }
  }

  // Helper to get initials from full name
  static String getInitials(String? fullName) {
    if (fullName == null || fullName.isEmpty) return '??';
    final names = fullName.trim().split(' ');
    if (names.length == 1) {
      return names[0].isNotEmpty ? names[0][0].toUpperCase() : '?';
    }
    return '${names[0][0]}${names[names.length - 1][0]}'.toUpperCase();
  }

  // Update user profile (full update)
  static Future<void> updateUserProfile({
    String? fullName,
    String? bio,
    String? availability,
  }) async {
    final user = currentUser;
    if (user == null) throw Exception('No user logged in');

    final Map<String, dynamic> updates = {};
    if (fullName != null) updates['full_name'] = fullName;
    if (bio != null) updates['bio'] = bio;
    if (availability != null) updates['availability'] = availability;

    if (updates.isEmpty) return;

    await _client.from('profiles').update(updates).eq('id', user.id);
  }

  // --- Learning Skills ---

  // Get Learning Skills
  static Future<List<Map<String, dynamic>>> getLearningSkills() async {
    final user = currentUser;
    if (user == null) return [];

    try {
      final response = await _client
          .from('learning_skills')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('ERROR fetching learning skills: $e');
      return [];
    }
  }

  // Add Learning Skill
  static Future<void> addLearningSkill({
    required String skillName,
    required String preferredLevel,
  }) async {
    final user = currentUser;
    if (user == null) throw Exception('No user logged in');

    try {
      await _client.from('learning_skills').insert({
        'user_id': user.id,
        'skill_name': skillName.trim(),
        'preferred_level': preferredLevel,
      });
    } catch (e) {
      debugPrint('ERROR adding learning skill: $e');
      rethrow;
    }
  }

  // Delete Learning Skill
  static Future<void> deleteLearningSkill(String id) async {
    try {
      await _client.from('learning_skills').delete().eq('id', id);
    } catch (e) {
      debugPrint('ERROR deleting learning skill: $e');
      rethrow;
    }
  }

  // --- Teaching Skills ---

  // Get Teaching Skills
  static Future<List<Map<String, dynamic>>> getTeachingSkills() async {
    final user = currentUser;
    if (user == null) return [];

    try {
      final response = await _client
          .from('teaching_skills')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('ERROR fetching teaching skills: $e');
      return [];
    }
  }

  // Add Teaching Skill
  static Future<void> addTeachingSkill({
    required String skillName,
    required String skillLevel,
  }) async {
    final user = currentUser;
    if (user == null) throw Exception('No user logged in');

    try {
      await _client.from('teaching_skills').insert({
        'user_id': user.id,
        'skill_name': skillName.trim(),
        'skill_level': skillLevel,
      });
    } catch (e) {
      debugPrint('ERROR adding teaching skill: $e');
      rethrow;
    }
  }

  // Delete Teaching Skill
  static Future<void> deleteTeachingSkill(String id) async {
    try {
      await _client.from('teaching_skills').delete().eq('id', id);
    } catch (e) {
      debugPrint('ERROR deleting teaching skill: $e');
      rethrow;
    }
  }

  // --- Session Requests ---

  // Get Matched Peers with Profile data
  static Future<List<Map<String, dynamic>>> getMatchedPeers(
    String skillName,
  ) async {
    final user = currentUser;
    if (user == null) return [];

    try {
      // Fetch peers who teach this skill, excluding current user
      final response = await _client
          .from('teaching_skills')
          .select('*, profiles(*)')
          .ilike('skill_name', '%$skillName%')
          .neq('user_id', user.id); // Exclude self

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('ERROR fetching matched peers: $e');
      return [];
    }
  }

  // Send Session Request
  static Future<void> sendSessionRequest({
    required String peerId,
    required String skillName,
    required int durationDays,
    required List<DateTime> preferredDates,
  }) async {
    final user = currentUser;
    if (user == null) throw Exception('No user logged in');

    try {
      await _client.from('session_requests').insert({
        'sender_id': user.id,
        'receiver_id': peerId,
        'skill_name': skillName,
        'duration_days': durationDays,
        'preferred_dates': preferredDates
            .map((d) => d.toIso8601String())
            .toList(),
        'status': 'pending',
      });
    } catch (e) {
      debugPrint('ERROR sending session request: $e');
      rethrow;
    }
  }

  // Get Sent Requests (to check validation)
  static Future<List<Map<String, dynamic>>> getSentRequests() async {
    final user = currentUser;
    if (user == null) return [];

    try {
      final response = await _client
          .from('session_requests')
          .select('*, profiles:receiver_id(*)') // Join with receiver profile
          .eq('sender_id', user.id)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('ERROR fetching sent requests: $e');
      return [];
    }
  }

  // Get Received Requests
  static Future<List<Map<String, dynamic>>> getReceivedRequests() async {
    final user = currentUser;
    if (user == null) return [];

    try {
      final response = await _client
          .from('session_requests')
          .select('*, profiles:sender_id(*)') // Join with sender profile
          .eq('receiver_id', user.id)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('ERROR fetching received requests: $e');
      return [];
    }
  }

  // Get full details of any user (profile + skills) by their ID
  static Future<Map<String, dynamic>> getUserDetailsById(String userId) async {
    try {
      final profileFuture = _client
          .from('profiles')
          .select()
          .eq('id', userId)
          .single();

      final teachingFuture = _client
          .from('teaching_skills')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      final learningFuture = _client
          .from('learning_skills')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      final results = await Future.wait([
        profileFuture,
        teachingFuture,
        learningFuture,
      ]);

      return {
        'profile': results[0] as Map<String, dynamic>,
        'teaching_skills': List<Map<String, dynamic>>.from(results[1] as List),
        'learning_skills': List<Map<String, dynamic>>.from(results[2] as List),
      };
    } catch (e) {
      debugPrint('ERROR fetching user details: $e');
      rethrow;
    }
  }

  // Update Request Status
  static Future<void> updateRequestDates({
    required String requestId,
    required int durationDays,
    required List<DateTime> preferredDates,
  }) async {
    final user = currentUser;
    if (user == null) throw Exception('No user logged in');

    try {
      await _client
          .from('session_requests')
          .update({
            'duration_days': durationDays,
            'preferred_dates': preferredDates
                .map((d) => d.toIso8601String())
                .toList(),
            'last_updated_by': user.id,
          })
          .eq('id', requestId);
    } catch (e) {
      debugPrint('ERROR updating request dates: $e');
      rethrow;
    }
  }

  static Future<void> updateRequestStatus(
    String requestId,
    String status,
  ) async {
    try {
      await _client
          .from('session_requests')
          .update({'status': status})
          .eq('id', requestId);
    } catch (e) {
      debugPrint('ERROR updating request status: $e');
      rethrow;
    }
  }

  /// Accepts a session request AND saves an auto-generated Jitsi meeting room.
  /// Room format: peerlearn_session_{requestId}
  static Future<void> acceptSessionWithRoom(String requestId) async {
    final meetingRoom = 'peerlearn_session_$requestId';
    try {
      await _client.from('session_requests').update({
        'status': 'accepted',
        'meeting_room': meetingRoom,
      }).eq('id', requestId);
      debugPrint('Session accepted with room: $meetingRoom');
    } catch (e) {
      debugPrint('ERROR accepting session with room: $e');
      rethrow;
    }
  }

  /// Returns all accepted sessions where the current user is sender or receiver.
  static Future<List<Map<String, dynamic>>> getAcceptedSessions() async {
    final user = currentUser;
    if (user == null) return [];

    try {
      final asSender = await _client
          .from('session_requests')
          .select('*, profiles:receiver_id(*)')
          .eq('sender_id', user.id)
          .eq('status', 'accepted')
          .order('created_at', ascending: false);

      final asReceiver = await _client
          .from('session_requests')
          .select('*, profiles:sender_id(*)')
          .eq('receiver_id', user.id)
          .eq('status', 'accepted')
          .order('created_at', ascending: false);

      final combined = [
        ...List<Map<String, dynamic>>.from(asSender),
        ...List<Map<String, dynamic>>.from(asReceiver),
      ];
      // Sort newest first
      combined.sort((a, b) =>
          DateTime.parse(b['created_at']).compareTo(DateTime.parse(a['created_at'])));
      return combined;
    } catch (e) {
      debugPrint('ERROR fetching accepted sessions: $e');
      return [];
    }
  }

  // Format error messages for user-friendly display
  static String formatError(dynamic e) {
    if (e is PostgrestException) {
      // 23505 is the PostgreSQL error code for unique constraint violation
      if (e.code == '23505') {
        return 'You have already added this skill.';
      }
      return e.message;
    }
    return e.toString();
  }

  // --- Session Moderation & Feedback ---

  /// Saves a report against a session participant and invokes an edge function
  /// to send a background email notification.
  static Future<void> submitSessionReport({
    required String sessionRequestId,
    required String reportedUserId,
    required String reportedUserName,
    required String reason,
    String? details,
    String notifyEmail = 'harirajanncse@gmail.com',
  }) async {
    final user = currentUser;
    if (user == null) throw Exception('No user logged in');

    await _client.from('session_reports').insert({
      'session_request_id': sessionRequestId,
      'reporter_id': user.id,
      'reported_user_id': reportedUserId,
      'reason': reason,
      'details': details,
    });

    try {
      await _client.functions.invoke(
        'send-session-report-email',
        body: {
          'to': notifyEmail,
          'sessionRequestId': sessionRequestId,
          'reporterId': user.id,
          'reportedUserId': reportedUserId,
          'reportedUserName': reportedUserName,
          'reason': reason,
          'details': details,
          'reportedAt': DateTime.now().toIso8601String(),
        },
      );
    } catch (e) {
      // Keep report persisted even if email function is unavailable.
      debugPrint('WARN sending report email failed: $e');
    }
  }

  /// Saves a 1-5 star rating after/for a session participant.
  static Future<void> submitSessionRating({
    required String sessionRequestId,
    required String ratedUserId,
    required int rating,
    String? comment,
  }) async {
    final user = currentUser;
    if (user == null) throw Exception('No user logged in');
    if (rating < 1 || rating > 5) {
      throw Exception('Rating must be between 1 and 5');
    }

    await _client.from('session_ratings').insert({
      'session_request_id': sessionRequestId,
      'rater_id': user.id,
      'rated_user_id': ratedUserId,
      'rating': rating,
      'comment': comment,
    });
  }

  /// Returns average rating and count for a user.
  static Future<Map<String, dynamic>> getUserRatingSummary(
    String userId,
  ) async {
    try {
      final response = await _client
          .from('session_ratings')
          .select('rating')
          .eq('rated_user_id', userId);

      final rows = List<Map<String, dynamic>>.from(response);
      if (rows.isEmpty) {
        return {'average': 0.0, 'count': 0};
      }

      final total = rows.fold<double>(
        0,
        (sum, row) => sum + ((row['rating'] as num?)?.toDouble() ?? 0),
      );

      final avg = total / rows.length;
      return {'average': avg, 'count': rows.length};
    } catch (e) {
      debugPrint('ERROR fetching user rating summary: $e');
      return {'average': 0.0, 'count': 0};
    }
  }

  /// Returns rating summaries for multiple users keyed by user id.
  static Future<Map<String, Map<String, dynamic>>> getRatingsForUsers(
    List<String> userIds,
  ) async {
    if (userIds.isEmpty) return {};

    try {
      final response = await _client
          .from('session_ratings')
          .select('rated_user_id, rating')
          .inFilter('rated_user_id', userIds);

      final rows = List<Map<String, dynamic>>.from(response);
      final grouped = <String, List<double>>{};

      for (final row in rows) {
        final ratedUserId = row['rated_user_id'] as String?;
        final rating = (row['rating'] as num?)?.toDouble();
        if (ratedUserId == null || rating == null) continue;
        grouped.putIfAbsent(ratedUserId, () => []).add(rating);
      }

      final result = <String, Map<String, dynamic>>{};
      for (final userId in userIds) {
        final userRatings = grouped[userId] ?? <double>[];
        if (userRatings.isEmpty) {
          result[userId] = {'average': 0.0, 'count': 0};
        } else {
          final total = userRatings.fold<double>(0, (sum, r) => sum + r);
          result[userId] = {
            'average': total / userRatings.length,
            'count': userRatings.length,
          };
        }
      }

      return result;
    } catch (e) {
      debugPrint('ERROR fetching ratings for users: $e');
      final fallback = <String, Map<String, dynamic>>{};
      for (final userId in userIds) {
        fallback[userId] = {'average': 0.0, 'count': 0};
      }
      return fallback;
    }
  }
}
