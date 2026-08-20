import '../utils/enums.dart';
import 'firestore_service.dart';
import 'local_db_service.dart';

class SyncService {
  SyncService({
    LocalDbService? localDb,
    FirestoreService? firestore,
  })  : _localDb = localDb ?? LocalDbService.instance,
        _firestore = firestore ?? FirestoreService();

  final LocalDbService _localDb;
  final FirestoreService _firestore;

  Future<bool> syncPendingChanges() async {
    final pending = (await _localDb.getPendingTasks())
        .where((t) => t.userId.isNotEmpty)
        .toList();
    if (pending.isEmpty) return true;

    final ordered = [
      ...pending.where((t) => t.pendingAction == PendingAction.create),
      ...pending.where((t) => t.pendingAction == PendingAction.update),
      ...pending.where((t) => t.pendingAction == PendingAction.delete),
    ];

    var allSucceeded = true;

    for (final task in ordered) {
      try {
        switch (task.pendingAction) {
          case PendingAction.create:
            await _firestore.addTask(task);
            await _localDb.saveTask(
              task.copyWith(
                pendingAction: PendingAction.none,
                isSynced: true,
              ),
            );
          case PendingAction.update:
            await _firestore.updateTask(task);
            await _localDb.saveTask(
              task.copyWith(
                pendingAction: PendingAction.none,
                isSynced: true,
              ),
            );
          case PendingAction.delete:
            await _firestore.deleteTask(task.id);
            await _localDb.deleteTask(task.id);
          case PendingAction.none:
            break;
        }
      } on FirestoreException {
        allSucceeded = false;
      } catch (_) {
        allSucceeded = false;
      }
    }

    return allSucceeded;
  }
}
