import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_store.dart';

class Api {
  static const String baseUrl = "http://localhost:8080";

  static Future<Map<String, String>> _headers({bool auth = false}) async {
    final h = <String, String>{
      "Content-Type": "application/json",
    };

    if (auth) {
      final t = await AuthStore.token();
      if (t != null && t.isNotEmpty) {
        h["Authorization"] = "Bearer $t";
      }
    }
    return h;
  }

  static Future<Map<String, dynamic>> post(
      String path,
      Map body, {
        bool auth = false,
      }) async {
    final uri = Uri.parse("$baseUrl$path");

    http.Response res;
    try {
      res = await http.post(
        uri,
        headers: await _headers(auth: auth),
        body: jsonEncode(body),
      );
    } catch (e) {
      throw {"error": "Network error: $e"};
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(res.body);
    } catch (_) {
      throw {"error": "HTTP ${res.statusCode} (non-JSON): ${res.body}"};
    }

    if (res.statusCode >= 400) {
      final msg = (decoded is Map && decoded["error"] != null)
          ? decoded["error"].toString()
          : res.body;
      throw {"error": "HTTP ${res.statusCode}: $msg"};
    }

    if (decoded is Map<String, dynamic>) return decoded;

    throw {"error": "Unexpected response: ${res.body}"};
  }

  static Future<List<dynamic>> getList(
      String path, {
        bool auth = false,
      }) async {
    final uri = Uri.parse("$baseUrl$path");

    http.Response res;
    try {
      res = await http.get(
        uri,
        headers: await _headers(auth: auth),
      );
    } catch (e) {
      throw {"error": "Network error: $e"};
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(res.body);
    } catch (_) {
      throw {"error": "HTTP ${res.statusCode} (non-JSON): ${res.body}"};
    }

    if (res.statusCode >= 400) {
      final msg = (decoded is Map && decoded["error"] != null)
          ? decoded["error"].toString()
          : res.body;
      throw {"error": "HTTP ${res.statusCode}: $msg"};
    }

    if (decoded is List) return decoded;

    throw {"error": "Unexpected response: ${res.body}"};
  }
}
