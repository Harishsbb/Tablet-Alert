import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'services/database_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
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

/// Root widget for the offline Tablet Alert (Mom & Dad Health Reminder) app.
class MomDadHealthReminderApp extends StatelessWidget {
  const MomDadHealthReminderApp({super.key});

  @override
  Widget build(BuildContext context) {
    final fTheme = AppTheme.foruiLight;
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      localizationsDelegates: FLocalizations.localizationsDelegates,
      supportedLocales: FLocalizations.supportedLocales,
      theme: AppTheme.materialLight,
      builder: (context, child) => FTheme(
        data: fTheme,
        child: FToaster(
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
