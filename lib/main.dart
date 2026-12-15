import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;
import 'package:material_ui/material_ui.dart' as material;
import 'package:svitlo/app_storage_repository.dart';
import 'package:svitlo/app_localization.dart';
import 'package:svitlo/queue_lookup_repository.dart';
import 'package:svitlo/queue_schedule_repository.dart';
import 'package:svitlo/schedule_notification_service.dart';
import 'package:svitlo/schedule_reminder_plan.dart';
import 'package:svitlo/schedule_change_detector.dart';
import 'package:svitlo/schedule_image_repository.dart';
import 'package:svitlo/schedule_widget_sync.dart';
import 'package:url_launcher/url_launcher.dart';

// This page is embedded by Volynoblenergo's official schedule page.
const String scheduleWidgetUrl =
    'https://voe-poweron.inneti.net/schedule_queues';
const String officialSchedulePageUrl =
    'https://energy.volyn.ua/spozhyvacham/perervy-u-elektropostachanni/'
    'hrafik-vidkliuchen/';
const Duration _autoRefreshInterval = Duration(minutes: 1);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && Platform.isAndroid) {
    await ScheduleNotificationService.instance.initialize();
  }
  runApp(const VolynOutagesApp());
}

class VolynOutagesApp extends StatefulWidget {
  const VolynOutagesApp({super.key});

  @override
  State<VolynOutagesApp> createState() => _VolynOutagesAppState();
}

class _VolynOutagesAppState extends State<VolynOutagesApp> {
  final _preferences = AppStorageRepository();
  late final ThemeData _lightTheme = _buildAppTheme(Brightness.light);
  late final ThemeData _darkTheme = _buildAppTheme(Brightness.dark);
  ThemeMode _themeMode = ThemeMode.system;
  String _languageCode = 'uk';

  @override
  void initState() {
    super.initState();
    unawaited(_restoreThemeMode());
    unawaited(_restoreLanguageCode());
  }

  Future<void> _restoreThemeMode() async {
    try {
      final savedMode = await _preferences.readThemeMode();
      if (!mounted || savedMode == null) return;
      setState(() {
        _themeMode = switch (savedMode) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        };
      });
    } on AppStorageException catch (error) {
      debugPrint('Could not read the theme preference: ${error.message}');
    } on FileSystemException catch (error) {
      debugPrint('Could not read the theme preference: $error');
    } on PlatformException catch (error) {
      debugPrint('Could not access the theme preference: $error');
    }
  }

  Future<void> _restoreLanguageCode() async {
    try {
      final languageCode = await _preferences.readLanguageCode();
      if (!mounted) return;
      setState(() => _languageCode = languageCode);
    } on AppStorageException catch (error) {
      debugPrint('Could not read the app language: ${error.message}');
    } on FileSystemException catch (error) {
      debugPrint('Could not read the app language: $error');
    } on PlatformException catch (error) {
      debugPrint('Could not access the app language: $error');
    }
  }

  Future<void> _saveThemeMode(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    await _preferences.saveThemeMode(mode.name);
  }

  Future<void> _saveLanguageCode(String languageCode) async {
    setState(() => _languageCode = languageCode);
    await _preferences.saveLanguageCode(languageCode);
  }

  @override
  Widget build(BuildContext context) {
    return AppLanguageScope(
      languageCode: _languageCode,
      child: MaterialApp(
        title: localizeAppText('Відключення Волині', _languageCode),
        debugShowCheckedModeBanner: false,
        theme: _lightTheme,
        darkTheme: _darkTheme,
        themeMode: _themeMode,
        themeAnimationDuration: Duration.zero,
        home: kIsWeb
            ? const ScheduleBrowserFallback()
            : SchedulePage(
                themeMode: _themeMode,
                onThemeModeChanged: _saveThemeMode,
                languageCode: _languageCode,
                onLanguageCodeChanged: _saveLanguageCode,
              ),
      ),
    );
  }
}

ThemeData _buildAppTheme(Brightness brightness) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFFFF9E32),
    brightness: brightness,
  );
  final isLight = brightness == Brightness.light;
  final pageColor = isLight ? const Color(0xFFF5F5F7) : const Color(0xFF1C1C1E);
  final cardColor = isLight ? Colors.white : const Color(0xFF2C2C2E);
  final inputColor = isLight
      ? const Color(0xFFF0F0F2)
      : const Color(0xFF38383A);
  final cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(18),
    side: BorderSide(color: colorScheme.outlineVariant),
  );

  return ThemeData(
    colorScheme: colorScheme,
    scaffoldBackgroundColor: pageColor,
    useMaterial3: true,
    appBarTheme: AppBarTheme(
      backgroundColor: pageColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 20,
    ),
    cardTheme: CardThemeData(
      color: cardColor,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: cardShape,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cardColor,
      indicatorColor: colorScheme.secondaryContainer,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: inputColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

class ScheduleBrowserFallback extends StatelessWidget {
  const ScheduleBrowserFallback({super.key});

  Future<void> _openOfficialSchedule(BuildContext context) async {
    final opened = await launchUrl(
      Uri.parse(scheduleWidgetUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: LocalizedText('Не вдалося відкрити офіційний сайт.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const LocalizedText('Графік відключень')),
      body: Column(
        children: [
          const _ForecastNotice(),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.open_in_browser,
                      size: 48,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    LocalizedText(
                      'Вбудований перегляд графіка доступний у мобільному '
                      'застосунку. У браузері відкрийте офіційний сайт окремо.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _openOfficialSchedule(context),
                      icon: const Icon(Icons.open_in_new),
                      label: const LocalizedText('Відкрити офіційний графік'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SchedulePage extends StatefulWidget {
  const SchedulePage({
    super.key,
    this.loadSchedule,
    this.loadScheduleForDay,
    this.storage,
    this.lookupQueue,
    this.themeMode = ThemeMode.system,
    this.onThemeModeChanged,
    this.languageCode = 'uk',
    this.onLanguageCodeChanged,
  });

  final Future<OfficialScheduleImage> Function()? loadSchedule;
  final Future<OfficialScheduleImage> Function(ScheduleDay day)?
  loadScheduleForDay;
  final AppStorageRepository? storage;
  final OfficialQueueLookup? lookupQueue;
  final ThemeMode themeMode;
  final Future<void> Function(ThemeMode mode)? onThemeModeChanged;
  final String languageCode;
  final Future<void> Function(String languageCode)? onLanguageCodeChanged;

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage>
    with WidgetsBindingObserver {
  late Future<OfficialScheduleImage> _scheduleFuture;
  late final AppStorageRepository? _storage;
  String? _savedQueue;
  String? _selectedQueue;
  ScheduleDay _selectedDay = ScheduleDay.today;
  int _selectedTabIndex = 0;
  OfficialScheduleImage? _latestSchedule;
  bool _notificationsEnabled = false;
  ReminderSettings _reminderSettings = const ReminderSettings();
  WidgetAppearanceSettings _widgetAppearance = const WidgetAppearanceSettings();
  List<ScheduleChangeEntry> _scheduleHistory = const [];
  Timer? _refreshTimer;
  bool _isRefreshing = false;
  bool _isAppVisible = true;
  int _loadGeneration = 0;
  int _reminderGeneration = 0;
  OfficialScheduleImage? _lastFreshSchedule;
  ThemeMode _localThemeMode = ThemeMode.system;
  String _localLanguageCode = 'uk';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _localThemeMode = widget.themeMode;
    _localLanguageCode = widget.languageCode;
    final hasInjectedLoader =
        widget.loadSchedule != null || widget.loadScheduleForDay != null;
    final useStorage = !hasInjectedLoader || widget.storage != null;
    _storage = useStorage ? widget.storage ?? AppStorageRepository() : null;
    _scheduleFuture = _loadSchedule(_selectedDay);
    if (_storage != null) {
      unawaited(_restoreSavedQueue());
      unawaited(_restoreNotificationsEnabled());
      unawaited(_restoreReminderSettings());
      unawaited(_restoreWidgetAppearance());
      unawaited(_restoreScheduleHistory());
    }
    if (!hasInjectedLoader) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_showIntroGuideIfNeeded());
      });
    }
    _refreshTimer = Timer.periodic(_autoRefreshInterval, (_) {
      if (_isAppVisible) _reload();
    });
  }

  @override
  void didUpdateWidget(covariant SchedulePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.themeMode != widget.themeMode) {
      _localThemeMode = widget.themeMode;
    }
    if (oldWidget.languageCode != widget.languageCode) {
      _localLanguageCode = widget.languageCode;
      unawaited(_setNotificationLanguage(widget.languageCode));
      unawaited(_updateHomeWidget(languageCode: widget.languageCode));
      unawaited(_refreshReminders(languageCode: widget.languageCode));
    }
  }

  void _reload({ScheduleDay? day, bool force = false}) {
    if (_isRefreshing && !force) return;
    setState(() {
      _scheduleFuture = _loadSchedule(day ?? _selectedDay);
    });
  }

  Future<OfficialScheduleImage> _loadSchedule(ScheduleDay day) async {
    final generation = ++_loadGeneration;
    _isRefreshing = true;
    try {
      final dayLoader = widget.loadScheduleForDay;
      if (dayLoader != null) {
        final schedule = await dayLoader(day);
        if (generation == _loadGeneration) {
          _acceptSchedule(schedule);
        }
        return schedule;
      }
      final loader = widget.loadSchedule;
      final schedule = loader != null
          ? await loader()
          : await fetchScheduleWithCache(_storage!, day: day);
      if (generation == _loadGeneration) {
        _acceptSchedule(schedule);
      }
      return schedule;
    } finally {
      if (mounted && generation == _loadGeneration) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _restoreSavedQueue() async {
    try {
      final queue = await _storage!.readSelectedQueue();
      if (queue == null || !mounted) return;
      setState(() {
        _savedQueue = queue;
        _selectedQueue = queue;
      });
      unawaited(_updateHomeWidget());
      if (_notificationsEnabled) unawaited(_refreshReminders());
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося прочитати збережену чергу: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося прочитати збережену чергу: $error');
    }
  }

  void _acceptSchedule(OfficialScheduleImage schedule) {
    final didChange = didOfficialScheduleChange(_lastFreshSchedule, schedule);
    final shouldRefreshReminders =
        _latestSchedule == null ||
        _latestSchedule!.day != schedule.day ||
        didChange;
    if (!schedule.isFromCache) _lastFreshSchedule = schedule;
    _latestSchedule = schedule;
    if (_notificationsEnabled && shouldRefreshReminders) {
      unawaited(
        _refreshReminders(schedule: schedule, notifyScheduleChange: didChange),
      );
    }
    unawaited(_updateHomeWidget(schedule: schedule));
    if (didChange) {
      unawaited(
        _recordScheduleChange(
          ScheduleChangeEntry(
            detectedAt: DateTime.now(),
            scheduleDate: schedule.scheduleDate ?? schedule.day.dateFor(),
            publishedAt: schedule.updatedAt,
            queue: _selectedQueue,
          ),
        ),
      );
    }
    if (didChange && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const LocalizedText(
            'Офіційний графік змінився. Перевірте актуальний прогноз.',
          ),
          action: SnackBarAction(
            label: localizeAppText('Переглянути', _localLanguageCode),
            onPressed: () => setState(() => _selectedTabIndex = 0),
          ),
        ),
      );
    }
  }

  Future<void> _recordScheduleChange(ScheduleChangeEntry entry) async {
    try {
      final history = await _storage?.recordScheduleChange(entry);
      if (history != null && mounted) {
        setState(() => _scheduleHistory = history);
      }
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося зберегти історію змін: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося зберегти історію змін: $error');
    }
  }

  Future<void> _clearScheduleHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const LocalizedText('Очистити історію змін'),
        content: const LocalizedText(
          'Видалити всі збережені записи про зміни графіка?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LocalizedText('Скасувати'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const LocalizedText('Очистити'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _storage?.clearScheduleChangeHistory();
      if (mounted) setState(() => _scheduleHistory = const []);
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося очистити історію змін: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося очистити історію змін: $error');
    }
  }

  Future<void> _showIntroGuideIfNeeded() async {
    if (_storage == null || !mounted) return;
    try {
      if (await _storage.readIntroGuideCompleted() || !mounted) return;
      await _showIntroGuide();
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося прочитати стан вступного гіда: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося прочитати стан вступного гіда: $error');
    }
  }

  Future<void> _showIntroGuide() async {
    try {
      final completed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => const _IntroGuideDialog(),
      );
      if (completed == true) {
        await _storage?.saveIntroGuideCompleted(true);
      }
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося зберегти стан вступного гіда: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося зберегти стан вступного гіда: $error');
    }
  }

  Future<void> _updateHomeWidget({
    OfficialScheduleImage? schedule,
    String? languageCode,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return;
    final currentSchedule = schedule ?? _latestSchedule;
    if (currentSchedule != null && currentSchedule.day != ScheduleDay.today) {
      return;
    }
    try {
      await syncScheduleWidget(
        queue: _selectedQueue,
        schedule: currentSchedule,
        now: DateTime.now(),
        languageCode: languageCode ?? _localLanguageCode,
        appearance: _widgetAppearance,
      );
    } on ScheduleSourceException catch (error) {
      _showStorageWarning('Не вдалося оновити віджет: ${error.message}');
    } on PlatformException catch (error, stackTrace) {
      debugPrint('Could not update the Android home-screen widget: $error');
      debugPrintStack(stackTrace: stackTrace);
      _showStorageWarning(
        'Не вдалося оновити віджет. Перезапустіть застосунок і спробуйте ще раз.',
      );
    }
  }

  Future<void> _saveSelectedQueue(String? queue) async {
    try {
      await _storage?.saveSelectedQueue(queue);
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося зберегти чергу: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося зберегти чергу: $error');
    }
  }

  Future<void> _restoreNotificationsEnabled() async {
    try {
      final enabled = await _storage!.readNotificationsEnabled();
      if (!mounted) return;
      setState(() => _notificationsEnabled = enabled);
      if (enabled) unawaited(_refreshReminders());
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning(
        'Не вдалося прочитати налаштування сповіщень: $error',
      );
    } on PlatformException catch (error) {
      _showStorageWarning(
        'Не вдалося прочитати налаштування сповіщень: $error',
      );
    }
  }

  Future<void> _saveNotificationsEnabled(bool enabled) async {
    try {
      await _storage?.saveNotificationsEnabled(enabled);
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося зберегти налаштування сповіщень: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося зберегти налаштування сповіщень: $error');
    }
  }

  Future<void> _restoreReminderSettings() async {
    try {
      final settings = await _storage!.readReminderSettings();
      if (!mounted) return;
      setState(() => _reminderSettings = settings);
      if (_notificationsEnabled) unawaited(_refreshReminders());
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося прочитати параметри нагадувань: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося прочитати параметри нагадувань: $error');
    }
  }

  Future<void> _updateReminderSettings(ReminderSettings settings) async {
    setState(() => _reminderSettings = settings);
    try {
      await _storage?.saveReminderSettings(settings);
      if (_notificationsEnabled) unawaited(_refreshReminders());
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося зберегти параметри нагадувань: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося зберегти параметри нагадувань: $error');
    }
  }

  Future<void> _restoreWidgetAppearance() async {
    try {
      final appearance = await _storage!.readWidgetAppearance();
      if (!mounted) return;
      setState(() => _widgetAppearance = appearance);
      unawaited(_updateHomeWidget());
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося прочитати вигляд віджета: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося прочитати вигляд віджета: $error');
    }
  }

  Future<void> _updateWidgetAppearance(
    WidgetAppearanceSettings appearance,
  ) async {
    setState(() => _widgetAppearance = appearance);
    try {
      await _storage?.saveWidgetAppearance(appearance);
      await _updateHomeWidget();
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося зберегти вигляд віджета: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося зберегти вигляд віджета: $error');
    }
  }

  Future<void> _restoreScheduleHistory() async {
    try {
      final history = await _storage!.readScheduleChangeHistory();
      if (!mounted) return;
      setState(() => _scheduleHistory = history);
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося прочитати історію змін: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося прочитати історію змін: $error');
    }
  }

  Future<void> _changeThemeMode(ThemeMode mode) async {
    try {
      final onThemeModeChanged = widget.onThemeModeChanged;
      if (onThemeModeChanged != null) {
        await onThemeModeChanged(mode);
      } else {
        setState(() => _localThemeMode = mode);
        await _storage?.saveThemeMode(mode.name);
      }
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося зберегти тему: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося зберегти тему: $error');
    }
  }

  Future<void> _changeLanguageCode(String languageCode) async {
    try {
      final onLanguageCodeChanged = widget.onLanguageCodeChanged;
      if (onLanguageCodeChanged != null) {
        await onLanguageCodeChanged(languageCode);
      } else {
        setState(() => _localLanguageCode = languageCode);
        await _storage?.saveLanguageCode(languageCode);
        unawaited(_setNotificationLanguage(languageCode));
      }
      unawaited(_updateHomeWidget(languageCode: languageCode));
      if (_notificationsEnabled) {
        unawaited(_refreshReminders(languageCode: languageCode));
      }
    } on AppStorageException catch (error) {
      _showStorageWarning(error.message);
    } on FileSystemException catch (error) {
      _showStorageWarning('Не вдалося зберегти мову: $error');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося зберегти мову: $error');
    }
  }

  Future<void> _setNotificationLanguage(String languageCode) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await ScheduleNotificationService.instance.setLanguage(languageCode);
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося оновити мову сповіщень: $error');
    }
  }

  Future<void> _toggleNotifications() async {
    if (_selectedQueue == null) {
      _showStorageWarning('Спочатку виберіть свою чергу.');
      return;
    }
    if (!_notificationsEnabled && _selectedDay != ScheduleDay.today) {
      _showStorageWarning(
        'Щоб налаштувати нагадування, виберіть графік на сьогодні.',
      );
      return;
    }
    if (_notificationsEnabled) {
      _reminderGeneration++;
      try {
        await ScheduleNotificationService.instance.cancelAll();
        if (!mounted) return;
        setState(() => _notificationsEnabled = false);
        await _saveNotificationsEnabled(false);
      } on PlatformException catch (error) {
        _showStorageWarning('Не вдалося вимкнути сповіщення: $error');
      }
      return;
    }

    try {
      final permissionGranted = await ScheduleNotificationService.instance
          .requestPermission();
      if (!permissionGranted) {
        _showStorageWarning(
          'Дозвольте сповіщення для застосунку в налаштуваннях Android.',
        );
        return;
      }
      if (!mounted) return;
      setState(() => _notificationsEnabled = true);
      await _saveNotificationsEnabled(true);
      await _refreshReminders();
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося налаштувати сповіщення: $error');
    }
  }

  Future<void> _refreshReminders({
    OfficialScheduleImage? schedule,
    String? languageCode,
    bool notifyScheduleChange = false,
  }) async {
    final generation = ++_reminderGeneration;
    final currentSchedule = schedule ?? _latestSchedule;
    final queue = _selectedQueue;
    if (!_notificationsEnabled || currentSchedule == null) return;
    final canScheduleIntervalReminders =
        queue != null && currentSchedule.day == ScheduleDay.today;
    if (!canScheduleIntervalReminders && !notifyScheduleChange) return;

    try {
      if (!await ScheduleNotificationService.instance.isPermissionGranted()) {
        if (generation != _reminderGeneration) return;
        await ScheduleNotificationService.instance.cancelAll();
        if (!mounted || generation != _reminderGeneration) return;
        setState(() => _notificationsEnabled = false);
        await _saveNotificationsEnabled(false);
        _showStorageWarning(
          'Сповіщення вимкнені в налаштуваннях Android. '
          'Увімкніть їх, щоб отримувати нагадування.',
        );
        return;
      }
      if (generation != _reminderGeneration) return;
      if (canScheduleIntervalReminders) {
        await ScheduleNotificationService.instance.cancelAll();
      }
      final reminders = canScheduleIntervalReminders
          ? planScheduleReminders(
              queue: queue,
              intervals: await readQueuePowerIntervals(
                currentSchedule.imageBytes,
                queue,
              ),
              scheduleDate:
                  currentSchedule.scheduleDate ?? ScheduleDay.today.dateFor(),
              now: DateTime.now(),
              leadTime: Duration(minutes: _reminderSettings.leadTimeMinutes),
              notifyBeforeOutages: _reminderSettings.notifyBeforeOutages,
              notifyBeforeRestoration:
                  _reminderSettings.notifyBeforeRestoration,
              languageCode: languageCode ?? _localLanguageCode,
            )
          : const <ScheduleReminder>[];
      if (generation != _reminderGeneration ||
          !_notificationsEnabled ||
          _selectedQueue != queue) {
        return;
      }
      if (canScheduleIntervalReminders) {
        await ScheduleNotificationService.instance.schedule(
          reminders,
          languageCode: languageCode ?? _localLanguageCode,
        );
      }
      if (notifyScheduleChange &&
          _reminderSettings.notifyOnScheduleChange &&
          generation == _reminderGeneration) {
        await ScheduleNotificationService.instance.showScheduleChanged(
          queue: queue,
          languageCode: languageCode ?? _localLanguageCode,
        );
      }
    } on ScheduleSourceException catch (error) {
      _showStorageWarning('Не вдалося оновити нагадування: ${error.message}');
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося запланувати нагадування: $error');
    }
  }

  void _selectDay(ScheduleDay day) {
    if (day == _selectedDay) return;
    setState(() => _selectedDay = day);
    _reload(day: day, force: true);
  }

  void _showStorageWarning(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: LocalizedText(message)));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppVisible = state == AppLifecycleState.resumed;
    if (_isAppVisible) _reload();
  }

  void _onQueueSelectionChanged(String? queue) {
    _reminderGeneration++;
    setState(() {
      _savedQueue = queue;
      _selectedQueue = queue;
      if (queue != null) _selectedTabIndex = 0;
    });
    if (_storage != null) unawaited(_saveSelectedQueue(queue));
    unawaited(_updateHomeWidget());
    if (queue == null && _notificationsEnabled) {
      unawaited(_cancelReminders());
    } else if (_notificationsEnabled) {
      unawaited(_refreshReminders());
    }
  }

  Future<void> _cancelReminders() async {
    try {
      await ScheduleNotificationService.instance.cancelAll();
    } on PlatformException catch (error) {
      _showStorageWarning('Не вдалося скасувати нагадування: $error');
    }
  }

  void _showPrivacyInfo() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const LocalizedText('Про застосунок і дані'),
        content: const SingleChildScrollView(
          child: LocalizedText(
            'Це незалежний застосунок, не пов’язаний із Волиньобленерго. '
            'Графік завантажується з офіційного джерела. Під час пошуку адреси '
            'населений пункт і вулиця надсилаються офіційній формі; номер '
            'будинку звіряється на пристрої. Обрана черга, кеш графіка, '
            'улюблені й нещодавно вибрані адреси зберігаються лише на цьому '
            'пристрої; історію можна очистити, а адресу — прибрати з '
            'улюблених. Віджет зберігає на пристрої вибрану чергу й останній '
            'стан графіка. Нагадування створюються локально, якщо їх '
            'увімкнути. Застосунок не перевіряє графік у фоні, коли він '
            'закритий, тому віджет і нагадування можуть спиратися на '
            'застарілі дані. Облікового запису й власного сервера немає.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const LocalizedText('Закрити'),
          ),
        ],
      ),
    );
  }

  Future<void> _openOfficialSchedule() async {
    final opened = await launchUrl(
      Uri.parse(officialSchedulePageUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      _showStorageWarning('Не вдалося відкрити офіційний графік.');
    }
  }

  Future<void> _openDeveloperProfile() async {
    final opened = await launchUrl(
      Uri.parse('https://github.com/extremeowen'),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      _showStorageWarning('Не вдалося відкрити профіль GitHub.');
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const pageTitles = ['Графік', 'Моя черга', 'Налаштування'];
    return Scaffold(
      appBar: AppBar(
        title: LocalizedText(pageTitles[_selectedTabIndex]),
        actions: [
          if (_selectedTabIndex == 0) ...[
            IconButton(
              onPressed: _openOfficialSchedule,
              tooltip: localizeAppText(
                'Відкрити офіційний графік на сайті',
                _localLanguageCode,
              ),
              icon: const Icon(Icons.open_in_new),
            ),
            IconButton(
              onPressed: _reload,
              tooltip: localizeAppText('Оновити графік', _localLanguageCode),
              icon: _isRefreshing
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
          ],
        ],
      ),
      body: IndexedStack(
        index: _selectedTabIndex,
        children: [_buildScheduleTab(), _buildQueueTab(), _buildSettingsTab()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTabIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedTabIndex = index);
        },
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: localizeAppText('Графік', _localLanguageCode),
          ),
          NavigationDestination(
            icon: Icon(Icons.location_searching),
            selectedIcon: Icon(Icons.location_on),
            label: localizeAppText('Черга', _localLanguageCode),
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: localizeAppText('Налаштування', _localLanguageCode),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleTab() {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _ScheduleHeader(selectedQueue: _selectedQueue),
        ),
        const SliverToBoxAdapter(child: _ForecastNotice()),
        SliverToBoxAdapter(
          child: _ScheduleDayPicker(
            selectedDay: _selectedDay,
            onChanged: _selectDay,
          ),
        ),
        SliverToBoxAdapter(
          child: FutureBuilder<OfficialScheduleImage>(
            future: _scheduleFuture,
            builder: (context, snapshot) {
              final schedule = snapshot.data;
              if (schedule == null &&
                  snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 280,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (schedule == null && snapshot.hasError) {
                final error = snapshot.error;
                return SizedBox(
                  height: 280,
                  child: _LoadError(
                    message: error is ScheduleSourceException
                        ? error.message
                        : 'Не вдалося завантажити графік. Перевірте інтернет '
                              'та спробуйте ще раз.',
                    onRetry: _reload,
                  ),
                );
              }
              if (schedule == null) {
                return SizedBox(
                  height: 280,
                  child: _LoadError(
                    message: 'Офіційний сервіс не повернув графік.',
                    onRetry: _reload,
                  ),
                );
              }
              return _ScheduleImageView(
                schedule: schedule,
                selectedQueue: _selectedQueue,
                refreshError: snapshot.error,
                notificationsEnabled: _notificationsEnabled,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQueueTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        _ScheduleHeader(selectedQueue: _selectedQueue),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: LocalizedText(
            'Знайдіть чергу за адресою або виберіть її вручну.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        _AddressQueueSearchPanel(
          initialSavedQueue: _savedQueue,
          onSelectionChanged: _onQueueSelectionChanged,
          lookupQueue: widget.lookupQueue,
          storage: _storage,
        ),
      ],
    );
  }

  Widget _buildSettingsTab() {
    final supportsNotifications = !kIsWeb && Platform.isAndroid;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        LocalizedText('Вигляд', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.language),
            title: const LocalizedText('Мова інтерфейсу'),
            trailing: DropdownButton<String>(
              value: _localLanguageCode,
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(
                  value: 'uk',
                  child: LocalizedText('Українська'),
                ),
                DropdownMenuItem(
                  value: 'en',
                  child: LocalizedText('Англійська'),
                ),
              ],
              onChanged: (languageCode) {
                if (languageCode != null) {
                  unawaited(_changeLanguageCode(languageCode));
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.palette_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    LocalizedText(
                      'Тема оформлення',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<ThemeMode>(
                  initialValue: _localThemeMode,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: ThemeMode.system,
                      child: LocalizedText('Як у системі'),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.light,
                      child: LocalizedText('Світла'),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.dark,
                      child: LocalizedText('Темна'),
                    ),
                  ],
                  onChanged: (mode) {
                    if (mode != null) unawaited(_changeThemeMode(mode));
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        LocalizedText(
          'Сповіщення',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              if (supportsNotifications)
                SwitchListTile(
                  secondary: Icon(
                    _notificationsEnabled
                        ? Icons.notifications_active_outlined
                        : Icons.notifications_none_outlined,
                  ),
                  title: const LocalizedText('Нагадувати про зміни'),
                  subtitle: LocalizedText(
                    _notificationsEnabled
                        ? 'Увімкнено. Нагадування спираються на останній '
                              'завантажений графік.'
                        : 'Локальне сповіщення за '
                              '${_reminderSettings.leadTimeMinutes} хв до '
                              'запланованої зміни.',
                  ),
                  value: _notificationsEnabled,
                  onChanged: (enabled) {
                    if (enabled != _notificationsEnabled) {
                      unawaited(_toggleNotifications());
                    }
                  },
                )
              else
                const ListTile(
                  leading: Icon(Icons.notifications_none_outlined),
                  title: LocalizedText(
                    'Нагадування доступні в Android-застосунку',
                  ),
                ),
              if (supportsNotifications) ...[
                const Divider(height: 1),
                ListTile(
                  title: const LocalizedText('Час нагадування'),
                  trailing: DropdownButton<int>(
                    value: _reminderSettings.leadTimeMinutes,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final minutes in [5, 15, 30])
                        DropdownMenuItem(
                          value: minutes,
                          child: LocalizedText('$minutes хв'),
                        ),
                    ],
                    onChanged: (minutes) {
                      if (minutes == null) return;
                      unawaited(
                        _updateReminderSettings(
                          ReminderSettings(
                            leadTimeMinutes: minutes,
                            notifyBeforeOutages:
                                _reminderSettings.notifyBeforeOutages,
                            notifyBeforeRestoration:
                                _reminderSettings.notifyBeforeRestoration,
                            notifyOnScheduleChange:
                                _reminderSettings.notifyOnScheduleChange,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SwitchListTile(
                  title: const LocalizedText('Попереджати про відключення'),
                  value: _reminderSettings.notifyBeforeOutages,
                  onChanged: (enabled) => unawaited(
                    _updateReminderSettings(
                      ReminderSettings(
                        leadTimeMinutes: _reminderSettings.leadTimeMinutes,
                        notifyBeforeOutages: enabled,
                        notifyBeforeRestoration:
                            _reminderSettings.notifyBeforeRestoration,
                        notifyOnScheduleChange:
                            _reminderSettings.notifyOnScheduleChange,
                      ),
                    ),
                  ),
                ),
                SwitchListTile(
                  title: const LocalizedText('Попереджати про відновлення'),
                  value: _reminderSettings.notifyBeforeRestoration,
                  onChanged: (enabled) => unawaited(
                    _updateReminderSettings(
                      ReminderSettings(
                        leadTimeMinutes: _reminderSettings.leadTimeMinutes,
                        notifyBeforeOutages:
                            _reminderSettings.notifyBeforeOutages,
                        notifyBeforeRestoration: enabled,
                        notifyOnScheduleChange:
                            _reminderSettings.notifyOnScheduleChange,
                      ),
                    ),
                  ),
                ),
                SwitchListTile(
                  title: const LocalizedText('Сповіщати про зміну графіка'),
                  subtitle: const LocalizedText(
                    'Одразу після перевірки оновленого офіційного графіка.',
                  ),
                  value: _reminderSettings.notifyOnScheduleChange,
                  onChanged: (enabled) => unawaited(
                    _updateReminderSettings(
                      ReminderSettings(
                        leadTimeMinutes: _reminderSettings.leadTimeMinutes,
                        notifyBeforeOutages:
                            _reminderSettings.notifyBeforeOutages,
                        notifyBeforeRestoration:
                            _reminderSettings.notifyBeforeRestoration,
                        notifyOnScheduleChange: enabled,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: LocalizedText(
            'Потрібна вибрана черга та графік на сьогодні. '
            'У фоні графік не оновлюється, а Android може затримати '
            'сповіщення.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 24),
        LocalizedText(
          'Віджет і зміни графіка',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                title: const LocalizedText('Колір акценту віджета'),
                trailing: DropdownButton<String>(
                  value: _widgetAppearance.accent,
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(
                      value: 'orange',
                      child: LocalizedText('Помаранчевий'),
                    ),
                    DropdownMenuItem(
                      value: 'blue',
                      child: LocalizedText('Синій'),
                    ),
                    DropdownMenuItem(
                      value: 'green',
                      child: LocalizedText('Зелений'),
                    ),
                    DropdownMenuItem(
                      value: 'purple',
                      child: LocalizedText('Фіолетовий'),
                    ),
                  ],
                  onChanged: (accent) {
                    if (accent != null) {
                      unawaited(
                        _updateWidgetAppearance(
                          WidgetAppearanceSettings(
                            accent: accent,
                            background: _widgetAppearance.background,
                            showNextChange: _widgetAppearance.showNextChange,
                            showSource: _widgetAppearance.showSource,
                          ),
                        ),
                      );
                    }
                  },
                ),
              ),
              ListTile(
                title: const LocalizedText('Фон віджета'),
                trailing: DropdownButton<String>(
                  value: _widgetAppearance.background,
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(
                      value: 'dark',
                      child: LocalizedText('Темний'),
                    ),
                    DropdownMenuItem(
                      value: 'light',
                      child: LocalizedText('Світлий'),
                    ),
                  ],
                  onChanged: (background) {
                    if (background != null) {
                      unawaited(
                        _updateWidgetAppearance(
                          WidgetAppearanceSettings(
                            accent: _widgetAppearance.accent,
                            background: background,
                            showNextChange: _widgetAppearance.showNextChange,
                            showSource: _widgetAppearance.showSource,
                          ),
                        ),
                      );
                    }
                  },
                ),
              ),
              SwitchListTile(
                title: const LocalizedText('Показувати час наступної зміни'),
                value: _widgetAppearance.showNextChange,
                onChanged: (show) => unawaited(
                  _updateWidgetAppearance(
                    WidgetAppearanceSettings(
                      accent: _widgetAppearance.accent,
                      background: _widgetAppearance.background,
                      showNextChange: show,
                      showSource: _widgetAppearance.showSource,
                    ),
                  ),
                ),
              ),
              SwitchListTile(
                title: const LocalizedText(
                  'Показувати джерело та час оновлення',
                ),
                value: _widgetAppearance.showSource,
                onChanged: (show) => unawaited(
                  _updateWidgetAppearance(
                    WidgetAppearanceSettings(
                      accent: _widgetAppearance.accent,
                      background: _widgetAppearance.background,
                      showNextChange: _widgetAppearance.showNextChange,
                      showSource: show,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.widgets_outlined),
                title: const LocalizedText('Віджет на головному екрані'),
                subtitle: const LocalizedText(
                  'Показує чергу та прогнозований стан на сьогодні. '
                  'Перетягніть межі віджета, щоб перемкнути компактний і '
                  'повний вигляд. Додайте через меню віджетів Android; він оновлюється після '
                  'завантаження графіка на сьогодні у відкритому застосунку.',
                ),
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.update),
                title: LocalizedText('Зміна офіційного графіка'),
                subtitle: LocalizedText(
                  'Застосунок порівнює нові завантаження, поки відкритий, '
                  'і показує сповіщення, якщо прогноз змінився. '
                  'Перевірки у фоні немає.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        LocalizedText(
          'Історія змін графіка',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              if (_scheduleHistory.isEmpty)
                const ListTile(
                  leading: Icon(Icons.history),
                  title: LocalizedText('Немає зафіксованих змін графіка.'),
                )
              else ...[
                for (final entry in _scheduleHistory)
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: LocalizedText(
                      'Графік на ${_formatDate(entry.scheduleDate)} оновлено',
                    ),
                    subtitle: LocalizedText(
                      '${entry.queue == null ? '' : 'Черга ${entry.queue} · '}'
                      'Виявлено: ${_formatUpdatedAt(entry.detectedAt)}',
                    ),
                  ),
                const Divider(height: 1),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: _clearScheduleHistory,
                    icon: const Icon(Icons.delete_outline),
                    label: const LocalizedText('Очистити історію змін'),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        LocalizedText(
          'Про застосунок',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.school_outlined),
            title: const LocalizedText('Створив студент 3 курсу ІПЗ ЛНТУ'),
            subtitle: const LocalizedText('extremeowen · GitHub'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => unawaited(_openDeveloperProfile()),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.auto_stories_outlined),
            title: const LocalizedText('Короткий вступ'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => unawaited(_showIntroGuide()),
          ),
        ),
        const SizedBox(height: 24),
        LocalizedText(
          'Джерела та дані',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.open_in_new),
                title: const LocalizedText('Офіційне джерело'),
                subtitle: const LocalizedText('Відкрити сайт Волиньобленерго'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(_openOfficialSchedule()),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const LocalizedText('Конфіденційність і дані'),
                subtitle: const LocalizedText(
                  'Як застосунок використовує дані',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: _showPrivacyInfo,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ScheduleDayPicker extends StatelessWidget {
  const _ScheduleDayPicker({
    required this.selectedDay,
    required this.onChanged,
  });

  final ScheduleDay selectedDay;
  final ValueChanged<ScheduleDay> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: SegmentedButton<ScheduleDay>(
        segments: const [
          ButtonSegment(
            value: ScheduleDay.today,
            label: LocalizedText('Сьогодні'),
            icon: Icon(Icons.today_outlined),
          ),
          ButtonSegment(
            value: ScheduleDay.tomorrow,
            label: LocalizedText('Завтра'),
            icon: Icon(Icons.event_outlined),
          ),
        ],
        selected: {selectedDay},
        onSelectionChanged: (selection) => onChanged(selection.first),
      ),
    );
  }
}

class _ScheduleHeader extends StatelessWidget {
  const _ScheduleHeader({required this.selectedQueue});

  final String? selectedQueue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.bolt,
              color: Theme.of(context).colorScheme.primary,
              size: 32,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LocalizedText(
                  'Волинська область',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                LocalizedText(
                  selectedQueue == null
                      ? 'Офіційний графік усіх черг'
                      : 'Черга ГПВ $selectedQueue',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueHouseOption {
  const _QueueHouseOption({required this.record, required this.house});

  final QueueAddressRecord record;
  final String house;

  String get key =>
      '${record.locality.toLowerCase()}|${record.street.toLowerCase()}|'
      '${normalizeHouseNumber(house)}|${record.gpvQueue.toLowerCase()}|'
      '${record.gavQueue.toLowerCase()}';

  String get label =>
      '${record.locality}, ${record.street}, $house — ГПВ ${record.gpvQueue}';
}

class _AddressQueueSearchPanel extends StatefulWidget {
  const _AddressQueueSearchPanel({
    required this.initialSavedQueue,
    required this.onSelectionChanged,
    required this.lookupQueue,
    required this.storage,
  });

  final String? initialSavedQueue;
  final ValueChanged<String?> onSelectionChanged;
  final OfficialQueueLookup? lookupQueue;
  final AppStorageRepository? storage;

  @override
  State<_AddressQueueSearchPanel> createState() =>
      _AddressQueueSearchPanelState();
}

class _AddressQueueSearchPanelState extends State<_AddressQueueSearchPanel> {
  final _localityController = TextEditingController();
  final _streetController = TextEditingController();
  QueueAddressRecord? _selectedRecord;
  String? _selectedHouse;
  List<_QueueHouseOption> _houseOptions = [];
  String? _message;
  bool _isEditing = true;
  bool _isSearchExpanded = false;
  bool _isSearching = false;
  bool _isSelectingQueueManually = false;
  String? _manualQueue;
  AddressBook _addressBook = const AddressBook();

  @override
  void initState() {
    super.initState();
    _manualQueue = widget.initialSavedQueue;
    _isSelectingQueueManually = _manualQueue != null;
    if (widget.storage != null) unawaited(_loadAddressBook());
  }

  @override
  void didUpdateWidget(covariant _AddressQueueSearchPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSavedQueue != widget.initialSavedQueue) {
      _manualQueue = widget.initialSavedQueue;
      if (widget.initialSavedQueue != null) {
        _isSelectingQueueManually = true;
      }
    }
  }

  @override
  void dispose() {
    _localityController.dispose();
    _streetController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final locality = _localityController.text.trim();
    final street = _streetController.text.trim();
    if (locality.isEmpty || street.isEmpty) {
      setState(() {
        _message = 'Вкажіть населений пункт і вулицю.';
        _houseOptions = [];
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSearching = true;
      _selectedRecord = null;
      _selectedHouse = null;
      _message = null;
      _houseOptions = [];
    });
    widget.onSelectionChanged(null);

    try {
      final lookup = widget.lookupQueue ?? searchOfficialQueue;
      final records = await lookup(locality: locality, street: street);
      if (!mounted) return;

      if (records.isEmpty) {
        setState(() {
          _isSearching = false;
          _message =
              'Сайт не знайшов цю адресу. Перевірте назви без скорочень.';
        });
        return;
      }

      final optionsByKey = <String, _QueueHouseOption>{};
      for (final record in records) {
        for (final house in record.houseNumbers) {
          final option = _QueueHouseOption(record: record, house: house);
          optionsByKey.putIfAbsent(option.key, () => option);
        }
      }
      final houseOptions = optionsByKey.values.toList();
      if (houseOptions.isEmpty) {
        setState(() {
          _isSearching = false;
          _message = 'Офіційний сервіс не надав список номерів будинків.';
        });
        return;
      }

      setState(() {
        _isSearching = false;
        _houseOptions = houseOptions;
      });
    } on QueueLookupException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _message = error.message;
      });
    }
  }

  void _selectHouseOption(int? index) {
    if (index == null || index < 0 || index >= _houseOptions.length) return;
    final option = _houseOptions[index];
    _selectRecord(option.record, option.house);
  }

  void _selectRecord(QueueAddressRecord record, String house) {
    final canShowSchedule = RegExp(r'^[1-6]\.[1-2]$').hasMatch(record.gpvQueue);
    setState(() {
      _selectedRecord = record;
      _selectedHouse = house;
      _isEditing = false;
      _isSearchExpanded = false;
      _isSelectingQueueManually = false;
      _isSearching = false;
      _message = null;
      _houseOptions = [];
    });
    if (canShowSchedule) {
      widget.onSelectionChanged(record.gpvQueue);
    }
    unawaited(_recordRecentAddress(record, house));
  }

  void _editAddress() {
    setState(() {
      _isEditing = true;
      _isSearchExpanded = false;
      _isSelectingQueueManually = false;
      _selectedRecord = null;
      _selectedHouse = null;
      _houseOptions = [];
    });
    widget.onSelectionChanged(null);
  }

  void _chooseQueueManually() {
    setState(() {
      _isSelectingQueueManually = true;
      _isEditing = true;
      _selectedRecord = null;
      _selectedHouse = null;
      _message = null;
      _houseOptions = [];
    });
    widget.onSelectionChanged(_manualQueue);
  }

  void _chooseAddressSearch() {
    setState(() {
      _isSelectingQueueManually = false;
      _isSearchExpanded = false;
      _manualQueue = null;
      _selectedHouse = null;
      _houseOptions = [];
    });
    widget.onSelectionChanged(null);
  }

  void _selectManualQueue(String? queue) {
    setState(() => _manualQueue = queue);
    widget.onSelectionChanged(queue);
  }

  SavedAddress _savedAddress(QueueAddressRecord record, String house) =>
      SavedAddress(
        locality: record.locality,
        street: record.street,
        house: house,
        gpvQueue: record.gpvQueue,
        gavQueue: record.gavQueue,
      );

  Future<void> _loadAddressBook() async {
    try {
      final addressBook = await widget.storage!.readAddressBook();
      if (mounted) setState(() => _addressBook = addressBook);
    } on AppStorageException catch (error) {
      _showAddressBookError(error.message);
    } on FileSystemException catch (error) {
      _showAddressBookError('Не вдалося прочитати адреси: $error');
    } on PlatformException catch (error) {
      _showAddressBookError('Не вдалося прочитати адреси: $error');
    }
  }

  Future<void> _recordRecentAddress(
    QueueAddressRecord record,
    String house,
  ) async {
    try {
      final addressBook = await widget.storage?.recordRecentAddress(
        _savedAddress(record, house),
      );
      if (mounted && addressBook != null) {
        setState(() => _addressBook = addressBook);
      }
    } on AppStorageException catch (error) {
      _showAddressBookError(error.message);
    } on FileSystemException catch (error) {
      _showAddressBookError('Не вдалося зберегти адресу: $error');
    } on PlatformException catch (error) {
      _showAddressBookError('Не вдалося зберегти адресу: $error');
    }
  }

  Future<void> _setAddressFavorite(
    SavedAddress address, {
    required bool isFavorite,
  }) async {
    try {
      final addressBook = await widget.storage?.setAddressFavorite(
        address,
        isFavorite: isFavorite,
      );
      if (mounted && addressBook != null) {
        setState(() => _addressBook = addressBook);
      }
    } on AppStorageException catch (error) {
      _showAddressBookError(error.message);
    } on FileSystemException catch (error) {
      _showAddressBookError('Не вдалося оновити улюблені адреси: $error');
    } on PlatformException catch (error) {
      _showAddressBookError('Не вдалося оновити улюблені адреси: $error');
    }
  }

  Future<void> _clearRecentAddresses() async {
    try {
      final addressBook = await widget.storage?.clearRecentAddresses();
      if (mounted && addressBook != null) {
        setState(() => _addressBook = addressBook);
      }
    } on AppStorageException catch (error) {
      _showAddressBookError(error.message);
    } on FileSystemException catch (error) {
      _showAddressBookError('Не вдалося очистити історію адрес: $error');
    } on PlatformException catch (error) {
      _showAddressBookError('Не вдалося очистити історію адрес: $error');
    }
  }

  void _showAddressBookError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: LocalizedText(message)));
  }

  bool _isFavorite(SavedAddress address) =>
      _addressBook.favorites.any((saved) => saved.key == address.key);

  void _selectSavedAddress(SavedAddress address) {
    final record = QueueAddressRecord(
      locality: address.locality,
      street: address.street,
      houses: address.house,
      gpvQueue: address.gpvQueue,
      gavQueue: address.gavQueue,
    );
    setState(() {
      _localityController.text = address.locality;
      _streetController.text = address.street;
      _selectedRecord = record;
      _selectedHouse = address.house;
      _isEditing = false;
      _isSearchExpanded = false;
      _isSelectingQueueManually = false;
      _message = null;
      _houseOptions = [];
    });
    final canShowSchedule = RegExp(r'^[1-6]\.[1-2]$')
        .hasMatch(address.gpvQueue);
    widget.onSelectionChanged(canShowSchedule ? address.gpvQueue : null);
    unawaited(_recordRecentAddress(record, address.house));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: _selectedRecord != null && !_isEditing
              ? _buildSelectedAddress(context, _selectedRecord!)
              : _isSelectingQueueManually
              ? _buildManualQueuePicker(context)
              : _isSearchExpanded
              ? _buildAddressForm(context)
              : _buildSearchChooser(context),
        ),
      ),
    );
  }

  Widget _buildSearchChooser(BuildContext context) {
    final hasStoredAddresses =
        _addressBook.favorites.isNotEmpty || _addressBook.recents.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LocalizedText(
          'Знайти чергу',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: () => setState(() => _isSearchExpanded = true),
              icon: const Icon(Icons.search),
              label: const LocalizedText('За адресою'),
            ),
            OutlinedButton.icon(
              onPressed: _chooseQueueManually,
              icon: const Icon(Icons.tune),
              label: const LocalizedText('Обрати чергу вручну'),
            ),
          ],
        ),
        if (hasStoredAddresses) ...[
          const Divider(height: 24),
          if (_addressBook.favorites.isNotEmpty) ...[
            LocalizedText(
              'Улюблені адреси',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            for (final address in _addressBook.favorites)
              _buildStoredAddressTile(context, address),
          ],
          if (_addressBook.recents.isNotEmpty) ...[
            if (_addressBook.favorites.isNotEmpty) const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: LocalizedText(
                    'Нещодавні адреси',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextButton(
                  onPressed: _clearRecentAddresses,
                  child: const LocalizedText('Очистити історію'),
                ),
              ],
            ),
            for (final address in _addressBook.recents)
              _buildStoredAddressTile(context, address),
          ],
        ],
      ],
    );
  }

  Widget _buildStoredAddressTile(BuildContext context, SavedAddress address) {
    final isFavorite = _isFavorite(address);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: LocalizedText(
        '${address.locality}, ${address.street}, ${address.house}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: LocalizedText(
        'ГПВ ${address.gpvQueue}  ·  ГАВ ${address.gavQueue}',
      ),
      onTap: () => _selectSavedAddress(address),
      trailing: IconButton(
        tooltip: localizeAppText(
          isFavorite ? 'Прибрати з улюблених' : 'Зберегти адресу',
          AppLanguageScope.of(context),
        ),
        icon: Icon(isFavorite ? Icons.star : Icons.star_border),
        onPressed: () =>
            unawaited(_setAddressFavorite(address, isFavorite: !isFavorite)),
      ),
    );
  }

  Widget _buildSelectedAddress(
    BuildContext context,
    QueueAddressRecord record,
  ) {
    final canShowSchedule = RegExp(r'^[1-6]\.[1-2]$').hasMatch(record.gpvQueue);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.home_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LocalizedText(
                    '${record.locality}, ${record.street}, '
                    '${_selectedHouse ?? ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  LocalizedText(
                    'ГПВ ${record.gpvQueue}  ·  ГАВ ${record.gavQueue}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.storage != null)
              IconButton(
                onPressed: () => unawaited(
                  _setAddressFavorite(
                    _savedAddress(record, _selectedHouse ?? ''),
                    isFavorite: !_isFavorite(
                      _savedAddress(record, _selectedHouse ?? ''),
                    ),
                  ),
                ),
                tooltip: localizeAppText(
                  _isFavorite(_savedAddress(record, _selectedHouse ?? ''))
                      ? 'Прибрати з улюблених'
                      : 'Зберегти адресу',
                  AppLanguageScope.of(context),
                ),
                icon: Icon(
                  _isFavorite(_savedAddress(record, _selectedHouse ?? ''))
                      ? Icons.star
                      : Icons.star_border,
                ),
              ),
            IconButton(
              onPressed: _editAddress,
              tooltip: localizeAppText(
                'Змінити адресу',
                AppLanguageScope.of(context),
              ),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
        if (!canShowSchedule) ...[
          const SizedBox(height: 8),
          LocalizedText(
            record.gpvQueue.toLowerCase() == 'не залучено'
                ? 'За даними офіційного сервісу, адресу не залучено до ГПВ.'
                : 'Офіційний сервіс не повернув номер підчерги для графіка.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAddressForm(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LocalizedText(
          'Знайти чергу за адресою',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _localityController,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: localizeAppText(
              'Населений пункт',
              AppLanguageScope.of(context),
            ),
            hintText: localizeAppText(
              'Наприклад, Луцьк',
              AppLanguageScope.of(context),
            ),
            isDense: true,
            prefixIcon: Icon(Icons.location_city),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _streetController,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            labelText: localizeAppText('Вулиця', AppLanguageScope.of(context)),
            isDense: true,
            prefixIcon: Icon(Icons.signpost_outlined),
          ),
        ),
        const SizedBox(height: 8),
        LocalizedText(
          'Офіційний сайт не надає готових списків населених пунктів і вулиць, '
          'тому введіть їхні назви без скорочень. Будинок можна буде вибрати '
          'зі списку офіційних результатів.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        if (_message != null) ...[
          const SizedBox(height: 8),
          LocalizedText(
            _message!,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (_houseOptions.isNotEmpty) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            key: ObjectKey(_houseOptions),
            initialValue: null,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: localizeAppText(
                'Будинок',
                AppLanguageScope.of(context),
              ),
              prefixIcon: Icon(Icons.home_outlined),
            ),
            items: [
              for (var index = 0; index < _houseOptions.length; index++)
                DropdownMenuItem(
                  value: index,
                  child: LocalizedText(
                    _houseOptions[index].label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _selectHouseOption,
          ),
        ],
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _isSearching ? null : _search,
          icon: _isSearching
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.search),
          label: LocalizedText(
            _isSearching ? 'Шукаю адресу…' : 'Знайти будинки',
          ),
        ),
        Align(
          alignment: Alignment.center,
          child: TextButton.icon(
            onPressed: _chooseQueueManually,
            icon: const Icon(Icons.tune),
            label: const LocalizedText('Обрати чергу вручну'),
          ),
        ),
      ],
    );
  }

  Widget _buildManualQueuePicker(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LocalizedText(
          'Обрати свою чергу ГПВ',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          isExpanded: true,
          key: ValueKey(_manualQueue),
          initialValue: _manualQueue,
          decoration: InputDecoration(
            hintText: localizeAppText(
              'Оберіть підчергу',
              AppLanguageScope.of(context),
            ),
            prefixIcon: Icon(Icons.electric_bolt_outlined),
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          items: [
            for (var queue = 1; queue <= 6; queue++)
              for (var subsection = 1; subsection <= 2; subsection++)
                DropdownMenuItem(
                  value: '$queue.$subsection',
                  child: LocalizedText('$queue.$subsection'),
                ),
          ],
          onChanged: _selectManualQueue,
        ),
        const SizedBox(height: 4),
        LocalizedText(
          'Після вибору з’являться інтервали за офіційним графіком.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        Align(
          alignment: Alignment.center,
          child: TextButton.icon(
            onPressed: _chooseAddressSearch,
            icon: const Icon(Icons.search),
            label: const LocalizedText('Знайти чергу за адресою'),
          ),
        ),
      ],
    );
  }
}

class _ScheduleImageView extends StatefulWidget {
  const _ScheduleImageView({
    required this.schedule,
    required this.selectedQueue,
    required this.refreshError,
    required this.notificationsEnabled,
  });

  final OfficialScheduleImage schedule;
  final String? selectedQueue;
  final Object? refreshError;
  final bool notificationsEnabled;

  @override
  State<_ScheduleImageView> createState() => _ScheduleImageViewState();
}

class _ScheduleImageViewState extends State<_ScheduleImageView> {
  Future<List<QueuePowerInterval>>? _intervalsFuture;
  bool _showOfficialImage = false;
  DateTime _currentTime = DateTime.now();
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _updateIntervalsFuture();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _currentTime = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _ScheduleImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.schedule != widget.schedule ||
        oldWidget.selectedQueue != widget.selectedQueue) {
      _updateIntervalsFuture();
    }
    if (oldWidget.selectedQueue != widget.selectedQueue) {
      _showOfficialImage = false;
    }
  }

  void _updateIntervalsFuture() {
    _intervalsFuture = widget.selectedQueue == null
        ? null
        : readQueuePowerIntervals(
            widget.schedule.imageBytes,
            widget.selectedQueue!,
          );
  }

  @override
  Widget build(BuildContext context) {
    final canHighlightQueue =
        widget.selectedQueue != null &&
        supportsQueueScheduleImage(widget.schedule.imageBytes);
    final checkedAt = widget.schedule.fetchedAt ?? widget.schedule.cachedAt;
    final isStale =
        checkedAt == null ||
        _currentTime.difference(checkedAt) > const Duration(minutes: 10);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.schedule.updatedAt != null || checkedAt != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.schedule.updatedAt != null)
                  LocalizedText(
                    'Джерело опублікувало графік: '
                    '${_formatUpdatedAt(widget.schedule.updatedAt!)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (checkedAt != null)
                  LocalizedText(
                    '${widget.schedule.isFromCache ? 'Кешовано' : 'Перевірено'}: '
                    '${_formatUpdatedAt(checkedAt)}'
                    '${isStale ? ' · дані можуть бути застарілими' : ''}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: isStale
                          ? Theme.of(context).colorScheme.error
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (widget.schedule.isFromCache)
                  LocalizedText(
                    'Показано останній локальний графік; перевірте зміни '
                    'на офіційному сайті.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: Theme.of(context).colorScheme.error),
                  ),
                if (widget.notificationsEnabled)
                  LocalizedText(
                    'Нагадування працюють за останнім отриманим графіком. '
                    'Android може затримати їх.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (!widget.schedule.isFromCache)
                  LocalizedText(
                    'Автооновлення кожну хвилину, поки застосунок відкритий.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        if (widget.refreshError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: LocalizedText(
              'Не вдалося оновити графік. Показано останню завантажену версію.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (widget.selectedQueue != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: LocalizedText(
                    'ГПВ ${widget.selectedQueue} · графік на '
                    '${widget.schedule.day == ScheduleDay.today ? 'сьогодні' : 'завтра'}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      setState(() => _showOfficialImage = !_showOfficialImage),
                  icon: Icon(
                    _showOfficialImage
                        ? Icons.view_agenda_outlined
                        : Icons.image_outlined,
                  ),
                  label: LocalizedText(
                    _showOfficialImage ? 'Таблиця' : 'Повний графік',
                  ),
                ),
              ],
            ),
          ),
        if (widget.selectedQueue == null || _showOfficialImage)
          _buildOfficialGraph(canHighlightQueue)
        else
          _buildQueueIntervals(),
      ],
    );
  }

  Widget _buildQueueIntervals() {
    return FutureBuilder<List<QueuePowerInterval>>(
      future: _intervalsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || snapshot.data == null) {
          final error = snapshot.error;
          final message = error is ScheduleSourceException
              ? error.message
              : 'Не вдалося прочитати інтервали з офіційного графіка.';
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                LocalizedText(message, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => setState(() => _showOfficialImage = true),
                  icon: const Icon(Icons.image_outlined),
                  label: const LocalizedText('Показати офіційний графік'),
                ),
              ],
            ),
          );
        }

        final intervals = snapshot.data!;
        final scheduleDate =
            widget.schedule.scheduleDate ?? widget.schedule.day.dateFor();
        final weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Нд'];
        final currentMinute = _currentTime.hour * 60 + _currentTime.minute;
        QueuePowerInterval? currentInterval;
        if (widget.schedule.day == ScheduleDay.today) {
          for (final interval in intervals) {
            if (currentMinute >= interval.startMinute &&
                currentMinute < interval.endMinute) {
              currentInterval = interval;
              break;
            }
          }
        }
        final visibleIntervals = widget.schedule.day == ScheduleDay.today
            ? remainingQueuePowerIntervals(intervals, currentMinute)
            : intervals;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Chip(
                    label: LocalizedText(weekdays[scheduleDate.weekday - 1]),
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    labelStyle: TextStyle(
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                    side: BorderSide.none,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LocalizedText(
                      '${widget.schedule.day == ScheduleDay.today ? 'Сьогодні' : 'Завтра'}, '
                      '${scheduleDate.day.toString().padLeft(2, '0')}.'
                      '${scheduleDate.month.toString().padLeft(2, '0')}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
              if (currentInterval != null) ...[
                const SizedBox(height: 4),
                _CurrentScheduleStatus(
                  interval: currentInterval,
                  minutesUntilChange: currentInterval.endMinute - currentMinute,
                ),
              ],
              const SizedBox(height: 8),
              if (visibleIntervals.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: LocalizedText(
                    'На сьогодні інтервалів більше немає.',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                for (final interval in visibleIntervals)
                  _QueueIntervalTile(interval: interval),
              const SizedBox(height: 8),
              LocalizedText(
                'Інтервали зчитані з офіційного графіка. Дані можуть змінюватися.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOfficialGraph(bool canHighlightQueue) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          children: [
            Image.memory(
              widget.schedule.imageBytes,
              width: constraints.maxWidth,
              fit: BoxFit.fitWidth,
              errorBuilder: (context, error, stackTrace) => const Center(
                child: LocalizedText(
                  'Не вдалося відобразити офіційний графік.',
                  style: TextStyle(color: Colors.black87),
                ),
              ),
            ),
            if (canHighlightQueue)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _QueueRowHighlightPainter(widget.selectedQueue!),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _QueueIntervalTile extends StatelessWidget {
  const _QueueIntervalTile({required this.interval});

  final QueuePowerInterval interval;

  @override
  Widget build(BuildContext context) {
    final isOutage = interval.availability == PowerAvailability.outage;
    final colorScheme = Theme.of(context).colorScheme;
    final accent = isOutage
        ? colorScheme.onSurfaceVariant
        : colorScheme.primary;
    final availability = isOutage
        ? 'можливе відключення'
        : 'електропостачання є';
    return Semantics(
      container: true,
      label:
          '${_formatMinute(interval.startMinute)}–'
          '${_formatMinute(interval.endMinute)}, $availability, '
          '${_formatDuration(interval.durationMinutes)}',
      child: ExcludeSemantics(
        child: Card(
          color: isOutage
              ? colorScheme.surfaceContainerHighest
              : colorScheme.surfaceContainerLow,
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  isOutage ? Icons.power_off : Icons.electric_bolt,
                  color: accent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LocalizedText(
                        '${_formatMinute(interval.startMinute)} – '
                        '${_formatMinute(interval.endMinute)}',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 3),
                      LocalizedText(
                        isOutage
                            ? 'Можливе відключення'
                            : 'Електропостачання є',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                LocalizedText(
                  _formatDuration(interval.durationMinutes),
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CurrentScheduleStatus extends StatelessWidget {
  const _CurrentScheduleStatus({
    required this.interval,
    required this.minutesUntilChange,
  });

  final QueuePowerInterval interval;
  final int minutesUntilChange;

  @override
  Widget build(BuildContext context) {
    final isOutage = interval.availability == PowerAvailability.outage;
    final colorScheme = Theme.of(context).colorScheme;
    final status = isOutage
        ? 'Можливе відключення зараз'
        : 'Електропостачання є';
    return Semantics(
      container: true,
      label:
          '$status. Наступна зміна о ${_formatMinute(interval.endMinute)}, '
          'через ${_formatDuration(minutesUntilChange)}.',
      child: ExcludeSemantics(
        child: Card(
          color: isOutage
              ? colorScheme.errorContainer
              : colorScheme.tertiaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  isOutage ? Icons.power_off : Icons.electric_bolt,
                  color: isOutage
                      ? colorScheme.onErrorContainer
                      : colorScheme.onTertiaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LocalizedText(
                        status,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      LocalizedText(
                        'Наступна зміна о '
                        '${_formatMinute(interval.endMinute)} '
                        '(через ${_formatDuration(minutesUntilChange)})',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _formatMinute(int minute) {
  final normalizedMinute = minute % (24 * 60);
  final hour = normalizedMinute ~/ 60;
  final minutes = normalizedMinute % 60;
  return '${hour.toString().padLeft(2, '0')}:'
      '${minutes.toString().padLeft(2, '0')}';
}

String _formatDuration(int minutes) {
  final hours = minutes ~/ 60;
  final remainingMinutes = minutes % 60;
  if (hours == 0) return '$remainingMinutes хв';
  if (remainingMinutes == 0) return '$hours год';
  return '$hours год $remainingMinutes хв';
}

class _QueueRowHighlightPainter extends CustomPainter {
  _QueueRowHighlightPainter(this.queue);

  final String queue;

  @override
  void paint(Canvas canvas, Size size) {
    final parts = queue.split('.');
    if (parts.length != 2) return;
    final group = int.tryParse(parts[0]);
    final subsection = int.tryParse(parts[1]);
    if (group == null ||
        subsection == null ||
        group < 1 ||
        group > 6 ||
        subsection < 1 ||
        subsection > 2) {
      return;
    }

    final row = (group - 1) * 2 + subsection - 1;
    final scaleX = size.width / officialScheduleImageWidth;
    final scaleY = size.height / officialScheduleImageHeight;
    final fill = Paint()..color = const Color(0x55FF9E32);
    final border = Paint()
      ..color = const Color(0xFFFF9E32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    for (final sectionTop in [
      officialScheduleFirstSectionTop,
      officialScheduleSecondSectionTop,
    ]) {
      final rect = Rect.fromLTWH(
        officialScheduleLeftInset * scaleX,
        (sectionTop + row * officialScheduleRowHeight) * scaleY,
        (officialScheduleImageWidth - officialScheduleLeftInset * 2) * scaleX,
        officialScheduleRowFillHeight * scaleY,
      );
      canvas.drawRect(rect, fill);
      canvas.drawRect(rect, border);
    }
  }

  @override
  bool shouldRepaint(_QueueRowHighlightPainter oldDelegate) =>
      oldDelegate.queue != queue;
}

class _ForecastNotice extends StatelessWidget {
  const _ForecastNotice();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label:
          'Увага. Графік прогнозний і може змінюватися протягом доби. '
          'Перевіряйте актуальну інформацію на офіційному сайті.',
      child: ExcludeSemantics(
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.tertiaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline,
                color: Theme.of(context).colorScheme.onTertiaryContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: LocalizedText(
                  'Графік прогнозний і може змінюватися протягом доби. '
                  'Перевіряйте актуальну інформацію на офіційному сайті.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onTertiaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatUpdatedAt(DateTime dateTime) {
  final localDate = dateTime.toLocal();
  String twoDigits(int value) => value.toString().padLeft(2, '0');
  return '${twoDigits(localDate.day)}.${twoDigits(localDate.month)}.'
      '${localDate.year} ${twoDigits(localDate.hour)}:${twoDigits(localDate.minute)}';
}

String _formatDate(DateTime dateTime) {
  String twoDigits(int value) => value.toString().padLeft(2, '0');
  return '${twoDigits(dateTime.day)}.${twoDigits(dateTime.month)}.'
      '${dateTime.year}';
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            LocalizedText(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const LocalizedText('Спробувати ще раз'),
            ),
          ],
        ),
      ),
    );
  }
}

class LocalizedText extends StatelessWidget {
  const LocalizedText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) => material.Text(
    localizeAppText(data, AppLanguageScope.of(context)),
    style: style,
    textAlign: textAlign,
    maxLines: maxLines,
    overflow: overflow,
  );
}

class _IntroGuideDialog extends StatefulWidget {
  const _IntroGuideDialog();

  @override
  State<_IntroGuideDialog> createState() => _IntroGuideDialogState();
}

class _IntroGuideDialogState extends State<_IntroGuideDialog> {
  static const _steps = [
    (
      icon: Icons.location_searching,
      title: 'Знайдіть свою чергу',
      description: 'Введіть населений пункт, вулицю та будинок або виберіть чергу вручну.',
    ),
    (
      icon: Icons.calendar_month_outlined,
      title: 'Перевіряйте офіційний графік',
      description: 'Прогноз може змінюватися. Застосунок порівнює нові завантаження, поки відкритий.',
    ),
    (
      icon: Icons.widgets_outlined,
      title: 'Налаштуйте нагадування й віджет',
      description: 'Додайте віджет на головний екран і ввімкніть локальні сповіщення в налаштуваннях.',
    ),
  ];

  int _currentStep = 0;

  @override
  Widget build(BuildContext context) {
    final step = _steps[_currentStep];
    return AlertDialog(
      title: const LocalizedText('Короткий вступ'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              step.icon,
              size: 44,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            LocalizedText(
              step.title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            LocalizedText(step.description, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            LocalizedText('${_currentStep + 1} з ${_steps.length}'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const LocalizedText('Пропустити'),
        ),
        FilledButton(
          onPressed: () {
            if (_currentStep == _steps.length - 1) {
              Navigator.pop(context, true);
            } else {
              setState(() => _currentStep++);
            }
          },
          child: LocalizedText(
            _currentStep == _steps.length - 1 ? 'Почати' : 'Далі',
          ),
        ),
      ],
    );
  }
}
