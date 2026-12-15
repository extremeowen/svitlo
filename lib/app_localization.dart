import 'package:flutter/widgets.dart';

class AppLanguageScope extends InheritedWidget {
  const AppLanguageScope({
    required this.languageCode,
    required super.child,
    super.key,
  });

  final String languageCode;

  static String of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
          ?.languageCode ??
      'uk';

  @override
  bool updateShouldNotify(AppLanguageScope oldWidget) =>
      languageCode != oldWidget.languageCode;
}

String localizeAppText(String text, String languageCode) {
  if (languageCode != 'en') return text;
  final translated = _english[text];
  if (translated != null) return translated;

  final queue = RegExp(r'^Черга (.+)$').firstMatch(text);
  if (queue != null) return 'Queue ${queue.group(1)}';

  final subqueue = RegExp(r'^Підчерга (.+)$').firstMatch(text);
  if (subqueue != null) return 'Subqueue ${subqueue.group(1)}';

  final queueGroups = RegExp(r'^ГПВ (.+)  ·  ГАВ (.+)$').firstMatch(text);
  if (queueGroups != null) {
    return 'GPV ${queueGroups.group(1)}  ·  GAV '
        '${queueGroups.group(2)!.replaceAll('Не залучено', 'Not involved')}';
  }

  final minuteCount = RegExp(r'^(\d+) хв$').firstMatch(text);
  if (minuteCount != null) return '${minuteCount.group(1)} min';

  final reminderLead = RegExp(
    r'^Локальне сповіщення за (\d+) хв до запланованої зміни\.$',
  ).firstMatch(text);
  if (reminderLead != null) {
    return 'A local alert ${reminderLead.group(1)} minutes before a scheduled change.';
  }

  final detectedAt = RegExp(r'^Виявлено: (.+)$').firstMatch(text);
  if (detectedAt != null) return 'Detected: ${detectedAt.group(1)}';

  final historyDate = RegExp(r'^Графік на (.+) оновлено$').firstMatch(text);
  if (historyDate != null) {
    return 'Schedule for ${historyDate.group(1)} was updated';
  }

  final guideStep = RegExp(r'^(\d+) з (\d+)$').firstMatch(text);
  if (guideStep != null) {
    return '${guideStep.group(1)} of ${guideStep.group(2)}';
  }

  final outageReminder = RegExp(
    r'^Черга (.+): за графіком відключення о (.+)\.$',
  ).firstMatch(text);
  if (outageReminder != null) {
    return 'Queue ${outageReminder.group(1)}: outage scheduled at ${outageReminder.group(2)}.';
  }
  final restorationReminder = RegExp(
    r'^Черга (.+): за графіком живлення має відновитися о (.+)\.$',
  ).firstMatch(text);
  if (restorationReminder != null) {
    return 'Queue ${restorationReminder.group(1)}: power is scheduled to return at ${restorationReminder.group(2)}.';
  }

  final changedQueue = RegExp(
    r'^Черга (.+): перевірте нові інтервали графіка\.$',
  ).firstMatch(text);
  if (changedQueue != null) {
    return 'Queue ${changedQueue.group(1)}: check the updated schedule intervals.';
  }

  final nextChange = RegExp(r'^Наступна зміна о (.+)$').firstMatch(text);
  if (nextChange != null) return 'Next change at ${nextChange.group(1)}';

  final checkedAt = RegExp(r'^(Перевірено|Кешовано): (.+)$').firstMatch(text);
  if (checkedAt != null) {
    final label = checkedAt.group(1) == 'Кешовано' ? 'Cached' : 'Checked';
    return '$label: ${checkedAt.group(2)}';
  }

  final publishedAt = RegExp(r'^Джерело опублікувало графік: (.+)$')
      .firstMatch(text);
  if (publishedAt != null) {
    return 'Schedule published by the source: ${publishedAt.group(1)}';
  }

  final queueSchedule = RegExp(r'^ГПВ (.+) · графік на (сьогодні|завтра)$')
      .firstMatch(text);
  if (queueSchedule != null) {
    final day = queueSchedule.group(2) == 'сьогодні' ? 'today' : 'tomorrow';
    return 'GPV ${queueSchedule.group(1)} · schedule for $day';
  }

  if (text.startsWith('Офіційний графік змінився: ')) {
    const prefix = 'Офіційний графік змінився: ';
    final details = text
        .substring(prefix.length)
        .replaceAll('сьогодні о ', 'today at ')
        .replaceAll('завтра о ', 'tomorrow at ');
    return 'Official schedule changed: $details';
  }
  if (text.startsWith('Не вдалося ')) {
    final colon = text.indexOf(': ');
    if (colon > 0) {
      final prefix = _english[text.substring(0, colon)];
      if (prefix != null) return '$prefix: ${text.substring(colon + 2)}';
    }
  }
  return text.replaceAll('Не залучено', 'Not involved');
}

const Map<String, String> _english = {
  'Відключення Волині': 'Volyn Outages',
  'Не вдалося відкрити офіційний сайт.': 'Could not open the official website.',
  'Графік відключень': 'Outage schedule',
  'Вбудований перегляд графіка доступний у мобільному застосунку. '
          'У браузері відкрийте офіційний сайт окремо.':
      'The schedule viewer is available in the mobile app. Open the official '
      'website separately in a browser.',
  'Відкрити офіційний графік': 'Open official schedule',
  'Офіційний графік змінився. Перевірте актуальний прогноз.':
      'The official schedule changed. Check the latest forecast.',
  'Скасувати': 'Cancel',
  'Очистити': 'Clear',
  'Видалити всі збережені записи про зміни графіка?':
      'Delete all saved schedule change records?',
  'Переглянути': 'View',
  'Не вдалося оновити віджет. Перезапустіть застосунок і спробуйте ще раз.':
      'Could not update the widget. Restart the app and try again.',
  'Спочатку виберіть свою чергу.': 'Select your queue first.',
  'Щоб налаштувати нагадування, виберіть графік на сьогодні.':
      'Select today’s schedule to configure reminders.',
  'Дозвольте сповіщення для застосунку в налаштуваннях Android.':
      'Allow notifications for this app in Android settings.',
  'Сповіщення вимкнені в налаштуваннях Android. Увімкніть їх, щоб отримувати нагадування.': 'Notifications are disabled in Android settings. Enable them to receive reminders.',
  'Про застосунок і дані': 'About the app and data',
  'Це незалежний застосунок, не пов’язаний із Волиньобленерго. Графік '
          'завантажується з офіційного джерела. Під час пошуку адреси населений '
          'пункт і вулиця надсилаються офіційній формі; номер будинку звіряється '
          'на пристрої. Обрана черга, кеш графіка, улюблені й нещодавно вибрані '
          'адреси зберігаються лише на цьому пристрої; історію можна очистити, а '
          'адресу — прибрати з улюблених. Віджет зберігає на пристрої вибрану '
          'чергу й останній стан графіка. Нагадування створюються локально, якщо '
          'їх увімкнути. Застосунок не перевіряє графік у фоні, коли він закритий, '
          'тому віджет і нагадування можуть спиратися на застарілі дані. '
          'Облікового запису й власного сервера немає.':
      'This independent app is not affiliated with Volynoblenergo. Schedules '
      'come from the official source. During an address search, the locality '
      'and street are sent to its form; the house number is matched on this '
      'device. Your queue, cached schedule, favorites, and recent addresses '
      'are stored only on this device. The widget stores your queue and the '
      'latest schedule status locally. Reminders are created locally when '
      'enabled. The app does not check schedules in the background, so widget '
      'and reminder data may become outdated. There is no account or app-owned server.',
  'Закрити': 'Close',
  'Не вдалося відкрити офіційний графік.':
      'Could not open the official schedule.',
  'Не вдалося відкрити профіль GitHub.': 'Could not open the GitHub profile.',
  'Графік': 'Schedule',
  'Моя черга': 'My queue',
  'Налаштування': 'Settings',
  'Відкрити офіційний графік на сайті': 'Open official schedule website',
  'Оновити графік': 'Refresh schedule',
  'Черга': 'Queue',
  'Не вдалося завантажити графік. Перевірте інтернет та спробуйте ще раз.': 'Could not load the schedule. Check your internet connection and try again.',
  'Офіційний сервіс не повернув графік.':
      'The official service did not return a schedule.',
  'Знайдіть чергу за адресою або виберіть її вручну.':
      'Find your queue by address or select it manually.',
  'Вигляд': 'Appearance',
  'Тема оформлення': 'Theme',
  'Як у системі': 'System default',
  'Світла': 'Light',
  'Темна': 'Dark',
  'Мова інтерфейсу': 'App language',
  'Українська': 'Ukrainian',
  'Англійська': 'English',
  'Синій': 'Blue',
  'Зелений': 'Green',
  'Фіолетовий': 'Purple',
  'Помаранчевий': 'Orange',
  'Сповіщення': 'Notifications',
  'Нагадувати про зміни': 'Remind me about schedule changes',
  'Увімкнено. Нагадування спираються на останній завантажений графік.':
      'Enabled. Reminders use the most recently loaded schedule.',
  'Локальне сповіщення за 15 хв до запланованої зміни.':
      'A local alert before a scheduled change.',
  'Локальні сповіщення за {minutes} хв до зміни.':
      'Local alerts {minutes} minutes before a change.',
  'Нагадування доступні в Android-застосунку':
      'Reminders are available in the Android app.',
  'Потрібна вибрана черга та графік на сьогодні. У фоні графік не '
          'оновлюється, а Android може затримати сповіщення.':
      'A queue and today’s schedule are required. The schedule is not updated '
      'in the background, and Android may delay notifications.',
  'Віджет і зміни графіка': 'Widget and schedule changes',
  'Віджет на головному екрані': 'Home-screen widget',
  'Показує чергу та прогнозований стан на сьогодні. Перетягніть межі '
          'віджета, щоб перемкнути компактний і повний вигляд. Додайте через '
          'меню віджетів Android; він оновлюється після завантаження графіка на '
          'сьогодні у відкритому застосунку.':
      'Shows your queue and today’s forecast. Resize it to switch between '
      'compact and full layouts. Add it from Android’s widget picker; it '
      'updates after today’s schedule is loaded while the app is open.',
  'Зміна офіційного графіка': 'Official schedule changes',
  'Застосунок порівнює нові завантаження, поки відкритий, і показує '
          'сповіщення, якщо прогноз змінився. Перевірки у фоні немає.':
      'The app compares new schedule downloads while open and alerts you when '
      'the forecast changes. Background checks are not performed.',
  'Про застосунок': 'About',
  'Створив студент 3 курсу ІПЗ ЛНТУ':
      'Created by a third-year IPZ student at LNTU',
  'extremeowen · GitHub': 'extremeowen · GitHub',
  'Джерела та дані': 'Sources and data',
  'Офіційне джерело': 'Official source',
  'Відкрити сайт Волиньобленерго': 'Open Volynoblenergo website',
  'Конфіденційність і дані': 'Privacy and data',
  'Як застосунок використовує дані': 'How the app uses data',
  'Сьогодні': 'Today',
  'Завтра': 'Tomorrow',
  'Волинська область': 'Volyn Oblast',
  'Офіційний графік усіх черг': 'Official schedule for all queues',
  'Знайти чергу': 'Find queue',
  'За адресою': 'By address',
  'Обрати чергу вручну': 'Choose queue manually',
  'Улюблені адреси': 'Favorite addresses',
  'Нещодавні адреси': 'Recent addresses',
  'Очистити історію': 'Clear history',
  'Прибрати з улюблених': 'Remove from favorites',
  'Зберегти адресу': 'Save address',
  'Змінити адресу': 'Edit address',
  'Знайти чергу за адресою': 'Find queue by address',
  'Населений пункт': 'Locality',
  'Наприклад, Луцьк': 'For example, Lutsk',
  'Пн': 'Mon',
  'Вт': 'Tue',
  'Ср': 'Wed',
  'Чт': 'Thu',
  'Пт': 'Fri',
  'Сб': 'Sat',
  'Нд': 'Sun',
  'Вулиця': 'Street',
  'Будинок': 'House',
  'Офіційний сайт не надає готових списків населених пунктів і вулиць, '
          'тому введіть їхні назви без скорочень. Будинок можна буде вибрати зі '
          'списку офіційних результатів.':
      'The official site does not provide locality or street lists. Enter '
      'their full names; you can choose a house from the official results.',
  'Шукаю адресу…': 'Searching…',
  'Знайти будинки': 'Find houses',
  'Обрати свою чергу ГПВ': 'Choose your GPV queue',
  'Оберіть підчергу': 'Choose a subqueue',
  'Після вибору з’являться інтервали за офіційним графіком.':
      'The official schedule intervals will appear after you choose.',
  'Джерело опублікувало графік: ': 'Schedule published by the source: ',
  'Кешовано': 'Cached',
  'Перевірено': 'Checked',
  ' · дані можуть бути застарілими': ' · data may be outdated',
  'Показано останній локальний графік; перевірте зміни на офіційному сайті.': 'Showing the last locally saved schedule; check for updates on the official site.',
  'Нагадування працюють за останнім отриманим графіком. Android може затримати їх.':
      'Reminders use the latest received schedule. Android may delay them.',
  'Автооновлення кожну хвилину, поки застосунок відкритий.':
      'Auto-refreshes every minute while the app is open.',
  'На сьогодні інтервалів більше немає.':
      'There are no more intervals for today.',
  'Не вдалося оновити графік. Показано останню завантажену версію.':
      'Could not refresh the schedule. Showing the last downloaded version.',
  'Таблиця': 'Table',
  'Повний графік': 'Full schedule',
  'Не вдалося прочитати інтервали з офіційного графіка.':
      'Could not read intervals from the official schedule.',
  'Показати офіційний графік': 'Show official schedule',
  'Інтервали зчитані з офіційного графіка. Дані можуть змінюватися.':
      'Intervals are read from the official schedule. Data may change.',
  'можливе відключення': 'possible outage',
  'електропостачання є': 'power is available',
  'Можливе відключення': 'Possible outage',
  'Електропостачання є': 'Power is available',
  'Можливе відключення зараз': 'Possible outage now',
  'Наступна зміна о ': 'Next change at ',
  'Увага. Графік прогнозний і може змінюватися протягом доби. '
          'Перевіряйте актуальну інформацію на офіційному сайті.':
      'Forecast only: the schedule may change during the day. Check the '
      'official website for current information.',
  'Спробувати ще раз': 'Try again',
  'Вкажіть населений пункт і вулицю.': 'Enter a locality and street.',
  'Сайт не знайшов цю адресу. Перевірте назви без скорочень.':
      'The site did not find this address. Check the full names.',
  'Офіційний сервіс не надав список номерів будинків.':
      'The official service did not return house numbers.',
  'За даними офіційного сервісу, адресу не залучено до ГПВ.': 'The official service says this address is not included in the GPV schedule.',
  'Офіційний сервіс не повернув номер підчерги для графіка.':
      'The official service did not return a schedule subqueue.',
  'Чергу не обрано': 'No queue selected',
  'Відкрийте застосунок, щоб вибрати свою чергу.':
      'Open the app to choose your queue.',
  'Відкрийте застосунок, щоб оновити графік.':
      'Open the app to refresh the schedule.',
  'Немає даних на цей час.': 'No data for this time.',
  'Кешовані дані': 'Cached data',
  'Офіційний графік': 'Official schedule',
  'Наступну зміну не вказано': 'No next change listed',
  'За графіком світло є': 'Power is scheduled to be available',
  'За графіком можливе відключення':
      'An outage is possible according to the schedule',
  'Світло є': 'Power is available',
  'Оновіть графік у застосунку.': 'Refresh the schedule in the app.',
  'Виберіть чергу в застосунку.': 'Choose a queue in the app.',
  'Історія змін графіка': 'Schedule change history',
  'Немає зафіксованих змін графіка.': 'No schedule changes have been recorded.',
  'Очистити історію змін': 'Clear change history',
  'Час нагадування': 'Reminder lead time',
  'Попереджати про відключення': 'Alert before outages',
  'Попереджати про відновлення': 'Alert before power restoration',
  'Сповіщати про зміну графіка': 'Notify when the schedule changes',
  'Одразу після перевірки оновленого офіційного графіка.':
      'As soon as a refreshed official schedule is detected.',
  'Оновлено графік відключень': 'Outage schedule updated',
  'Перевірте актуальний графік на офіційному сайті.':
      'Check the current schedule on the official website.',
  'Можливе відновлення': 'Possible restoration',
  'Нагадування про графік': 'Schedule reminders',
  'Нагадування перед змінами за вибраною чергою.':
      'Alerts before changes for the selected queue.',
  'Колір акценту віджета': 'Widget accent color',
  'Фон віджета': 'Widget background',
  'Темний': 'Dark',
  'Світлий': 'Light',
  'Показувати час наступної зміни': 'Show next change time',
  'Показувати джерело та час оновлення': 'Show source and refresh time',
  'Короткий вступ': 'Quick introduction',
  'Почати': 'Get started',
  'Далі': 'Next',
  'Пропустити': 'Skip',
  '1 з 3': '1 of 3',
  '2 з 3': '2 of 3',
  '3 з 3': '3 of 3',
  'Знайдіть свою чергу': 'Find your queue',
  'Введіть населений пункт, вулицю та будинок або виберіть чергу вручну.':
      'Enter your locality, street, and house, or choose a queue manually.',
  'Перевіряйте офіційний графік': 'Check the official schedule',
  'Прогноз може змінюватися. Застосунок порівнює нові завантаження, поки відкритий.':
      'Forecasts can change. The app compares new downloads while it is open.',
  'Налаштуйте нагадування й віджет': 'Set up reminders and the widget',
  'Додайте віджет на головний екран і ввімкніть локальні сповіщення в налаштуваннях.': 'Add the widget to your home screen and enable local notifications in settings.',
};
