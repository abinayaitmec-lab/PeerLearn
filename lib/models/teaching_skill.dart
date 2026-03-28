class TeachingSkill {
  final String id;
  final String userId;
  final String skillName;
  final String skillLevel;
  final DateTime createdAt;

  TeachingSkill({
    required this.id,
    required this.userId,
    required this.skillName,
    required this.skillLevel,
    required this.createdAt,
  });

  factory TeachingSkill.fromJson(Map<String, dynamic> json) {
    return TeachingSkill(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      skillName: json['skill_name'] as String,
      skillLevel: json['skill_level'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'skill_name': skillName,
      'skill_level': skillLevel,
    };
  }
}
