import 'package:flutter/material.dart';

class MyInfoPage extends StatelessWidget {
  const MyInfoPage({super.key});

  void _logout(BuildContext context) {
    // 로그인 화면으로 이동 (네임드 라우트 등록 필요: '/login')
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('내 정보')),
      body: Stack(
        children: [
          // 추후 사용자 정보 위젯 배치 가능
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: FilledButton(
                onPressed: () => _logout(context),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                  backgroundColor: const Color(0xFF0A4EB7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('로그아웃'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
