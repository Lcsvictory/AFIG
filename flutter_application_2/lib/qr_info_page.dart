// lib/qr_info_page.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'qr_scan_page.dart';

class QrInfoPage extends StatelessWidget {
  const QrInfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 상단 뒤로가기만 있는 심플 AppBar
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 현재 시간
            const SizedBox(height: 8),
            const Center(child: _ClockText()),
            const SizedBox(height: 24),

            // 회색 강의정보 카드
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFEFEFEF),
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 왼쪽
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('강의정보',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            )),
                        SizedBox(height: 12),
                        Text('홍길동', style: TextStyle(fontSize: 18)),
                        SizedBox(height: 10),
                        Text('S/W 프로젝트',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            )),
                        SizedBox(height: 10),
                        Text('13:35 ~ 17:15',
                            style:
                                TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  // 오른쪽 (샘플 텍스트)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('율곡이이', // 스샷 텍스트 그대로 보존
                            style: TextStyle(
                              color: Colors.black54,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            )),
                        SizedBox(height: 6),
                        Text('시스템 분석 설계',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            )),
                        SizedBox(height: 6),
                        Text('18:15 ~ 20:45',
                            style: TextStyle(
                              color: Colors.black54,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            )),
                        SizedBox(height: 12),
                        Text('교수명', style: TextStyle(color: Colors.black54)),
                        SizedBox(height: 6),
                        Text('과목명',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            )),
                        SizedBox(height: 6),
                        Text('강의시간', style: TextStyle(color: Colors.black54)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const Spacer(),

            // QR 출석 버튼
            SizedBox(
              height: 60,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0A4EB7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const QrScanPage()),
                  );
                },
                child: const Text('QR 출석'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 상단 시계(매초 갱신)
class _ClockText extends StatefulWidget {
  const _ClockText();

  @override
  State<_ClockText> createState() => _ClockTextState();
}

class _ClockTextState extends State<_ClockText> {
  late Timer _timer;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _formatKoreanTime(DateTime dt) {
    final isPM = dt.hour >= 12;
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '${isPM ? '오후' : '오전'} $h:$m:$s';
    // 스샷처럼 '오후 01:36:39' 형태
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      _formatKoreanTime(_now),
      style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800),
    );
  }
}
