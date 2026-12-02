import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class _CacheEntry {
  final dynamic data;
  final DateTime expiresAt;
  _CacheEntry(this.data, this.expiresAt);
  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// Lightweight two-tier cache (in-memory + SharedPreferences) to reduce
/// repeated backend/DB calls across screens and app restarts.
class LocalCache {
  static final Map<String, _CacheEntry> _memory = {};
  static SharedPreferences? _prefs;

  static Future<SharedPreferences> _getPrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  /// Returns cached data if fresh (memory first, then SharedPreferences),
  /// otherwise calls [fetcher], caches the result, and returns it.
  static Future<T> getOrFetch<T>(
    String key,
    Future<T> Function() fetcher, {
    Duration ttl = const Duration(minutes: 5),
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final mem = _memory[key];
      if (mem != null && !mem.isExpired) {
        return mem.data as T;
      }

      final prefs = await _getPrefs();
      final raw = prefs.getString('cache_$key');
      final expMs = prefs.getInt('cache_exp_$key');
      if (raw != null && expMs != null) {
        final exp = DateTime.fromMillisecondsSinceEpoch(expMs);
        if (DateTime.now().isBefore(exp)) {
          final decoded = jsonDecode(raw);
          _memory[key] = _CacheEntry(decoded, exp);
          return decoded as T;
        }
      }
    }

    final fresh = await fetcher();
    await set(key, fresh, ttl: ttl);
    return fresh;
  }

  static Future<void> set(
    String key,
    dynamic data, {
    Duration ttl = const Duration(minutes: 5),
  }) async {
    final exp = DateTime.now().add(ttl);
    _memory[key] = _CacheEntry(data, exp);
    try {
      final prefs = await _getPrefs();
      await prefs.setString('cache_$key', jsonEncode(data));
      await prefs.setInt('cache_exp_$key', exp.millisecondsSinceEpoch);
    } catch (_) {
      // Ignore if data is not JSON-serializable; in-memory cache still holds it.
    }
  }

  static Future<void> invalidate(String key) async {
    _memory.remove(key);
    final prefs = await _getPrefs();
    await prefs.remove('cache_$key');
    await prefs.remove('cache_exp_$key');
  }

  static Future<void> clear() async {
    _memory.clear();
    final prefs = await _getPrefs();
    for (final k in prefs.getKeys().where((k) => k.startsWith('cache_'))) {
      await prefs.remove(k);
    }
  }
}
