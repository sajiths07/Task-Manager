import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../controllers/task_controller.dart';
import '../models/task_model.dart';
import '../utils/app_theme.dart';
import '../utils/enums.dart';
import 'task_form_screen.dart';

class TaskDetailsScreen extends StatelessWidget {
  const TaskDetailsScreen({super.key, required this.taskId});

  final String taskId;

  @override
  Widget build(BuildContext context) {
    return Consumer<TaskController>(
      builder: (context, controller, _) {
        final task = controller.getTaskById(taskId);
        if (task == null || task.pendingAction == PendingAction.delete) {
          return Scaffold(
            appBar: AppBar(title: const Text('Task')),
            body: const Center(child: Text('Task not found')),
          );
        }

        return Scaffold(
          backgroundColor: AppTheme.background,
          appBar: AppBar(
            title: const Text('Task Details'),
            actions: [
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _openEdit(context, task),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _confirmDelete(context, controller, task),
              ),
            ],
          ),
          body: _buildBody(context, controller, task),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    TaskController controller,
    Task task,
  ) {
    final dateFormat = DateFormat.yMMMEd().add_jm();
    final priorityColor = Color(task.priority.colorValue);
    final theme = Theme.of(context);
    final description = task.description.trim();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                task.title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  decoration:
                      task.isCompleted ? TextDecoration.lineThrough : null,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildBadge(
                    label: task.priority.label,
                    color: priorityColor,
                    icon: Icons.flag_rounded,
                  ),
                  _buildBadge(
                    label: task.isCompleted ? 'Completed' : 'Pending',
                    color: task.isCompleted
                        ? AppTheme.success
                        : AppTheme.textSecondary,
                    icon: task.isCompleted
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked,
                  ),
                  _buildBadge(
                    label: task.isSynced &&
                            task.pendingAction == PendingAction.none
                        ? 'Synced'
                        : 'Pending sync',
                    color: task.isSynced &&
                            task.pendingAction == PendingAction.none
                        ? AppTheme.success
                        : AppTheme.priorityMedium,
                    icon: task.isSynced &&
                            task.pendingAction == PendingAction.none
                        ? Icons.cloud_done_rounded
                        : Icons.cloud_upload_outlined,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Description', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Text(
                description.isEmpty ? 'No description added.' : description,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: description.isEmpty
                      ? theme.colorScheme.onSurfaceVariant
                      : null,
                  fontStyle:
                      description.isEmpty ? FontStyle.italic : FontStyle.normal,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            children: [
              _buildInfoRow(
                context,
                icon: Icons.event_rounded,
                label: 'Due date',
                value: DateFormat.yMMMEd().format(task.dueDate),
              ),
              const Divider(height: 24),
              _buildInfoRow(
                context,
                icon: Icons.schedule_rounded,
                label: 'Created',
                value: dateFormat.format(task.createdDate),
              ),
              const Divider(height: 24),
              _buildInfoRow(
                context,
                icon: Icons.update_rounded,
                label: 'Updated',
                value: dateFormat.format(task.updatedAt),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.tonalIcon(
          onPressed: () => controller.toggleComplete(task.id),
          icon: Icon(
            task.isCompleted
                ? Icons.undo_rounded
                : Icons.check_circle_outline_rounded,
          ),
          label: Text(
            task.isCompleted ? 'Mark as Incomplete' : 'Mark as Complete',
          ),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
        ),
      ],
    );
  }

  Widget _buildBadge({
    required String label,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppTheme.secondary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppTheme.textSecondary,
                    ),
              ),
              const SizedBox(height: 2),
              Text(value, style: Theme.of(context).textTheme.bodyLarge),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openEdit(BuildContext context, Task task) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TaskFormScreen(existingTask: task),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    TaskController controller,
    Task task,
  ) async {
    final confirmed = await showDialog<bool>(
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

    if (confirmed != true || !context.mounted) return;
    await controller.deleteTask(task.id);
    if (!context.mounted) return;
    Navigator.of(context).pop();
  }
}
