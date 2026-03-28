class LearningSkill {
  final String id;
  final String userId;
  final String skillName;
  final String preferredLevel;
  final DateTime createdAt;

  LearningSkill({
    required this.id,
    required this.userId,
    required this.skillName,
    required this.preferredLevel,
    required this.createdAt,
  });

  factory LearningSkill.fromJson(Map<String, dynamic> json) {
    return LearningSkill(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      skillName: json['skill_name'] as String,
      preferredLevel: json['preferred_level'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'skill_name': skillName,
      'preferred_level': preferredLevel,
    };
  }
}
