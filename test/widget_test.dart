import 'package:flutter_test/flutter_test.dart';

import 'package:task_manager/utils/enums.dart';
import 'package:task_manager/utils/validators.dart';

void main() {
  group('TaskPriority', () {
    test('sortWeight orders high > medium > low', () {
      expect(TaskPriority.high.sortWeight, greaterThan(TaskPriority.medium.sortWeight));
      expect(TaskPriority.medium.sortWeight, greaterThan(TaskPriority.low.sortWeight));
    });
  });

  group('TaskValidators', () {
    test('title requires min length', () {
      expect(TaskValidators.title(null), isNotNull);
      expect(TaskValidators.title('ab'), isNotNull);
      expect(TaskValidators.title('Buy milk'), isNull);
    });

    test('description enforces max length', () {
      expect(TaskValidators.description('ok'), isNull);
      expect(
        TaskValidators.description('x' * (TaskValidators.descriptionMaxLength + 1)),
        isNotNull,
      );
    });

    test('due date for new tasks rejects past dates', () {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      expect(
        TaskValidators.dueDate(yesterday, isNewTask: true),
        isNotNull,
      );
      expect(
        TaskValidators.dueDate(DateTime.now(), isNewTask: true),
        isNull,
      );
    });
  });
}
