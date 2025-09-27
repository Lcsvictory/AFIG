import 'package:flutter/material.dart';
import 'home_tab.dart'; // 메인화면 분리

void main() {
  runApp(const InhatcAttendanceApp());
}

class InhatcAttendanceApp extends StatelessWidget {
  const InhatcAttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ALL for 인공',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0)),
        useMaterial3: true,
        textTheme: const TextTheme(
          headlineLarge: TextStyle(fontWeight: FontWeight.w700),
          titleLarge: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      debugShowCheckedModeBanner: false,
      initialRoute: '/login',
      routes: {
        '/login': (_) => const LoginScreen(),
        '/home': (_) => const HomeScreen(),
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _idController = TextEditingController();
  final _pwdController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscure = true;

  @override
  void dispose() {
    _idController.dispose();
    _pwdController.dispose();
    super.dispose();
  }

  void _onLogin() {
    // 프론트엔드 시연용: 검증 없이 바로 홈으로 이동
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pushReplacementNamed('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.of(context).size.width > 480 ? 48.0 : 24.0;

    return Scaffold(
      body: Stack(
        children: [
          // 올포인공 + 로고 + 회색선 + 학교명 (상단 고정)
          Positioned(
            left: 30,
            right: 0,
            top: 190, // 원하는 위치로 조정
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _LogoAndTitleSection(),
                ),
              ),
            ),
          ),
          // 로그인 카드 (아래쪽에 분리)
          Positioned(
            left: 0,
            right: 0,
            top: 350,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 350, // 기존 420 → 320, 가로폭을 더 좁게
                ),
                child: Padding(
                  padding: EdgeInsets.all(padding),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _idController,
                          decoration: const InputDecoration(
                            labelText: '아이디',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => (v == null || v.isEmpty) ? '아이디를 입력하세요' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _pwdController,
                          obscureText: _obscure,
                          decoration: InputDecoration(
                            labelText: '비밀번호',
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => _obscure = !_obscure),
                            ),
                          ),
                          validator: (v) => (v == null || v.isEmpty) ? '비밀번호를 입력하세요' : null,
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () {},
                            child: const Text('비밀번호 재설정'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 48,
                          child: FilledButton(
                            onPressed: _onLogin,
                            child: const Text('로그인'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// 메인화면(HomeScreen)에서 HomeTab만 외부 파일에서 사용
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomeTab(), // 외부 파일에서 import
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 64,
        titleSpacing: 0,
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(width: 12),
            ClipOval(
              child: Image.asset(
                'assets/inha_logo.png',
                width: 36,
                height: 36,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 36,
                  height: 36,
                  color: Colors.grey.shade200,
                  child: const Icon(Icons.school, size: 22, color: Colors.grey),
                ),
              ),
            ),
            const SizedBox(width: 12),
            RichText(
              text: const TextSpan(
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.black,
                  letterSpacing: 0,
                ),
                children: [
                  TextSpan(text: 'ALL for '),
                  TextSpan(
                    text: '인공',
                    style: TextStyle(color: Color(0xFF1565C0)),
                  ),
                ],
              ),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.search, color: Colors.black87, size: 26),
              onPressed: () {},
              splashRadius: 22,
            ),
            IconButton(
              icon: const Icon(Icons.person_outline, color: Colors.black87, size: 26),
              onPressed: () {},
              splashRadius: 22,
            ),
            const SizedBox(width: 6),
          ],
        ),
        centerTitle: false,
      ),
      body: pages[0],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: 0,
        selectedItemColor: Colors.black,
        unselectedItemColor: Colors.black,
        backgroundColor: const Color(0xFFF3F4F6),
        showSelectedLabels: true,
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: '홈',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.grid_on_outlined),
            label: '시간표',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.edit_note_outlined),
            label: '게시판',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble_outline),
            label: '채팅',
          ),
        ],
        onTap: (idx) {
          // TODO: 페이지 이동 구현
        },
      ),
    );
  }
}

class _AllForInGongText extends StatelessWidget {
  const _AllForInGongText();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, bottom: 0), // bottom: 0 → 2, 회색선에 더 밀착
      child: Text.rich(
        TextSpan(
          text: 'ALL for ',
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: Colors.black,
          ),
          children: [
            TextSpan(
              text: '인공',
              style: TextStyle(
                color: Color(0xFF1565C0),
              ),
            ),
          ],
        ),
        textAlign: TextAlign.left,
      ),
    );
  }
}

class _GrayDivider extends StatelessWidget {
  const _GrayDivider();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.74, // 0.67 → 0.72, 오른쪽으로 살짝 더 길게
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 2),
          height: 1,
          color: Color(0xFFBDBDBD),
        ),
      ),
    );
  }
}

class _InhaCollegeText extends StatelessWidget {
  const _InhaCollegeText();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2), // top: 6 → 2, 회색선에 더 밀착
      child: Text(
        'Inha Technical College',
        textAlign: TextAlign.left,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 17,
        ),
      ),
    );
  }
}

class _LogoAndTitleSection extends StatelessWidget {
  const _LogoAndTitleSection();

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: const Offset(0, -50),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Transform.translate(
            offset: const Offset(8, 10),
            child: ClipOval(
              child: Image.asset(
                'assets/inha_logo.png',
                width: 80,
                height: 80,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => FlutterLogo(size: 48),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SizedBox(height: 8),
                _AllForInGongText(),
                _GrayDivider(),
                _InhaCollegeText(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}