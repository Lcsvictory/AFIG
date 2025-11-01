import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'models/timetable_models.dart';
import 'utils/storage.dart';

class GraduationCalcPage extends StatefulWidget {
  const GraduationCalcPage({super.key});

  @override
  State<GraduationCalcPage> createState() => _GraduationCalcPageState();
}

class _GraduationCalcPageState extends State<GraduationCalcPage> {
  final String _baseUrl = 'http://lcsvictory.cloud:5250';
  GradeData? _gradeData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadGrades();
  }

  Future<void> _loadGrades() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final response = await http.get(
        Uri.parse('$_baseUrl/student/grades'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final gradeData = GradeData.fromJson(data);

        if (mounted) {
          setState(() {
            _gradeData = gradeData;
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      print('성적 로드 에러: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 700, maxWidth: 500),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 헤더 (X 버튼만)
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
                padding: const EdgeInsets.all(8),
              ),
            ),
            // 내용
            _isLoading
                ? const Expanded(child: Center(child: CircularProgressIndicator()))
                : _buildContent(),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_gradeData == null) {
      return const Expanded(
        child: Center(child: Text('성적 정보를 불러올 수 없습니다')),
      );
    }

    return Expanded(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ..._gradeData!.semesters.map((semester) {
                    return _buildSemesterCard(semester);
                  }),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          _buildSummary(),
        ],
      ),
    );
  }

  Widget _buildSemesterCard(SemesterGrade semester) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 학기 제목 (큰 글씨)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '${semester.year}년 ${semester.semester}',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          // 표 헤더
          Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade300),
              ),
            ),
            child: Row(
              children: [
                _buildTableHeader('이수구분', flex: 2),
                _buildTableHeader('과목명', flex: 3),
                _buildTableHeader('학점', flex: 1),
                _buildTableHeader('성적', flex: 1),
              ],
            ),
          ),
          // 과목 리스트
          ...semester.courses.map((course) {
            return Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colors.grey.shade200),
                ),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  _buildTableCell(
                    course.isElective ? '교양' : '전공',
                    flex: 2,
                  ),
                  _buildTableCell(course.subjectName, flex: 3),
                  _buildTableCell('${course.credits}', flex: 1),
                  _buildTableCell(course.grade, flex: 1, isBold: true),
                ],
              ),
            );
          }),
          // 학기 요약
          const SizedBox(height: 12),
          Text(
            '신청 : ${semester.totalCredits.toStringAsFixed(1)}  '
            '이수 : ${semester.completedCredits.toStringAsFixed(1)}  '
            '백분율 : ${semester.percentage.toStringAsFixed(2)}/100  '
            '평균 : ${semester.gpa.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader(String text, {required int flex}) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
      ),
    );
  }

  Widget _buildTableCell(
    String text, {
    required int flex,
    bool isBold = false,
  }) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildSummary() {
    final summary = _gradeData!.summary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          // 첫 번째 줄: 취득학점/신청학점, 총 평균
          Text(
            '취득학점/신청학점 : ${_gradeData!.totalEarnedCredits.toStringAsFixed(1)}/${_gradeData!.totalAppliedCredits.toStringAsFixed(1)}    ',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          // 두 번째 줄: 백분율
          Text(
            '백분율 : ${_gradeData!.totalPercentage.toStringAsFixed(2)}/100   '
                '총 평균 : ${summary.overallGPA.toStringAsFixed(2)}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
