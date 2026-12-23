import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/database_service.dart';
import 'services/notification_service.dart';
import 'utils/constants.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize offline Hive database and local notification scheduling.
  await DatabaseService.instance.init();
  await NotificationService.instance.init();
  await NotificationService.instance.requestPermissions();

  // Reschedule all active medicine and checkup reminders on startup to handle
  // date changes, app restarts, and avoid duplicate or expired notifications.
  await NotificationService.instance.rescheduleAllNotifications(
    medicines: DatabaseService.instance.getAllMedicines(),
    checkups: DatabaseService.instance.getAllCheckups(),
  );

  runApp(const MomDadHealthReminderApp());
}

/// Root widget for the offline Mom & Dad Health Reminder Android tablet app.
class MomDadHealthReminderApp extends StatelessWidget {
  const MomDadHealthReminderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppConstants.buildTheme(),
      home: const HomeScreen(),
    );
  }
}
