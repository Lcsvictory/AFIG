import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// HTTP 요청에서 쿠키를 관리하는 클래스
/// 서버로부터 받은 Set-Cookie 헤더를 저장하고, 이후 요청 시 Cookie 헤더에 포함
class CookieManager {
  static final CookieManager _instance = CookieManager._internal();
  factory CookieManager() => _instance;
  CookieManager._internal();

  final _storage = const FlutterSecureStorage();
  static const String _cookieKey = 'session_cookies';

  /// 응답에서 쿠키를 추출하여 저장
  Future<void> saveCookiesFromResponse(http.Response response) async {
    final setCookieHeaders = response.headers['set-cookie'];
    if (setCookieHeaders != null && setCookieHeaders.isNotEmpty) {
      await _storage.write(key: _cookieKey, value: setCookieHeaders);
    }
  }

  /// 저장된 쿠키를 가져옴
  Future<String?> getCookies() async {
    return await _storage.read(key: _cookieKey);
  }

  /// 요청 헤더에 쿠키 추가
  Future<Map<String, String>> getHeadersWithCookies(Map<String, String> headers) async {
    final cookies = await getCookies();
    if (cookies != null && cookies.isNotEmpty) {
      headers['Cookie'] = cookies;
    }
    return headers;
  }

  /// 쿠키 삭제 (로그아웃 시 사용)
  Future<void> clearCookies() async {
    await _storage.delete(key: _cookieKey);
  }
}
