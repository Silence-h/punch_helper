import 'package:flutter/material.dart';

import 'app.dart';
import 'services/holiday_calendar.dart';
import 'services/reminder_service.dart';
import 'services/state_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final store = await StateStore.create();
  final calendar = await HolidayCalendar.load();
  final reminders = ReminderService(store: store, calendar: calendar);
  await reminders.initialize();
  await reminders.rescheduleAll();

  runApp(PunchApp(store: store, calendar: calendar, reminders: reminders));
}
