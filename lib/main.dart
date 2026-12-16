import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'configs/localization/app_localizations.dart';
import 'core/locale/locale_cubit.dart';
import 'core/notifications/notification_service.dart';
import 'core/notifications/reminder_cubit.dart';
import 'home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final notificationService = NotificationService();
  await notificationService.init();
  runApp(MyApp(notificationService: notificationService));
}

class MyApp extends StatelessWidget {
  final NotificationService? notificationService;

  const MyApp({super.key, this.notificationService});

  @override
  Widget build(BuildContext context) {
    final service = notificationService ?? NotificationService();
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => LocaleCubit()),
        BlocProvider(
          create: (context) => ReminderCubit(notificationService: service),
        ),
      ],
      child: BlocBuilder<LocaleCubit, LocaleState>(
        builder: (context, state) {
          return MaterialApp(
            title: 'أذكار',
            debugShowCheckedModeBanner: false,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [
              Locale('en'),
              Locale('ar'),
            ],
            locale: state.locale,
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
              useMaterial3: true,
              fontFamily: state.locale.languageCode == 'ar' ? 'Cairo' : 'Inter',
            ),
            home: const _ReminderLifecycleWrapper(child: HomeScreen()),
          );
        },
      ),
    );
  }
}

class _ReminderLifecycleWrapper extends StatefulWidget {
  final Widget child;

  const _ReminderLifecycleWrapper({required this.child});

  @override
  State<_ReminderLifecycleWrapper> createState() =>
      _ReminderLifecycleWrapperState();
}

class _ReminderLifecycleWrapperState extends State<_ReminderLifecycleWrapper>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshReminders());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshReminders();
    }
  }

  void _refreshReminders() {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;
    context.read<ReminderCubit>().refreshScheduleIfNeeded(
          notificationTitle: l10n.reminder_notification_title,
        );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
