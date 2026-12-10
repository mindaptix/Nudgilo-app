import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

typedef AccountSession = ({String name, String email, String token});

class AccountSessionStore {
  static const _key = 'account_session';

  static Future<AccountSession?> read() async {
    final preferences = await SharedPreferences.getInstance();
    final value = preferences.get(_key);
    if (value is! String) return null;
    final Object? data;
    try {
      data = jsonDecode(value);
    } on FormatException {
      return null;
    }
    if (data
        case {
          'name': final String name,
          'email': final String email,
          'token': final String token,
        }
        when token.isNotEmpty) {
      return (name: name, email: email, token: token);
    }
    return null;
  }

  static Future<void> save(AccountSession session) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _key,
      jsonEncode({
        'name': session.name,
        'email': session.email,
        'token': session.token,
      }),
    );
    if (!saved) {
      await preferences.reload();
      throw StateError('Could not persist the account session.');
    }
  }

  static Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.remove(_key)) {
      await preferences.reload();
      throw StateError('Could not clear the account session.');
    }
  }
}
