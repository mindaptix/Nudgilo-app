import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:nudgilo/models/reminder.dart';
import 'package:nudgilo/services/reminder_api.dart';
import 'package:nudgilo/theme/nudgilo_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('stored reminders belong to this installation and stay local', () async {
    SharedPreferences.setMockInitialValues({
      'installation_id': 'this-phone',
      'reminders:other-phone': '[{"title":"Private reminder"}]',
    });
    final api = LocalReminderApi(
      // Any accidental use of the shared reminders API fails the test.
      client: MockClient((_) async => fail('Unexpected network request')),
    );
    addTearDown(api.close);
    expect(await api.list(), isEmpty);

    final reminder = await api.saveManual(
      Reminder(
        id: 'draft',
        title: 'Bring keys',
        category: ReminderCategory.personal,
        eventAt: DateTime.now().add(const Duration(days: 1)),
        items: [ChecklistItem(label: 'Keys')],
        source: ReminderSource.manual,
      ),
    );
    await api.setChecklistItem(reminder.id, 0, true);
    await api.changeStatus(reminder, ReminderStatus.snoozed, snoozeMinutes: 5);

    final reopened = LocalReminderApi();
    addTearDown(reopened.close);
    final saved = (await reopened.list()).single;
    expect(saved.title, 'Bring keys');
    expect(saved.items.single.checked, isTrue);
    expect(saved.status, ReminderStatus.snoozed);
    expect(saved.snoozedUntil, isNotNull);
  });
}
