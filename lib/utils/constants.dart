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

  static const String continueWithoutAccountLabel = 'Continue without account';
  static const String guestRestoreHint =
      'No login needed. Tasks are backed up with this phone’s device ID. '
      'After reinstall on the same phone, tap Continue without account to '
      'restore your history. Stay online once so the backup can save.';
  static const String guestModeMenuTitle =
      'No login · device ID backup on';
  static const String guestSignInMenuLabel =
      'Sign in to restore on any device';
  static const String guestSyncLocalOnly =
      'Device ID backup is on for this phone (no login needed)';
  static const String guestSyncPending =
      'Backing up tasks to this device ID…';
  static const String guestSyncOffline =
      'Offline — tasks stay on this phone; device ID backup resumes online';
  static const String guestSyncActive =
      'No login needed — device ID backup is active';
  static const String guestCloudUnavailable =
      'Could not start device ID backup without login. '
      'Enable Anonymous sign-in in Firebase Console. Tasks still work on this phone.';
}
