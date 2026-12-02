import 'dart:async';
import 'dart:convert';
import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Polls `/api/notifications/unread` periodically and displays new notifications
/// in the mobile notification bar via AwesomeNotifications.
class NotificationPoller {
  static Timer? _timer;
  static const _storage = FlutterSecureStorage();
  static final Set<String> _shownIds = {};
  static bool _isPolling = false;

  static void start() {
    _timer?.cancel();
    _poll();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _poll());
  }

  static void stop() {
    _timer?.cancel();
    _timer = null;
  }

  static Future<void> _poll() async {
    if (_isPolling) return;
    _isPolling = true;
    try {
      final token = await _storage.read(key: 'token');
      final baseUrl = dotenv.env['BASE_URL'];
      if (token == null || baseUrl == null) return;

      final res = await http.get(
        Uri.parse('$baseUrl/notifications/unread'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode != 200) return;

      final List<dynamic> list = jsonDecode(res.body);
      for (final item in list) {
        final id = item['id']?.toString();
        if (id == null || _shownIds.contains(id)) continue;
        _shownIds.add(id);

        await AwesomeNotifications().createNotification(
          content: NotificationContent(
            id: id.hashCode & 0x7fffffff,
            channelKey: 'basic_channel',
            title: item['title']?.toString() ?? 'Qurbani Update',
            body: item['body']?.toString() ?? '',
            notificationLayout: NotificationLayout.Default,
          ),
        );

        // Mark as read so it isn't fetched again
        await http.put(
          Uri.parse('$baseUrl/notifications/$id/read'),
          headers: {'Authorization': 'Bearer $token'},
        );
      }
    } catch (_) {
      // Silently ignore network/polling errors
    } finally {
      _isPolling = false;
    }
  }
}
