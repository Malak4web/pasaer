import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/content_models.dart';
import '../../core/network/api_client.dart';
import '../../core/notifications/push_notification_service.dart';

class AuthState {
  final ReaderProfile? reader;
  final bool loading;
  final String? error;

  const AuthState({this.reader, this.loading = false, this.error});

  bool get isLoggedIn => reader != null;
}

class AuthController extends StateNotifier<AuthState> {
  final ApiClient _api;

  AuthController(this._api) : super(const AuthState()) {
    restoreSession();
  }

  Future<void> restoreSession() async {
    final token = await _api.tokenStorage.read();
    if (token == null || token.isEmpty) return;
    state = const AuthState(loading: true);
    try {
      final data = await _api.get('/reader/me') as Map<String, dynamic>;
      final r = data['reader'] is Map<String, dynamic>
          ? ReaderProfile.fromJson(data['reader'] as Map<String, dynamic>)
          : ReaderProfile.fromJson(data);
      state = AuthState(reader: r);
      await PushNotificationService.instance.registerTokenWithBackend(_api);
    } catch (_) {
      await _api.tokenStorage.clear();
      state = const AuthState();
    }
  }

  Future<bool> login({required String phone, required String password}) async {
    state = const AuthState(loading: true);
    try {
      final data = await _api.post('/reader/login', data: {
        'phone': phone,
        'password': password,
      }) as Map<String, dynamic>;
      final token = (data['token'] ?? '').toString();
      if (token.isNotEmpty) await _api.tokenStorage.write(token);
      final r = ReaderProfile.fromJson(data['reader'] as Map<String, dynamic>);
      state = AuthState(reader: r);
      await PushNotificationService.instance.registerTokenWithBackend(_api);
      return true;
    } catch (e) {
      state = AuthState(error: e.toString());
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String phone,
    required String password,
    String city = '',
  }) async {
    state = const AuthState(loading: true);
    try {
      final data = await _api.post('/reader/register', data: {
        'name': name,
        'phone': phone,
        'password': password,
        'city': city,
      }) as Map<String, dynamic>;
      final token = (data['token'] ?? '').toString();
      if (token.isNotEmpty) await _api.tokenStorage.write(token);
      final r = ReaderProfile.fromJson(data['reader'] as Map<String, dynamic>);
      state = AuthState(reader: r);
      await PushNotificationService.instance.registerTokenWithBackend(_api);
      return true;
    } catch (e) {
      state = AuthState(error: e.toString());
      return false;
    }
  }

  Future<void> updateProfile({
    required String name,
    required String city,
    required String bio,
    required int dailyQuranGoal,
  }) async {
    final data = await _api.put('/reader/profile', data: {
      'name': name,
      'city': city,
      'bio': bio,
      'daily_quran_goal': dailyQuranGoal,
    }) as Map<String, dynamic>;
    final r = ReaderProfile.fromJson(data['reader'] as Map<String, dynamic>);
    state = AuthState(reader: r);
  }

  Future<void> logout() async {
    try {
      await _api.post('/reader/logout');
    } catch (_) {}
    await _api.tokenStorage.clear();
    state = const AuthState();
  }

  /// حذف حساب القارئ نهائيًا (شرط متجر Google Play)
  Future<void> deleteAccount() async {
    await _api.delete('/reader/account');
    await _api.tokenStorage.clear();
    state = const AuthState();
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) {
  return AuthController(ref.watch(apiClientProvider));
});
