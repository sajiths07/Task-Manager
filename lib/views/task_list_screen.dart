import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../controllers/auth_controller.dart';
import '../controllers/task_controller.dart';
import '../models/task_model.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../utils/enums.dart';
import 'task_details_screen.dart';
import 'task_form_screen.dart';

class TaskListScreen extends StatefulWidget {
  const TaskListScreen({super.key});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: AppConstants.searchDebounceMs),
      () {
        if (!mounted) return;
        context.read<TaskController>().setSearchQuery(value);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TaskController>(
      builder: (context, controller, _) {
        return Scaffold(
          backgroundColor: AppTheme.background,
          appBar: AppBar(
            title: Row(
              children: [
                _buildAppLogo(size: 32),
                const SizedBox(width: 10),
                const Text(AppConstants.appName),
              ],
            ),
            actions: [
              _buildSyncStatusIndicator(controller),
              _buildAccountMenu(context),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openForm(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('New Task'),
          ),
          body: Column(
            children: [
              _buildSearchField(),
              _buildFilterAndSort(controller),
              Expanded(child: _buildBody(controller)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAppLogo({double size = 32}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.asset(
        AppConstants.logoAsset,
        width: size,
        height: size,
        fit: BoxFit.cover,
      ),
    );
  }

  Widget _buildSyncStatusIndicator(TaskController controller) {
    if (controller.isSyncing) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }

    final auth = context.watch<AuthController>();
    if (!auth.isSignedIn && !auth.skippedAuth) {
      return const Tooltip(
        message: 'Local only — sign in or continue as guest to sync',
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Icon(Icons.cloud_off_outlined),
        ),
      );
    }

    if (!auth.isSignedIn && auth.skippedAuth) {
      if (!auth.isAnonymousGuest) {
        return const Tooltip(
          message: 'Guest mode — local only until cloud backup connects',
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Icon(Icons.cloud_off_outlined),
          ),
        );
      }
      if (!controller.isOnline || controller.hasPendingChanges) {
        return Tooltip(
          message: controller.isOnline
              ? 'Guest backup pending'
              : 'Offline — guest tasks saved locally',
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(Icons.cloud_off, color: AppTheme.priorityMedium),
          ),
        );
      }
      return const Tooltip(
        message: 'Guest device backup active',
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Icon(Icons.cloud_done, color: AppTheme.success),
        ),
      );
    }

    if (!controller.isOnline || controller.hasPendingChanges) {
      return Tooltip(
        message: controller.isOnline
            ? 'Pending changes to sync'
            : 'Offline — saved locally',
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Icon(Icons.cloud_off, color: AppTheme.priorityMedium),
        ),
      );
    }

    return const Tooltip(
      message: 'Online & synced',
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Icon(Icons.cloud_done, color: AppTheme.success),
      ),
    );
  }

  Widget _buildAccountMenu(BuildContext context) {
    final auth = context.watch<AuthController>();
    return PopupMenuButton<String>(
      tooltip: 'Account',
      onSelected: (value) async {
        if (value == 'signin') {
          auth.requestSignIn();
        } else if (value == 'signout') {
          await auth.signOut();
        }
      },
      itemBuilder: (context) {
        if (auth.isSignedIn) {
          return [
            PopupMenuItem(
              enabled: false,
              child: Text(
                auth.displayName?.isNotEmpty == true
                    ? '${auth.displayName}\n${auth.email ?? ''}'
                    : (auth.email ?? 'Signed in'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const PopupMenuItem(value: 'signout', child: Text('Sign out')),
          ];
        }
        return const [
          PopupMenuItem(
            enabled: false,
            child: Text('Guest mode (device backup)'),
          ),
          PopupMenuItem(value: 'signin', child: Text('Sign in to keep tasks')),
        ];
      },
      icon: Icon(
        auth.isSignedIn ? Icons.account_circle : Icons.account_circle_outlined,
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() {});
          _onSearchChanged(value);
        },
        decoration: InputDecoration(
          hintText: 'Search by title or description…',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear_rounded),
                  onPressed: () {
                    _searchController.clear();
                    context.read<TaskController>().setSearchQuery('');
                    setState(() {});
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildFilterAndSort(TaskController controller) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip(controller, TaskFilter.all, 'All'),
                  const SizedBox(width: 8),
                  _buildFilterChip(controller, TaskFilter.pending, 'Pending'),
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    controller,
                    TaskFilter.completed,
                    'Completed',
                  ),
                ],
              ),
            ),
          ),
          PopupMenuButton<TaskSort>(
            tooltip: 'Sort',
            initialValue: controller.activeSort,
            onSelected: controller.setSort,
            itemBuilder: (context) => const [
              PopupMenuItem(value: TaskSort.dueDate, child: Text('Due Date')),
              PopupMenuItem(value: TaskSort.priority, child: Text('Priority')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.sort_rounded, size: 20),
                  const SizedBox(width: 4),
                  Text(
                    controller.activeSort == TaskSort.dueDate
                        ? 'Due Date'
                        : 'Priority',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    TaskController controller,
    TaskFilter filter,
    String label,
  ) {
    final selected = controller.activeFilter == filter;
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => controller.setFilter(filter),
    );
  }

  Widget _buildBody(TaskController controller) {
    switch (controller.loadState) {
      case LoadState.loading:
        return const Center(child: CircularProgressIndicator());
      case LoadState.error:
        return _buildMessageState(
          icon: Icons.error_outline_rounded,
          iconColor: Theme.of(context).colorScheme.error,
          title: controller.errorMessage ?? 'Something went wrong',
          actionLabel: 'Retry',
          onAction: controller.loadTasks,
        );
      case LoadState.empty:
        return _buildMessageState(
          icon: null,
          title: AppConstants.emptyStateTitle,
          subtitle: AppConstants.emptyStateSubtitle,
          actionLabel: 'Create Task',
          onAction: () => _openForm(context),
          showLogo: true,
        );
      case LoadState.loaded:
        final visible = controller.visibleTasks;
        if (visible.isEmpty) {
          return _buildMessageState(
            icon: Icons.search_off_rounded,
            title: 'No matching tasks',
            subtitle: 'Try a different search or filter.',
          );
        }
        return _buildTaskList(controller, visible);
    }
  }

  Widget _buildMessageState({
    IconData? icon,
    Color? iconColor,
    required String title,
    String? subtitle,
    String? actionLabel,
    VoidCallback? onAction,
    bool showLogo = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showLogo) _buildAppLogo(size: 88),
            if (icon != null)
              Icon(icon, size: 56, color: iconColor ?? AppTheme.textSecondary),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textSecondary,
                    ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: onAction,
                icon: Icon(
                  actionLabel == 'Retry'
                      ? Icons.refresh_rounded
                      : Icons.add_rounded,
                ),
                label: Text(actionLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTaskList(TaskController controller, List<Task> tasks) {
    final dateFormat = DateFormat.MMMd();

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      itemCount: tasks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        return _buildTaskCard(controller, tasks[index], dateFormat);
      },
    );
  }

  Widget _buildTaskCard(
    TaskController controller,
    Task task,
    DateFormat dateFormat,
  ) {
    final priorityColor = Color(task.priority.colorValue);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final overdue = !task.isCompleted &&
        task.dueDate.isBefore(
          DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day),
        );
    final description = task.description.trim();

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(task),
      onDismissed: (_) => controller.deleteTask(task.id),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.error,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TaskDetailsScreen(taskId: task.id),
              ),
            );
          },
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: AppTheme.border),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 5,
                    decoration: BoxDecoration(
                      color: priorityColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(AppTheme.radiusMd),
                        bottomLeft: Radius.circular(AppTheme.radiusMd),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 12, 12, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Checkbox(
                            value: task.isCompleted,
                            onChanged: (_) =>
                                controller.toggleComplete(task.id),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  task.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        decoration: task.isCompleted
                                            ? TextDecoration.lineThrough
                                            : null,
                                        color: task.isCompleted
                                            ? muted
                                            : AppTheme.textPrimary,
                                      ),
                                ),
                                if (description.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: muted,
                                          height: 1.35,
                                        ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    _metaChip(
                                      icon: Icons.event_rounded,
                                      label: dateFormat.format(task.dueDate),
                                      color: overdue
                                          ? AppTheme.priorityHigh
                                          : muted,
                                    ),
                                    _priorityBadge(task.priority, priorityColor),
                                    if (task.isCompleted)
                                      _metaChip(
                                        icon: Icons.check_circle_rounded,
                                        label: 'Done',
                                        color: AppTheme.success,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: muted),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _metaChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _priorityBadge(TaskPriority priority, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        priority.label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }

  Future<bool> _confirmDelete(Task task) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('Remove "${task.title}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _openForm(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const TaskFormScreen(),
      ),
    );
  }
}
