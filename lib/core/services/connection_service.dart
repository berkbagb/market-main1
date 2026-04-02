import 'package:shared_preferences/shared_preferences.dart';

class ConnectionService {
  static const String _ipKey = 'saved_server_ip';

  // IP ve Port bilgisini kaydet (Örn: "192.168.1.37:8080")
  static Future<void> setServerAddress(String address) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ipKey, address);
  }

  // Kayıtlı adresi getir
  static Future<String?> getServerAddress() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_ipKey);
  }
}
