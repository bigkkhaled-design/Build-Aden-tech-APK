import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/router_models.dart';

class RouterStorage {
  static const _key = 'aden_tech_saved_routers_v1';

  static Future<List<SavedRouter>> loadRouters() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => SavedRouter.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveRouters(List<SavedRouter> routers) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(routers.map((r) => r.toJson()).toList());
    await prefs.setString(_key, encoded);
  }
}
