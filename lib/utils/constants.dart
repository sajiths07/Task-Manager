class AppConstants {
  AppConstants._();

  static const String appName = 'TaskFlow';
  static const String logoAsset = 'assets/app_logo.png';
  static const String tasksBoxName = 'tasks_box';
  static const String firestoreCollection = 'tasks';
  static const String guestModePrefsKey = 'guest_mode_enabled';

  static const int taskHiveTypeId = 0;

  static const int searchDebounceMs = 350;

  static const String emptyStateTitle = 'No tasks yet';
  static const String emptyStateSubtitle =
      'Create your first task to get organized.';
}
