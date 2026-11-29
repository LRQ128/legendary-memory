class Book {
  final int? id;
  final String name;
  final String icon;
  final DateTime createdAt;
  final String? remoteId;
  final int syncStatus;

  Book({
    this.id,
    required this.name,
    this.icon = 'menu_book',
    DateTime? createdAt,
    this.remoteId,
    this.syncStatus = 0,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'icon': icon,
        'createdAt': createdAt.toIso8601String(),
        'remoteId': remoteId,
        'syncStatus': syncStatus,
      };

  factory Book.fromMap(Map<String, dynamic> map) => Book(
        id: map['id'],
        name: map['name'],
        icon: map['icon'] ?? 'menu_book',
        createdAt: DateTime.parse(map['createdAt']),
        remoteId: map['remoteId'] as String?,
        syncStatus: map['syncStatus'] ?? 0,
      );
}
