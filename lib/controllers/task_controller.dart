import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';

import '../models/task_model.dart';
import '../services/firestore_service.dart';
import '../services/local_db_service.dart';
import '../services/sync_service.dart';
import '../utils/enums.dart';
import 'auth_controller.dart';
import 'connectivity_controller.dart';

class TaskController extends ChangeNotifier with WidgetsBindingObserver {
  TaskController({
    required this.connectivity,
    required this.auth,
    LocalDbService? localDb,
    FirestoreService? firestore,
    SyncService? syncService,
  })  : _localDb = localDb ?? LocalDbService.instance,
        _firestore = firestore ?? FirestoreService(),
        _syncService = syncService ?? SyncService() {
    connectivity.addListener(_onConnectivityChanged);
    auth.addListener(_onAuthChanged);
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  final ConnectivityController connectivity;
  final AuthController auth;
  final LocalDbService _localDb;
  final FirestoreService _firestore;
  final SyncService _syncService;
  final Uuid _uuid = const Uuid();

  static const Duration _syncTimeout = Duration(seconds: 25);

  List<Task> _tasks = [];
  LoadState _loadState = LoadState.loading;
  String? _errorMessage;
  String _searchQuery = '';
  TaskFilter _activeFilter = TaskFilter.all;
  TaskSort _activeSort = TaskSort.dueDate;
  bool _isSyncing = false;
  bool _firebaseAvailable = true;
  String? _boundUid;

  List<Task> get tasks => List.unmodifiable(_tasks);
  LoadState get loadState => _loadState;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  TaskFilter get activeFilter => _activeFilter;
  TaskSort get activeSort => _activeSort;
  bool get isSyncing => _isSyncing;
  bool get isOnline => connectivity.isOnline;
  bool get canCloudSync =>
      auth.ownerId != null &&
      auth.ownerId!.isNotEmpty &&
      _firebaseAvailable &&
      connectivity.isOnline &&
      (auth.isSignedIn || auth.canDeviceIdBackup);
  bool get hasPendingChanges =>
      _tasks.any((t) => t.pendingAction != PendingAction.none);

  List<Task> get visibleTasks {
    var list = _tasks
        .where((t) => t.pendingAction != PendingAction.delete)
        .toList();

    final query = _searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      list = list
          .where(
            (t) =>
                t.title.toLowerCase().contains(query) ||
                t.description.toLowerCase().contains(query),
          )
          .toList();
    }

    switch (_activeFilter) {
      case TaskFilter.completed:
        list = list.where((t) => t.isCompleted).toList();
      case TaskFilter.pending:
        list = list.where((t) => !t.isCompleted).toList();
      case TaskFilter.all:
        break;
    }

    switch (_activeSort) {
      case TaskSort.dueDate:
        list.sort((a, b) => a.dueDate.compareTo(b.dueDate));
      case TaskSort.priority:
        list.sort(
          (a, b) => b.priority.sortWeight.compareTo(a.priority.sortWeight),
        );
    }

    return list;
  }

  Future<void> _init() async {
    await loadTasks();
    if (auth.isGuestSession) {
      await auth.ensureDeviceIdBackup();
    }
    final owner = auth.ownerId;
    if (owner != null && owner.isNotEmpty) {
      _boundUid = owner;
      await _claimLocalTasksForUser(owner);
    }
    await _syncIfPossible();
  }

  void _onAuthChanged() {
    final owner = auth.ownerId;
    final migrationFrom =
        auth.isSignedIn ? auth.takePendingMigrationOwnerId() : null;
    final ownerChanged = owner != _boundUid || migrationFrom != null;

    if (ownerChanged) {
      _boundUid = owner;
      if (owner != null && owner.isNotEmpty) {
        () async {
          _firebaseAvailable = true;
          if (migrationFrom != null && migrationFrom != owner) {
            await _migrateOwner(fromId: migrationFrom, toId: owner);
          }
          await _claimLocalTasksForUser(owner);
          await _syncIfPossible();
        }();
      } else {
        loadTasks();
      }
    } else if (auth.canDeviceIdBackup || auth.isSignedIn) {
      _firebaseAvailable = true;
      unawaited(_syncIfPossible());
    }
    notifyListeners();
  }

  void _onConnectivityChanged() {
    if (connectivity.isOnline && connectivity.justCameOnline) {
      connectivity.acknowledgeOnlineTransition();
      if (auth.isGuestSession) {
        unawaited(auth.ensureDeviceIdBackup().then((_) => _syncIfPossible()));
      } else {
        _syncIfPossible();
      }
    }
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (auth.isGuestSession) {
        unawaited(auth.ensureDeviceIdBackup().then((_) => _syncIfPossible()));
      } else {
        _syncIfPossible();
      }
    }
  }

  Future<void> _syncIfPossible() async {
    if (!canCloudSync) return;
    await syncPendingChanges();
    await _reconcileWithFirestore();
  }

  Future<void> _claimLocalTasksForUser(String uid) async {
    final all = await _localDb.getAllTasks();
    for (final task in all) {
      if (task.userId.isNotEmpty && task.userId != uid) continue;
      if (task.userId == uid) continue;

      final action = task.pendingAction != PendingAction.none
          ? task.pendingAction
          : (task.isSynced ? PendingAction.update : PendingAction.create);

      await _localDb.saveTask(
        task.copyWith(
          userId: uid,
          isSynced: false,
          pendingAction: action,
        ),
      );
    }
    _tasks = await _tasksForCurrentUser();
    _updateLoadStateFromLocal();
    notifyListeners();
  }

  Future<void> _migrateOwner({
    required String fromId,
    required String toId,
  }) async {
    try {
      if (_firebaseAvailable && connectivity.isOnline) {
        final remote =
            await _firestore.fetchTasks(fromId).timeout(_syncTimeout);
        for (final task in remote) {
          final moved = task.copyWith(
            userId: toId,
            isSynced: true,
            pendingAction: PendingAction.none,
            updatedAt: DateTime.now(),
          );
          try {
            await _firestore.updateTask(moved).timeout(_syncTimeout);
            await _localDb.saveTask(moved);
          } catch (_) {
            await _localDb.saveTask(
              moved.copyWith(
                isSynced: false,
                pendingAction: PendingAction.create,
              ),
            );
          }
        }
      }
    } catch (_) {
    }

    final all = await _localDb.getAllTasks();
    for (final task in all) {
      if (task.userId != fromId) continue;
      final action = task.pendingAction != PendingAction.none
          ? task.pendingAction
          : (task.isSynced ? PendingAction.update : PendingAction.create);
      await _localDb.saveTask(
        task.copyWith(
          userId: toId,
          isSynced: false,
          pendingAction: action,
        ),
      );
    }
  }

  Future<void> loadTasks() async {
    _loadState = LoadState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      _tasks = await _tasksForCurrentUser();
      _updateLoadStateFromLocal();
    } catch (e) {
      _errorMessage = 'Failed to load local tasks: $e';
      _loadState = _tasks.isEmpty ? LoadState.error : LoadState.loaded;
    }
    notifyListeners();
  }

  Future<List<Task>> _tasksForCurrentUser() async {
    final all = await _localDb.getAllTasks();
    final uid = auth.ownerId;
    if (uid == null) return all;
    return all.where((t) => t.userId.isEmpty || t.userId == uid).toList();
  }

  void _updateLoadStateFromLocal() {
    final visible = _tasks
        .where((t) => t.pendingAction != PendingAction.delete)
        .toList();
    if (visible.isEmpty) {
      _loadState = LoadState.empty;
    } else {
      _loadState = LoadState.loaded;
    }
  }

  Future<void> _reconcileWithFirestore() async {
    final uid = auth.ownerId;
    if (!canCloudSync || uid == null) return;

    try {
      final remote = await _firestore.fetchTasks(uid).timeout(_syncTimeout);
      final localById = {for (final t in _tasks) t.id: t};
      final remoteIds = <String>{};

      for (final remoteTask in remote) {
        remoteIds.add(remoteTask.id);
        final local = localById[remoteTask.id];

        if (local == null) {
          await _localDb.saveTask(remoteTask);
          continue;
        }

        if (local.pendingAction != PendingAction.none) {
          continue;
        }

        if (remoteTask.updatedAt.isAfter(local.updatedAt)) {
          await _localDb.saveTask(remoteTask);
        } else if (local.updatedAt.isAfter(remoteTask.updatedAt)) {
          await _localDb.saveTask(
            local.copyWith(
              pendingAction: PendingAction.update,
              isSynced: false,
              userId: uid,
            ),
          );
        }
      }

      for (final local in _tasks) {
        if (!remoteIds.contains(local.id) &&
            local.pendingAction == PendingAction.none &&
            local.isSynced &&
            (local.userId.isEmpty || local.userId == uid)) {
          await _localDb.deleteTask(local.id);
        }
      }

      _tasks = await _tasksForCurrentUser();
      _updateLoadStateFromLocal();
      _errorMessage = null;
      notifyListeners();
    } on TimeoutException {
      notifyListeners();
    } on FirestoreException catch (e) {
      _firebaseAvailable = e.message.toLowerCase().contains('not been')
          ? false
          : _firebaseAvailable;
      if (_tasks
          .where((t) => t.pendingAction != PendingAction.delete)
          .isEmpty) {
        _loadState = LoadState.empty;
        _errorMessage = null;
      } else {
        _errorMessage = e.message;
        _loadState = LoadState.loaded;
      }
      notifyListeners();
    } catch (e) {
      if (!auth.canDeviceIdBackup) {
        _firebaseAvailable = false;
      }
      if (_tasks.isEmpty) {
        _loadState = LoadState.empty;
      }
      notifyListeners();
    }
  }

  Future<void> syncPendingChanges() async {
    if (!canCloudSync) return;
    if (_isSyncing) return;

    _isSyncing = true;
    notifyListeners();

    try {
      await _syncService.syncPendingChanges().timeout(_syncTimeout);
      _tasks = await _tasksForCurrentUser();
      _updateLoadStateFromLocal();
    } catch (_) {
      return;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> createTask(Task input) async {
    final now = DateTime.now();
    final task = input.copyWith(
      id: input.id.isEmpty ? _uuid.v4() : input.id,
      title: input.title.trim(),
      description: input.description.trim(),
      createdDate: input.createdDate,
      updatedAt: now,
      isSynced: false,
      pendingAction: PendingAction.create,
      userId: auth.ownerId ?? '',
    );

    await _localDb.saveTask(task);
    _tasks = await _tasksForCurrentUser();
    _updateLoadStateFromLocal();
    notifyListeners();

    await _tryImmediateSync(task);
  }

  Future<void> editTask(Task task) async {
    final updated = task.copyWith(
      updatedAt: DateTime.now(),
      isSynced: false,
      pendingAction: task.pendingAction == PendingAction.create
          ? PendingAction.create
          : PendingAction.update,
      userId: task.userId.isNotEmpty ? task.userId : (auth.ownerId ?? ''),
    );

    await _localDb.saveTask(updated);
    _tasks = await _tasksForCurrentUser();
    _updateLoadStateFromLocal();
    notifyListeners();

    await _tryImmediateSync(updated);
  }

  Future<void> deleteTask(String id) async {
    final existing = await _localDb.getTaskById(id);
    if (existing == null) return;

    if (existing.pendingAction == PendingAction.create) {
      await _localDb.deleteTask(id);
    } else {
      final marked = existing.copyWith(
        pendingAction: PendingAction.delete,
        isSynced: false,
        updatedAt: DateTime.now(),
        userId: existing.userId.isNotEmpty
            ? existing.userId
            : (auth.ownerId ?? ''),
      );
      await _localDb.saveTask(marked);
    }

    _tasks = await _tasksForCurrentUser();
    _updateLoadStateFromLocal();
    notifyListeners();

    if (canCloudSync) {
      await syncPendingChanges();
    }
  }

  Future<void> toggleComplete(String id) async {
    final existing = await _localDb.getTaskById(id);
    if (existing == null || existing.pendingAction == PendingAction.delete) {
      return;
    }

    final updated = existing.copyWith(
      isCompleted: !existing.isCompleted,
      updatedAt: DateTime.now(),
      isSynced: false,
      pendingAction: existing.pendingAction == PendingAction.create
          ? PendingAction.create
          : PendingAction.update,
      userId: existing.userId.isNotEmpty
          ? existing.userId
          : (auth.ownerId ?? ''),
    );

    await _localDb.saveTask(updated);
    _tasks = await _tasksForCurrentUser();
    _updateLoadStateFromLocal();
    notifyListeners();

    await _tryImmediateSync(updated);
  }

  Future<void> _tryImmediateSync(Task task) async {
    if (!canCloudSync || task.userId.isEmpty) return;

    try {
      switch (task.pendingAction) {
        case PendingAction.create:
          await _firestore.addTask(task).timeout(_syncTimeout);
          await _localDb.saveTask(
            task.copyWith(
              pendingAction: PendingAction.none,
              isSynced: true,
            ),
          );
        case PendingAction.update:
          await _firestore.updateTask(task).timeout(_syncTimeout);
          await _localDb.saveTask(
            task.copyWith(
              pendingAction: PendingAction.none,
              isSynced: true,
            ),
          );
        case PendingAction.delete:
          await _firestore.deleteTask(task.id).timeout(_syncTimeout);
          await _localDb.deleteTask(task.id);
        case PendingAction.none:
          break;
      }
      _tasks = await _tasksForCurrentUser();
      _updateLoadStateFromLocal();
      notifyListeners();
    } on TimeoutException {
      return;
    } on FirestoreException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
    } catch (_) {
      if (!auth.canDeviceIdBackup) {
        _firebaseAvailable = false;
      }
    }
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void setFilter(TaskFilter filter) {
    if (_activeFilter == filter) return;
    _activeFilter = filter;
    notifyListeners();
  }

  void setSort(TaskSort sort) {
    if (_activeSort == sort) return;
    _activeSort = sort;
    notifyListeners();
  }

  Task? getTaskById(String id) {
    try {
      return _tasks.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    connectivity.removeListener(_onConnectivityChanged);
    auth.removeListener(_onAuthChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
