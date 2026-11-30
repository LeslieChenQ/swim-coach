import 'package:flutter/material.dart';
import 'api_client.dart';

class AuthController extends ChangeNotifier {
  static final AuthController instance = AuthController._();
  AuthController._();

  bool initialized = false;
  bool loading = false;
  ThemeMode themeMode = ThemeMode.system;
  Map<String, dynamic>? user;
  String activeRole = 'PARENT';
  String? selectedStudentId;
  int unreadCount = 0;

  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    notifyListeners();
  }

  bool get isLoggedIn => user != null;

  List<String> get roles {
    final raw = user?['roles'];
    if (raw is List) return raw.map((e) => e.toString()).toList();
    return ['PARENT'];
  }

  List<Map<String, dynamic>> get students {
    final raw = user?['students'];
    if (raw is List) {
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  Map<String, dynamic>? get currentStudent {
    final list = students;
    if (list.isEmpty) return null;
    return list.firstWhere(
      (s) => s['id'] == selectedStudentId,
      orElse: () => list.first,
    );
  }

  Future<void> bootstrap() async {
    await ApiClient.instance.init();
    if (ApiClient.instance.token != null) {
      try {
        await refreshProfile();
      } catch (_) {
        await ApiClient.instance.setToken(null);
      }
    }
    initialized = true;
    notifyListeners();
  }

  String _pickDefaultRole(List<dynamic> rawRoles) {
    final list = rawRoles.map((e) => e.toString()).toList();
    if (list.contains('MANAGER')) return 'MANAGER';
    if (list.contains('COACH')) return 'COACH';
    return 'PARENT';
  }

  Future<int> loginWithPassword(String phone, String password) async {
    loading = true;
    notifyListeners();
    try {
      final res = await ApiClient.instance.dio.post(
        '/auth/login/password',
        data: {'phone': phone, 'password': password},
      );
      final data = Map<String, dynamic>.from(res.data as Map);
      await _applyLoginPayload(data);
      return (data['autoClaimedCount'] as num?)?.toInt() ?? 0;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<int> loginWithSms(String phone, String code, {String? name}) async {
    loading = true;
    notifyListeners();
    try {
      final res = await ApiClient.instance.dio.post(
        '/auth/login/sms',
        data: {'phone': phone, 'code': code, if (name != null) 'name': name},
      );
      final data = Map<String, dynamic>.from(res.data as Map);
      await _applyLoginPayload(data);
      return (data['autoClaimedCount'] as num?)?.toInt() ?? 0;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> _applyLoginPayload(Map<String, dynamic> data) async {
    final token = data['accessToken']?.toString();
    final u = Map<String, dynamic>.from(data['user'] as Map);
    await ApiClient.instance.setToken(token);
    user = u;
    activeRole = _pickDefaultRole(u['roles'] as List? ?? ['PARENT']);
    final stuList = (u['students'] as List?) ?? [];
    selectedStudentId = stuList.isNotEmpty ? stuList.first['id']?.toString() : null;
    notifyListeners();
    await refreshUnreadCount();
  }

  Future<void> refreshProfile() async {
    final res = await ApiClient.instance.dio.get('/auth/me');
    final data = Map<String, dynamic>.from(res.data as Map);
    final u = Map<String, dynamic>.from(data['user'] as Map);
    final rList = (u['roles'] as List?)?.map((e) => e.toString()).toList() ?? ['PARENT'];
    if (!rList.contains(activeRole)) {
      activeRole = _pickDefaultRole(rList);
    }
    final stuList = (u['students'] as List?) ?? [];
    if (!stuList.any((s) => s['id'] == selectedStudentId)) {
      selectedStudentId = stuList.isNotEmpty ? stuList.first['id']?.toString() : null;
    }
    user = u;
    notifyListeners();
    await refreshUnreadCount();
  }

  Future<void> refreshUnreadCount() async {
    if (!isLoggedIn) return;
    try {
      final res = await ApiClient.instance.dio.get('/notifications');
      unreadCount = (res.data['unreadCount'] as num?)?.toInt() ?? 0;
      notifyListeners();
    } catch (_) {}
  }

  void switchRole(String role) {
    if (roles.contains(role)) {
      activeRole = role;
      notifyListeners();
    }
  }

  void selectStudent(String studentId) {
    selectedStudentId = studentId;
    notifyListeners();
  }

  Future<void> logout() async {
    await ApiClient.instance.setToken(null);
    user = null;
    unreadCount = 0;
    notifyListeners();
  }
}
