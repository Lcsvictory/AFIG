import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class QrScanPage extends StatefulWidget {
  const QrScanPage({super.key});

  @override
  State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back, // ✅ 기본 후면 카메라
  );

  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) async {
    if (_handled || capture.barcodes.isEmpty) return;

    final String? value = capture.barcodes.first.rawValue;
    if (value == null || value.isEmpty) return;

    _handled = true;
    await HapticFeedback.mediumImpact();
    if (!mounted) return;
    Navigator.of(context).pop(value); // 스캔 결과 반환
  }

  /// 가운데 정사각형 스캔 영역 (조금 위로 올림)
  Rect _calcScanWindow(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final side = (size.width * 0.72).clamp(220.0, 340.0).toDouble();
    final left = (size.width - side) / 2;
    final shiftUp = size.height * 0.05; // 위로 살짝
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
        title: const Text('QR 출석 스캔'),
        centerTitle: true,
        leading: const BackButton(),
        // ✅ actions 비움: 플래시/카메라 전환 버튼 제거
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 카메라 프리뷰 (가득 채움) + 스캔 영역 제한
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            fit: BoxFit.cover,
            scanWindow: scanWindow,
          ),

          // 스캔 영역 외부 어둡게
          IgnorePointer(
            child: CustomPaint(
              size: Size.infinite,
              painter: _DimOutsidePainter(scanWindow),
            ),
          ),

          // 코너 프레임을 scanWindow 좌표에 정확히 배치
          Positioned(
            left: scanWindow.left,
            top: scanWindow.top,
            width: scanWindow.width,
            height: scanWindow.height,
            child: const IgnorePointer(
              child: CustomPaint(
                size: Size.infinite,
                painter: _CornerRainbowRoundedPainter(), // 무지개 + 라운드 끝
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 스캔 영역 외부를 반투명하게 어둡게 처리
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

/// 무지개 코너 프레임 (scanWindow와 완전 겹침, 라운드 끝, 중앙 1/3 비움)
class _CornerRainbowRoundedPainter extends CustomPainter {
  const _CornerRainbowRoundedPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 18.0;

    // ✅ scanWindow와 완전히 동일한 박스(= Positioned로 이미 맞춰짐)
    final rect = Offset.zero & size;

    final l = rect.left,  t = rect.top,    r = rect.right, b = rect.bottom;
    final w = rect.width, h = rect.height;

    // 각 변 중앙 1/3 비우기 → 코너 쪽 남기는 길이 = 변의 1/3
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

    // ┌ 좌상단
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
