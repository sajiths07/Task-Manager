
import 'app_theme.dart';

enum TaskPriority {
  low,
  medium,
  high;

  String get label {
    switch (this) {
      case TaskPriority.low:
        return 'Low';
      case TaskPriority.medium:
        return 'Medium';
      case TaskPriority.high:
        return 'High';
    }
  }

  int get colorValue {
    switch (this) {
      case TaskPriority.low:
        return AppTheme.priorityLow.toARGB32();
      case TaskPriority.medium:
        return AppTheme.priorityMedium.toARGB32();
      case TaskPriority.high:
        return AppTheme.priorityHigh.toARGB32();
    }
  }

  int get sortWeight {
    switch (this) {
      case TaskPriority.high:
        return 3;
      case TaskPriority.medium:
        return 2;
      case TaskPriority.low:
        return 1;
    }
  }

  static TaskPriority fromString(String value) {
    return TaskPriority.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TaskPriority.medium,
    );
  }
}

enum PendingAction {
  none,
  create,
  update,
  delete;

  static PendingAction fromString(String value) {
    return PendingAction.values.firstWhere(
      (e) => e.name == value,
      orElse: () => PendingAction.none,
    );
  }
}

enum TaskFilter { all, completed, pending }

enum TaskSort { dueDate, priority }

enum LoadState { loading, loaded, empty, error }
