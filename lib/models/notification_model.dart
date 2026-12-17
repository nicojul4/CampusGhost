enum CampusNotificationType { info, inProgress, resolved }

class CampusNotification {
  const CampusNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.createdAt,
    this.isRead = false,
    this.type = CampusNotificationType.info,
  });

  final String id;
  final String title;
  final String message;
  final String category;
  final DateTime createdAt;
  final bool isRead;
  final CampusNotificationType type;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'message': message,
        'category': category,
        'createdAt': createdAt.toIso8601String(),
        'isRead': isRead,
        'type': type.name,
      };

  factory CampusNotification.fromJson(Map<String, dynamic> json) {
    return CampusNotification(
      id: json['id'] as String,
      title: json['title'] as String,
      message: json['message'] as String,
      category: json['category'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      isRead: json['isRead'] as bool? ?? false,
      type: CampusNotificationType.values.firstWhere(
        (type) => type.name == json['type'],
        orElse: () => CampusNotificationType.info,
      ),
    );
  }

  CampusNotification copyWith({
    String? id,
    String? title,
    String? message,
    String? category,
    DateTime? createdAt,
    bool? isRead,
    CampusNotificationType? type,
  }) {
    return CampusNotification(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      category: category ?? this.category,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
      type: type ?? this.type,
    );
  }
}
