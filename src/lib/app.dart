import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/holiday_calendar.dart';
import 'services/reminder_service.dart';
import 'services/state_store.dart';

class PunchApp extends StatelessWidget {
  final StateStore store;
  final HolidayCalendar calendar;
  final ReminderService reminders;

  const PunchApp({
    super.key,
    required this.store,
    required this.calendar,
    required this.reminders,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '打卡助手',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D32)),
        useMaterial3: true,
      ),
      home: HomeScreen(store: store, calendar: calendar, reminders: reminders),
    );
  }
}
