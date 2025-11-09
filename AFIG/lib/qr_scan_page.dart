import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'utils/storage.dart'; // 통합 스토리지

// 서버 URL 및 엔드포인트 상수 정의 (실제 운영 환경에 맞게 수정 필요)
const String _baseUrl = 'http://lcsvictory.cloud:5250'; 
const String _qrAttendanceEndpoint = '/student/check-attendance'; // QR 출석체크 엔드포인트
const String _refreshTokenEndpoint = '/refresh'; // 리프레시 토큰 엔드포인트

class QrScanPage extends StatefulWidget {
  const QrScanPage({super.key});

  @override
  State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal, // noDuplicates → normal로 변경
    facing: CameraFacing.back,
  );

  bool _isProcessing = false; // API 호출 진행 상태
  String? _lastScannedValue; // 마지막 스캔된 값 저장
  DateTime? _lastScanTime; // 마지막 스캔 시간

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<http.Response?> _httpClient(String method, String endpoint, {Map<String, String>? headers, Object? body}) async {
    if (!mounted) return null;
    String? accessToken = await secureStorage.read(key: accessTokenKey);

    if (accessToken == null) {
      _handleLogout("액세스 토큰이 없습니다. 다시 로그인해주세요.");
      return null;
    }

    final url = Uri.parse(_baseUrl + endpoint);
    final allHeaders = {
      'Content-Type': 'application/json; charset=UTF-8',
      'Authorization': 'Bearer $accessToken',
      ...?headers,
    };

    http.Response response;
    try {
      switch (method.toUpperCase()) {
        case 'GET':
          response = await http.get(url, headers: allHeaders).timeout(const Duration(seconds: 10));
          break;
        case 'POST':
          response = await http.post(url, headers: allHeaders, body: body).timeout(const Duration(seconds: 10));
          break;
        default:
          throw Exception('Unsupported HTTP method: $method');
      }
    } catch (e) {
      if (!mounted) return null;
      _showApiErrorDialog('네트워크 오류가 발생했습니다: ${e.runtimeType}. 연결을 확인해주세요.');
      return null;
    }

    if (response.statusCode == 401) {
      if (!mounted) return null;
      final newAccessToken = await _refreshToken();
      if (newAccessToken != null) {
        final retryHeaders = {
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer $newAccessToken',
          ...?headers,
        };
        try {
          switch (method.toUpperCase()) {
            case 'GET':
              return await http.get(url, headers: retryHeaders).timeout(const Duration(seconds: 10));
            case 'POST':
              return await http.post(url, headers: retryHeaders, body: body).timeout(const Duration(seconds: 10));
            default:
              throw Exception('Unsupported HTTP method for retry: $method');
          }
        } catch (e) {
          if (!mounted) return null;
          _showApiErrorDialog('재시도 중 네트워크 오류: ${e.runtimeType}');
          return null;
        }
      } else {
        if (!mounted) return null;
        _handleLogout("세션이 만료되었습니다. 다시 로그인해주세요.");
        return null;
      }
    }
    return response;
  }

  Future<String?> _refreshToken() async {
    if (!mounted) return null;
    final String? refreshToken = await secureStorage.read(key: refreshTokenKey);
    if (refreshToken == null) {
      return null; // 리프레시 토큰 없으면 새 액세스 토큰 받을 수 없음
    }

    final String refreshUrl = _baseUrl + _refreshTokenEndpoint;
    try {
      final response = await http.post(
        Uri.parse(refreshUrl),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({'refresh_token': refreshToken}),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final responseBody = jsonDecode(utf8.decode(response.bodyBytes));
        final String? newAccessToken = responseBody['access_token'];
        if (newAccessToken != null) {
          await secureStorage.write(key: accessTokenKey, value: newAccessToken);
          // 서버가 새 리프레시 토큰도 발급한다면 여기서 저장
          // final String? newRefreshToken = responseBody['refresh_token'];
          // if (newRefreshToken != null) await secureStorage.write(key: refreshTokenKey, value: newRefreshToken);
          return newAccessToken;
        }
      }
    } catch (e) {
      // 오류 로깅 또는 처리
      print('리프레시 토큰 요청 중 오류: $e');
    }
    return null;
  }

  Future<void> _handleLogout(String message) async {
    await secureStorage.delete(key: accessTokenKey);
    await secureStorage.delete(key: refreshTokenKey);
    if (!mounted) return;
    // QR 페이지를 닫고, 세션 만료 결과를 이전 페이지로 전달
    Navigator.of(context).pop({'status': 'SESSION_EXPIRED', 'message': message});
  }

  void _showApiErrorDialog(String message, {bool popOnClose = false}) {
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false, // 사용자가 명시적으로 닫도록
        builder: (context) => AlertDialog(
          title: const Text('오류'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // 다이얼로그 닫기
                if (popOnClose && mounted) {
                   Navigator.of(context).pop(); // API 오류 시 QR 페이지도 닫기
                }
              },
              child: const Text('확인'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _submitQrAttendance(String qrData) async {
    if (!mounted) return;
    setState(() {
      _isProcessing = true;
    });

    // 서버가 기대하는 요청 본문 형식에 따라 수정 (예: {'qr_data': qrData})
    final requestBody = jsonEncode({'qr_data': qrData});

    final response = await _httpClient('POST', _qrAttendanceEndpoint, body: requestBody);

    if (!mounted) return; // 비동기 작업 후 mounted 상태 재확인

    if (response != null) {
      if (response.statusCode == 200 || response.statusCode == 201) { // 201 Created도 성공으로 간주
        final responseBody = jsonDecode(utf8.decode(response.bodyBytes));
        // // 성공 메시지 구성 (서버 응답에 따라 필드명 조정 필요)
        // final String status = responseBody['status']?.toString() ?? '알 수 없음';
        // final String? studentNumber = responseBody['student_number']?.toString();
        // final String? lectureId = responseBody['lecture_id']?.toString();
        
        // String successMessage = '출석 처리 요청 성공! 상태: $status ';
        // if (studentNumber != null) successMessage += '학번: $studentNumber ';
        // if (lectureId != null) successMessage += '강의 ID: $lectureId';
        //
        // ScaffoldMessenger.of(context).showSnackBar(
        //   SnackBar(
        //     content: Text(successMessage),
        //     duration: const Duration(seconds: 3),
        //   ),
        // );
        Navigator.of(context).pop({'status': 'SUCCESS', 'data': responseBody}); // 성공 결과와 함께 QR 페이지 닫기
      } else {
        String errorMessage = '출석 처리 실패';
        try {
          final errorBody = jsonDecode(utf8.decode(response.bodyBytes));
          errorMessage += ': ${errorBody['message'] ?? '서버에서 오류가 발생했습니다.'} (코드: ${response.statusCode})';
        } catch (e) {
          errorMessage += ': 응답 처리 중 오류 (코드: ${response.statusCode})';
        }
        _showApiErrorDialog(errorMessage);
      }
    }
    // _httpClient 내부에서 null을 반환했다면 (네트워크 오류, 토큰 관련 문제 등)
    // 이미 _showApiErrorDialog 또는 _handleLogout이 호출되었을 수 있음.

    setState(() {
      _isProcessing = false;
      // _handled는 제거됨 (더 이상 사용하지 않음)
    });
  }

  void _onDetect(BarcodeCapture capture) async {
    // 이미 처리 중이거나 바코드가 없으면 무시
    if (_isProcessing || capture.barcodes.isEmpty) return;

    final String? value = capture.barcodes.first.rawValue;
    if (value == null || value.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('인식된 QR 코드에 데이터가 없습니다.')),
      );
      return;
    }

    // 같은 QR 코드를 2초 이내에 중복 스캔하는 것 방지
    final now = DateTime.now();
    if (_lastScannedValue == value &&
        _lastScanTime != null &&
        now.difference(_lastScanTime!).inSeconds < 1) {
      print('중복 스캔 방지: 같은 QR 코드 ($value)');
      return;
    }

    // 스캔 정보 업데이트
    _lastScannedValue = value;
    _lastScanTime = now;
    
    await HapticFeedback.mediumImpact();
    if (!mounted) return;

    await _submitQrAttendance(value);
  }

  Rect _calcScanWindow(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final side = (size.width * 0.72).clamp(220.0, 340.0).toDouble();
    final left = (size.width - side) / 2;
    final shiftUp = size.height * 0.05;
    final top = (size.height - side) / 2 - shiftUp;
    return Rect.fromLTWH(left, top, side, side);
  }

  @override
  Widget build(BuildContext context) {
    final scanWindow = _calcScanWindow(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text('QR 스캔'),
        centerTitle: true,
        leading: _isProcessing ? Container() : const BackButton(), // 처리 중일 때는 뒤로가기 버튼 숨김
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            fit: BoxFit.cover,
            scanWindow: scanWindow,
          ),
          IgnorePointer(
            child: CustomPaint(
              size: Size.infinite,
              painter: _DimOutsidePainter(scanWindow),
            ),
          ),
          Positioned(
            left: scanWindow.left,
            top: scanWindow.top,
            width: scanWindow.width,
            height: scanWindow.height,
            child: const IgnorePointer(
              child: CustomPaint(
                size: Size.infinite,
                painter: _CornerRainbowRoundedPainter(),
              ),
            ),
          ),
          if (_isProcessing) // API 호출 중 로딩 인디케이터 표시
            Container(
              color: Colors.black,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      '출석 정보를 서버로 전송 중입니다...',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ... (이하 _DimOutsidePainter, _CornerRainbowRoundedPainter 클래스는 기존과 동일하게 유지) ...
class _DimOutsidePainter extends CustomPainter {
  const _DimOutsidePainter(this.window);
  final Rect window;

  @override
  void paint(Canvas canvas, Size size) {
    final screen = Offset.zero & size;
    final clip = RRect.fromRectAndRadius(window, const Radius.circular(28));
    final bg = Paint()..color = const Color(0x66000000); // 40% 검정
    final all = Path()..addRect(screen);
    final hole = Path()..addRRect(clip);
    canvas.drawPath(Path.combine(PathOperation.difference, all, hole), bg);
  }

  @override
  bool shouldRepaint(covariant _DimOutsidePainter old) => old.window != window;
}

class _CornerRainbowRoundedPainter extends CustomPainter {
  const _CornerRainbowRoundedPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 18.0;
    final rect = Offset.zero & size;
    final l = rect.left, t = rect.top, r = rect.right, b = rect.bottom;
    final w = rect.width, h = rect.height;
    final segX = w / 3;
    final segY = h / 3;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round     // 라운드 끝
      ..strokeJoin = StrokeJoin.round
      ..shader = const SweepGradient(
        colors: [
          Color(0xFF7C4DFF), // 보라
          Color(0xFF2196F3), // 파랑
          Color(0xFF00E676), // 연두
          Color(0xFFFFEB3B), // 노랑
          Color(0xFFFF5722), // 주황
          Color(0xFFFF0080), // 핑크
          Color(0xFF7C4DFF), // 보라(연결)
        ],
      ).createShader(rect);

    final path = Path();
    path.moveTo(l, t);
    path.lineTo(l + segX, t);   // 위쪽 왼쪽 구간
    path.moveTo(l, t);
    path.lineTo(l, t + segY);   // 왼쪽 위쪽 구간

    // ┐ 우상단
    path.moveTo(r - segX, t);   // 위쪽 오른쪽 구간
    path.lineTo(r, t);
    path.moveTo(r, t);
    path.lineTo(r, t + segY);   // 오른쪽 위쪽 구간

    // ┘ 우하단
    path.moveTo(r, b - segY);   // 오른쪽 아래쪽 구간
    path.lineTo(r, b);
    path.moveTo(r - segX, b);   // 아래쪽 오른쪽 구간
    path.lineTo(r, b);

    // └ 좌하단
    path.moveTo(l, b - segY);   // 왼쪽 아래쪽 구간
    path.lineTo(l, b);
    path.moveTo(l, b);          // 아래쪽 왼쪽 구간
    path.lineTo(l + segX, b);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
