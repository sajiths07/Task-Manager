import 'package:hive_flutter/hive_flutter.dart';

import '../models/task_model.dart';
import '../utils/constants.dart';
import '../utils/enums.dart';

class LocalDbService {
  LocalDbService._();
  static final LocalDbService instance = LocalDbService._();

  Box<Task>? _box;

  Box<Task> get _tasksBox {
    final box = _box;
    if (box == null || !box.isOpen) {
      throw StateError(
        'Hive tasks box is not initialized. Call initHive() first.',
      );
    }
    return box;
  }

  Future<void> initHive() async {
    await Hive.initFlutter();
    if (!Hive.isAdapterRegistered(AppConstants.taskHiveTypeId)) {
      Hive.registerAdapter(TaskHiveAdapter());
    }
    _box = await Hive.openBox<Task>(AppConstants.tasksBoxName);
  }

  Future<List<Task>> getAllTasks() async {
    return _tasksBox.values.toList();
  }

  Future<Task?> getTaskById(String id) async {
    return _tasksBox.get(id);
  }

  Future<void> saveTask(Task task) async {
    await _tasksBox.put(task.id, task);
  }

  Future<void> deleteTask(String id) async {
    await _tasksBox.delete(id);
  }

  Future<void> clearAll() async {
    await _tasksBox.clear();
  }

  Future<List<Task>> getPendingTasks() async {
    return _tasksBox.values
        .where((t) => t.pendingAction != PendingAction.none)
        .toList();
  }
}
