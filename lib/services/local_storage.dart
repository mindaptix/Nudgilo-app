import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class LocalStorage {
  LocalStorage._();

  static const _installationIdKey = 'installation_id';
  static Future<String>? _installationId;

  /// A cached future belongs to the test that created it.
  @visibleForTesting
  static void resetForTesting() => _installationId = null;

  /// Returns the persisted ID, initializing it once for concurrent callers.
  static Future<String> get installationId =>
      _installationId ??= _loadInstallationId();

  static Future<String> _loadInstallationId() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      // Discard cached writes that the platform may have failed to persist.
      await preferences.reload();
      final existingId = preferences.getString(_installationIdKey);
      if (existingId != null && existingId.trim().isNotEmpty) {
        return existingId;
      }

      final id = const Uuid().v4();
      if (!await preferences.setString(_installationIdKey, id)) {
        throw StateError('Could not save the installation ID.');
      }
      return id;
    } catch (_) {
      _installationId = null;
      rethrow;
    }
  }
}
