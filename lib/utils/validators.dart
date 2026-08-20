class TaskValidators {
  TaskValidators._();

  static const int titleMinLength = 3;
  static const int descriptionMaxLength = 500;

  static String? title(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Title is required';
    }
    if (trimmed.length < titleMinLength) {
      return 'Title must be at least $titleMinLength characters';
    }
    return null;
  }

  static String? description(String? value) {
    final text = value ?? '';
    if (text.length > descriptionMaxLength) {
      return 'Description must be at most $descriptionMaxLength characters';
    }
    return null;
  }

  static String? dueDate(DateTime? value, {required bool isNewTask}) {
    if (value == null) {
      return 'Due date is required';
    }
    if (isNewTask) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final due = DateTime(value.year, value.month, value.day);
      if (due.isBefore(today)) {
        return 'Due date must be today or later';
      }
    }
    return null;
  }

  static String? priority(Object? value) {
    if (value == null) {
      return 'Priority is required';
    }
    return null;
  }
}
