import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrosense/models.dart';
import 'package:hydrosense/services/ble_service.dart';
import 'package:hydrosense/services/hydration_controller.dart';
import 'package:hydrosense/services/notification_service.dart';
import 'package:hydrosense/screens/history_screen.dart';
import 'package:hydrosense/screens/reset_screen.dart';
import 'package:hydrosense/widgets/hydro_widgets.dart';
import 'package:hydrosense/widgets/raw_log_panel.dart';

/// BleService palsu untuk test UI (BleService asli memakai plugin Bluetooth).
class FakeBle extends ChangeNotifier implements BleService {
  @override
  bool get isConnected => false;

  @override
  final List<String> rawLogs = [];

  @override
  void clearRawLogs() => rawLogs.clear();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  HydrationController make() => HydrationController(NotificationService());

  test('parse record Log dari ESP32', () {
    final e = DeviceEvent.parse('12,1764576000,345.2,-100,MINUM,3')!;
    expect(e.seq, 12);
    expect(e.deltaMl, -100);
    expect(e.type, 'MINUM');
    expect(e.key, '3:12');
    expect(e.time, DateTime.fromMillisecondsSinceEpoch(1764576000 * 1000));
    expect(DeviceEvent.parse('rusak'), isNull);
    expect(DeviceEvent.parse('a,b,c,d,MINUM,1'), isNull);
  });

  test('event MINUM dicatat sekali walau dikirim ulang saat sinkron', () {
    final c = make();
    final e = DeviceEvent.parse('1,1764576000,400,-100,MINUM,2')!;
    c.onEvent(e);
    c.onEvent(e);
    expect(c.history.length, 1);
    expect(c.history.single.ml, 100);
    // seq sama tapi boot berbeda = event baru
    c.onEvent(DeviceEvent.parse('1,1764579600,300,-100,MINUM,3')!);
    expect(c.history.length, 2);
  });

  test('event selain MINUM tidak dicatat', () {
    final c = make();
    c.onEvent(DeviceEvent.parse('1,1764576000,600,200,ISI_ULANG,1')!);
    c.onEvent(DeviceEvent.parse('2,1764576100,100,-600,PERLU_KONFIRMASI,1')!);
    c.onEvent(DeviceEvent.parse('3,1764576200,1800,0,ANOMALI,1')!);
    expect(c.history, isEmpty);
  });

  test('status berat: abaikan saat botol diangkat atau sensor error', () {
    final c = make();
    c.onReading(const SensorReading(400));
    expect(c.remainingMl, 400);
    c.onReading(const SensorReading(-420, lifted: true));
    expect(c.remainingMl, 400);
    c.onReading(const SensorReading(0, sensorError: true));
    expect(c.remainingMl, 400);
    expect(c.sensorError, isTrue);
    c.onReading(const SensorReading(350));
    expect(c.remainingMl, 350);
  });

  test('status mengikuti rata-rata ml/jam (jendela 3 jam)', () {
    final c = make();
    expect(c.status, DrinkStatus.harusMinum);
    final now = DateTime.now();
    c.history = [DrinkEntry(now, 240)]; // 80 ml/jam
    expect(c.status, DrinkStatus.cukupMinum);
    c.history = [DrinkEntry(now, 330)]; // 110 ml/jam
    expect(c.status, DrinkStatus.sangatCukupMinum);
    c.history = [DrinkEntry(now, 150)]; // 50 ml/jam
    expect(c.status, DrinkStatus.harusMinum);
  });

  test('jam aktif pengingat, termasuk lewat tengah malam', () {
    const day = ReminderSettings(startMinute: 7 * 60, endMinute: 22 * 60);
    expect(day.isActiveAt(DateTime(2026, 1, 1, 12)), isTrue);
    expect(day.isActiveAt(DateTime(2026, 1, 1, 23)), isFalse);
    expect(day.nextActive(DateTime(2026, 1, 1, 23)), DateTime(2026, 1, 2, 7));
    const night = ReminderSettings(startMinute: 20 * 60, endMinute: 6 * 60);
    expect(night.isActiveAt(DateTime(2026, 1, 1, 2)), isTrue);
    expect(night.isActiveAt(DateTime(2026, 1, 1, 12)), isFalse);
  });

  for (final entry in {
    DrinkStatus.harusMinum: 50.0,
    DrinkStatus.cukupMinum: 85.0,
    DrinkStatus.sangatCukupMinum: 140.0,
  }.entries) {
    testWidgets('StatusCard tampil tanpa overflow: ${entry.key.label}',
        (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: StatusCard(status: entry.key, averagePerHour: entry.value),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text(entry.key.label), findsOneWidget);
      expect(find.text('${entry.value.round()}'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  test('total harian dan 7 hari terakhir', () {
    final c = make();
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1, 12);
    c.history = [
      DrinkEntry(yesterday, 200),
      DrinkEntry(now, 100),
      DrinkEntry(now, 150),
    ];
    expect(c.totalForDay(now), 250);
    expect(c.totalForDay(yesterday), 200);
    final week = c.lastDays(7);
    expect(week.length, 7);
    expect(week.last.ml, 250);
    expect(week[5].ml, 200);
    expect(week.first.ml, 0);
  });

  for (final f in [0.0, 0.5, 1.0]) {
    testWidgets('botol, meteran, baterai tampil tanpa overflow (isi $f)',
        (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              height: BottleView.bodyHeight + BottleView.shadowExtra,
              child: Row(children: [
                const Expanded(child: BatteryIndicator(percent: 70)),
                BottleView(fraction: f),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: LevelMeter(
                        fraction: f, maxMl: 600, remainingMl: f * 600),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('${(f * 600).round()} ml'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('HistoryScreen: kosong dan berisi', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final c = make();

    await tester.pumpWidget(MaterialApp(home: HistoryScreen(controller: c)));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada catatan minum'), findsOneWidget);

    final now = DateTime.now();
    c.history = [
      DrinkEntry(DateTime(now.year, now.month, now.day - 2, 9), 120),
      DrinkEntry(now, 100),
    ];
    c.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('Hari ini'), findsOneWidget);
    expect(find.text('+100 ml'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('+120 ml'), 200);
    expect(find.text('+120 ml'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('clearHistory menghapus catatan tapi event lama tidak muncul lagi', () async {
    final c = make();
    final e = DeviceEvent.parse('1,1764576000,400,-100,MINUM,2')!;
    c.onEvent(e);
    expect(c.history.length, 1);
    await c.clearHistory();
    expect(c.history, isEmpty);
    c.onEvent(e); // dikirim ulang saat sinkron: harus tetap diabaikan
    expect(c.history, isEmpty);
    c.onEvent(DeviceEvent.parse('2,1764576100,300,-100,MINUM,2')!);
    expect(c.history.length, 1);
  });

  test('resetReminderSettings mengembalikan nilai bawaan', () async {
    final c = make();
    await c.updateSettings(const ReminderSettings(
        enabled: false, intervalMinutes: 120, startMinute: 0, endMinute: 60));
    await c.resetReminderSettings();
    expect(c.settings.enabled, isTrue);
    expect(c.settings.intervalMinutes, 60);
    expect(c.settings.startMinute, 7 * 60);
  });

  testWidgets('ResetScreen: kalibrasi nonaktif saat ESP32 belum terhubung',
      (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final c = make();
    final ble = FakeBle();
    await tester.pumpWidget(
        MaterialApp(home: ResetScreen(controller: c, ble: ble)));
    await tester.pumpAndSettle();
    expect(find.text('Hubungkan ke ESP32 terlebih dahulu'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Reset semua'), 200);
    expect(find.text('Reset semua'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RawBleLogPanel menampilkan log raw ESP32 tanpa overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final ble = FakeBle();
    ble.rawLogs.addAll([
      '[12:43:06] TX: TIME:1765863786',
      '[12:43:06] STATUS: W:350.0,S:1,L:0,E:0',
      '[12:43:07] LOG: 1,1765863786,350.0,-100,MINUM,2',
    ]);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: RawBleLogPanel(ble: ble),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('ESP32 Raw Log (3)'), findsOneWidget);
    expect(find.textContaining('STATUS: W:350.0,S:1,L:0,E:0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
