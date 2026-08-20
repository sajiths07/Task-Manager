import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive/hive.dart';

import '../utils/constants.dart';
import '../utils/enums.dart';

class Task {
  final String id;
  final String title;
  final String description;
  final TaskPriority priority;
  final DateTime dueDate;
  final bool isCompleted;
  final DateTime createdDate;
  final DateTime updatedAt;
  final bool isSynced;
  final PendingAction pendingAction;
  final String userId;

  const Task({
    required this.id,
    required this.title,
    this.description = '',
    required this.priority,
    required this.dueDate,
    this.isCompleted = false,
    required this.createdDate,
    required this.updatedAt,
    this.isSynced = false,
    this.pendingAction = PendingAction.none,
    this.userId = '',
  });

  Task copyWith({
    String? id,
    String? title,
    String? description,
    TaskPriority? priority,
    DateTime? dueDate,
    bool? isCompleted,
    DateTime? createdDate,
    DateTime? updatedAt,
    bool? isSynced,
    PendingAction? pendingAction,
    String? userId,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      dueDate: dueDate ?? this.dueDate,
      isCompleted: isCompleted ?? this.isCompleted,
      createdDate: createdDate ?? this.createdDate,
      updatedAt: updatedAt ?? this.updatedAt,
      isSynced: isSynced ?? this.isSynced,
      pendingAction: pendingAction ?? this.pendingAction,
      userId: userId ?? this.userId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'priority': priority.name,
      'dueDate': Timestamp.fromDate(dueDate),
      'isCompleted': isCompleted,
      'createdDate': Timestamp.fromDate(createdDate),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'isSynced': true,
      'pendingAction': PendingAction.none.name,
      'userId': userId,
    };
  }

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      priority: TaskPriority.fromString(
        json['priority'] as String? ?? TaskPriority.medium.name,
      ),
      dueDate: _parseDate(json['dueDate']) ?? DateTime.now(),
      isCompleted: json['isCompleted'] as bool? ?? false,
      createdDate: _parseDate(json['createdDate']) ?? DateTime.now(),
      updatedAt: _parseDate(json['updatedAt']) ??
          _parseDate(json['createdDate']) ??
          DateTime.now(),
      isSynced: true,
      pendingAction: PendingAction.none,
      userId: json['userId'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'priority': priority.name,
      'dueDate': dueDate.toIso8601String(),
      'isCompleted': isCompleted,
      'createdDate': createdDate.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'isSynced': isSynced,
      'pendingAction': pendingAction.name,
      'userId': userId,
    };
  }

  factory Task.fromMap(Map<String, dynamic> map) {
    return Task(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      priority: TaskPriority.fromString(
        map['priority'] as String? ?? TaskPriority.medium.name,
      ),
      dueDate: DateTime.tryParse(map['dueDate'] as String? ?? '') ??
          DateTime.now(),
      isCompleted: map['isCompleted'] as bool? ?? false,
      createdDate: DateTime.tryParse(map['createdDate'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(map['updatedAt'] as String? ?? '') ??
          DateTime.tryParse(map['createdDate'] as String? ?? '') ??
          DateTime.now(),
      isSynced: map['isSynced'] as bool? ?? false,
      pendingAction: PendingAction.fromString(
        map['pendingAction'] as String? ?? PendingAction.none.name,
      ),
      userId: map['userId'] as String? ?? '',
    );
  }

  factory Task.fromHive(Map<dynamic, dynamic> hiveMap) {
    return Task.fromMap(Map<String, dynamic>.from(hiveMap));
  }

  static DateTime? _parseDate(Object? value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Task && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class TaskHiveAdapter extends TypeAdapter<Task> {
  @override
  final int typeId = AppConstants.taskHiveTypeId;

  @override
  Task read(BinaryReader reader) {
    final map = reader.readMap();
    return Task.fromHive(map);
  }

  @override
  void write(BinaryWriter writer, Task obj) {
    writer.writeMap(obj.toMap());
  }
}
