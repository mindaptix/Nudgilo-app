import 'package:flutter_test/flutter_test.dart';
import 'package:nudgilo/services/google_sync_service.dart';
import 'package:nudgilo/theme/nudgilo_tokens.dart';

void main() {
  test('Gmail only surfaces subjects with evidence of a travel booking', () {
    final category = GoogleSyncService.gmailBookingCategory;
    expect(category('App 1.0.7 for iOS is now available to test'), isNull);
    expect(category("What's new: an app builder under your brand"), isNull);
    expect(
      category('Your flight booking is confirmed'),
      ReminderCategory.travel,
    );
    expect(category('Hotel reservation confirmation'), ReminderCategory.hotel);
    expect(category('Hotel discounts this weekend'), isNull);
  });
}
