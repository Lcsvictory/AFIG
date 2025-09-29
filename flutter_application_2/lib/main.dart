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
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final height = media.size.height;
    final basePadding = width > 480 ? 48.0 : 24.0;

    const designHeight = 860.0;
    const designWidth  = 412.0;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final safeTop = media.padding.top;
          final viewInsets = media.viewInsets.bottom;
          final usableHeight = constraints.maxHeight - safeTop - viewInsets;

          final scaleH = (usableHeight / designHeight).clamp(0.78, 1.20);
          final rawTopSpacing = (155.0 * scaleH).clamp(70.0, 190.0);
          final rawGapSpacing = (68.0 * scaleH).clamp(40.0, 120.0);

          var topSpacing = (rawTopSpacing - 14).clamp(50.0, 170.0);
          var gapSpacing = rawGapSpacing;

          // 비율 기반 이동: 로고 블록만 위로 (topSpacing 일부를 shift로 전환)
          final shift = topSpacing * 0.30; // 30%만 위로 (필요시 0.2~0.4로 조정)
          topSpacing -= shift;
          gapSpacing += shift;

          // 위쪽으로 약간 올리기 (비율 기반 줄임)
          // final topSpacing = (rawTopSpacing - 14).clamp(50.0, 170.0);
          // 로고/텍스트 블록 오른쪽 살짝 이동 (폭 비율 기반)
          final horizontalShift = (width * 0.02).clamp(6.0, 18.0);

          final logoSection = ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
             padding: EdgeInsets.only(left: horizontalShift),
              child: _LogoAndTitleSection(
                scale: ((width / designWidth).clamp(0.85, 1.15) *
                        (height / designHeight).clamp(0.85, 1.10))
                    .clamp(0.85, 1.15),
              ),
            ),
          );

          final formCard = ConstrainedBox(
           constraints: const BoxConstraints(maxWidth: 320), // 조금 더 좁게
            child: Padding(
             padding: EdgeInsets.symmetric(
               horizontal: (basePadding * 0.8).clamp(16.0, 32.0),
               vertical: basePadding,
             ),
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
          );

          // 넓은 화면(태블릿/가로) – 좌우 배치
          if (constraints.maxWidth >= 820) {
            final sideGap = (constraints.maxWidth * 0.06).clamp(60.0, 160.0);
            return Padding(
              padding: EdgeInsets.only(
                top: (usableHeight * 0.10).clamp(40.0, 140.0) + safeTop - 10, // 살짝 위로
                bottom: viewInsets,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: EdgeInsets.only(right: sideGap / 2, left: horizontalShift),
                        child: logoSection,
                      ),
                    ),
                  ),
                  SizedBox(width: sideGap),
                  Flexible(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: formCard,
                    ),
                  ),
                ],
              ),
            );
          }

          // 일반(모바일 세로) – 세로 스크롤 방식
          return SingleChildScrollView(
            padding: EdgeInsets.only(
              top: safeTop,
              bottom: 24 + viewInsets,
            ),
            child: Column(
              children: [
                SizedBox(height: topSpacing),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: basePadding),
                  child: logoSection,
                ),
                SizedBox(height: gapSpacing),
                Center(child: formCard),
              ],
            ),
          );
        },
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
        title: Padding(
          padding: const EdgeInsets.only(left: 32), // ← 오른쪽으로 이동
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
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
              const SizedBox(width: 8),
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
          // 페이지 이동 구현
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

// (Removed unused _GrayDivider widget – it was never referenced)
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
  const _LogoAndTitleSection({this.scale = 1.0});
  final double scale;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final logoSize = (80.0 * scale).clamp(80.0, 90.0);
    final gap = (width * 0).clamp(10.0, 22.0);
    final dividerWidthFactor =
        width < 360 ? 0.83 : width < 420 ? 0.85 : width < 480 ? 0.87 : 0.89;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
       Padding( // 로고만 살짝 오른쪽 이동
         padding: const EdgeInsets.only(left: 8),
         child: ClipOval(
           child: Image.asset(
             'assets/inha_logo.png',
             width: logoSize,
             height: logoSize,
             fit: BoxFit.cover,
             errorBuilder: (_, __, ___) => FlutterLogo(size: logoSize * 0.6),
           ),
         ),
       ),
        SizedBox(width: gap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _AllForInGongText(),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: dividerWidthFactor,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    height: 1,
                    color: const Color(0xFFBDBDBD),
                  ),
                ),
              ),
              const _InhaCollegeText(),
            ],
          ),
        ),
      ],
    );
  }
}