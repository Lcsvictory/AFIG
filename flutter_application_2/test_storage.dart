import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() async {
  // 테스트 1: const 사용
  final storage1 = const FlutterSecureStorage();
  final storage2 = const FlutterSecureStorage();
  print('const 사용 시 같은 인스턴스? ${identical(storage1, storage2)}');
  
  // 테스트 2: 일반 생성
  final storage3 = FlutterSecureStorage();
  final storage4 = FlutterSecureStorage();
  print('일반 생성 시 같은 인스턴스? ${identical(storage3, storage4)}');
}
