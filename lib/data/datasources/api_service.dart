import 'dart:convert';
import 'dart:developer';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'dart:io';

class ApiService {
  static const String defaultBaseUrl = 'https://be-vms.app.bio-experience.com';
  static const String prefBaseUrlKey = 'custom_base_url';

  static const String xUseToken =
      'b02d992e7a03606f90be1114717178b4904a00e35594c499cb1876d59ccff275';
  static const String xPlatformId = 'mobileapp';
  static const String xUserAgent = 'mobile_vms';
  static const String xEmployeeRole = 'DLAF';

  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  late final Dio _dio;

  ApiService._internal() {
    String initialBaseUrl = defaultBaseUrl;
    try {
      if (Hive.isBoxOpen('authBox')) {
        final saved = Hive.box('authBox').get(prefBaseUrlKey);
        if (saved != null && saved is String && saved.trim().isNotEmpty) {
          initialBaseUrl = saved.trim();
        }
      }
    } catch (_) {}

    _dio = Dio(
      BaseOptions(
        baseUrl: initialBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'X-Use-Token': xUseToken,
          'X-Platform-Id': xPlatformId,
          'X-UserAgent': xUserAgent,
        },
      ),
    );
  }

  String get baseUrl => _dio.options.baseUrl;

  void updateBaseUrl(String newUrl) {
    String formattedUrl = newUrl.trim();
    if (!formattedUrl.startsWith('http://') && !formattedUrl.startsWith('https://')) {
      formattedUrl = 'https://$formattedUrl';
    }
    if (formattedUrl.endsWith('/')) {
      formattedUrl = formattedUrl.substring(0, formattedUrl.length - 1);
    }
    _dio.options.baseUrl = formattedUrl;
    debugPrint('[ApiService] Base URL permanently updated to: ${_dio.options.baseUrl}');
  }

  static Future<void> initBaseUrl() async {
    try {
      // 1. Try Hive first
      if (Hive.isBoxOpen('authBox')) {
        final hiveUrl = Hive.box('authBox').get(prefBaseUrlKey);
        if (hiveUrl != null && hiveUrl is String && hiveUrl.trim().isNotEmpty) {
          _instance.updateBaseUrl(hiveUrl);
          return;
        }
      }

      // 2. Try SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString(prefBaseUrlKey);
      if (savedUrl != null && savedUrl.trim().isNotEmpty) {
        _instance.updateBaseUrl(savedUrl);
        if (Hive.isBoxOpen('authBox')) {
          await Hive.box('authBox').put(prefBaseUrlKey, savedUrl);
        }
      }
    } catch (e) {
      debugPrint('[ApiService] Error initializing base URL: $e');
    }
  }

  static Future<void> saveBaseUrl(String newUrl) async {
    try {
      String formattedUrl = newUrl.trim();
      if (!formattedUrl.startsWith('http://') && !formattedUrl.startsWith('https://')) {
        formattedUrl = 'https://$formattedUrl';
      }
      if (formattedUrl.endsWith('/')) {
        formattedUrl = formattedUrl.substring(0, formattedUrl.length - 1);
      }

      // Save to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefBaseUrlKey, formattedUrl);

      // Also save to Hive for instant sync loading
      if (Hive.isBoxOpen('authBox')) {
        await Hive.box('authBox').put(prefBaseUrlKey, formattedUrl);
      }

      // Update in-memory singleton instance
      _instance.updateBaseUrl(formattedUrl);
    } catch (e) {
      debugPrint('[ApiService] Error saving base URL: $e');
    }
  }

  static Future<void> resetBaseUrl() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(prefBaseUrlKey);

      if (Hive.isBoxOpen('authBox')) {
        await Hive.box('authBox').delete(prefBaseUrlKey);
      }

      _instance.updateBaseUrl(defaultBaseUrl);
    } catch (e) {
      debugPrint('[ApiService] Error resetting base URL: $e');
    }
  }

  static Future<({bool isSuccess, String message, int? statusCode})> testConnection(String url) async {
    try {
      String formattedUrl = url.trim();
      if (!formattedUrl.startsWith('http://') && !formattedUrl.startsWith('https://')) {
        formattedUrl = 'https://$formattedUrl';
      }
      if (formattedUrl.endsWith('/')) {
        formattedUrl = formattedUrl.substring(0, formattedUrl.length - 1);
      }

      final testDio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
          headers: {
            'Accept': 'application/json',
            'X-Use-Token': xUseToken,
            'X-Platform-Id': xPlatformId,
            'X-UserAgent': xUserAgent,
          },
        ),
      );

      final response = await testDio.get(
        formattedUrl,
        options: Options(
          validateStatus: (status) => true,
        ),
      );

      return (
        isSuccess: true,
        message: 'Server connected & responding (HTTP ${response.statusCode})',
        statusCode: response.statusCode,
      );
    } on DioException catch (e) {
      if (e.response != null) {
        return (
          isSuccess: true,
          message: 'Server reachable (HTTP ${e.response?.statusCode})',
          statusCode: e.response?.statusCode,
        );
      }
      String msg = 'Failed to connect to server';
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        msg = 'Connection timeout (server did not respond)';
      } else if (e.type == DioExceptionType.connectionError) {
        msg = 'Connection refused / Host not found';
      } else {
        msg = e.message ?? 'Connection error';
      }
      return (
        isSuccess: false,
        message: msg,
        statusCode: null,
      );
    } catch (e) {
      return (
        isSuccess: false,
        message: 'Error: $e',
        statusCode: null,
      );
    }
  }

  static const String pathApi = 'api';

  /// GET /api/captcha/generate
  /// Fetch captcha ID and base64 SVG image
  Future<Response> getCaptcha() async {
    try {
      final response = await _dio.get(
        '/$pathApi/captcha/generate',
        options: Options(
          headers: {
            'Accept': 'application/json',
            'X-Use-Token': xUseToken,
            'X-Platform-Id': xPlatformId,
            'X-UserAgent': xUserAgent,
          },
        ),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getCaptcha: ${e.message}');
      if (e.response != null) {
        return e.response!;
      }
      rethrow;
    }
  }

  Future<Response> login(
    String username,
    String password, {
    String? captchaId,
    String? captchaAnswer,
  }) async {
    try {
      final Map<String, dynamic> headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-Use-Token': xUseToken,
        'X-Platform-Id': xPlatformId,
        'X-UserAgent': xUserAgent,
        'X-Employee-Role': xEmployeeRole,
      };

      if (captchaId != null &&
          captchaId.isNotEmpty &&
          captchaAnswer != null &&
          captchaAnswer.isNotEmpty) {
        headers['X-Captcha-Id'] = captchaId;
        headers['X-Captcha-Answer'] = captchaAnswer;
      }

      final response = await _dio.post(
        '/$pathApi/_Auth/RequestToken/satker',
        data: {'username': username, 'password': password},
        options: Options(headers: headers),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error: ${e.message}');
      if (e.response != null) {
        return e.response!;
      }
      rethrow;
    }
  }

  Future<Response> checkVisitorCode(String invitationCode) async {
    try {
      final response = await _dio.post(
        '/$pathApi/on-portal/VisitorRequest',
        data: {'code': invitationCode},
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error: ${e.message}');
      if (e.response != null) {
        return e.response!;
      }
      rethrow;
    }
  }

  Future<Response> submitPraForm(
    Map<String, dynamic> payload, {
    String? visitorTypeId,
    String? token,
  }) async {
    try {
      debugPrint(
        'submitPraForm payload trx_visitor_id: ${payload['trx_visitor_id']}',
      );
      log('/$pathApi/on-portal/submit/pra-form');

      final response = await _dio.post(
        '/$pathApi/on-portal/submit/pra-form',
        queryParameters: visitorTypeId != null ? {'id': visitorTypeId} : null,
        data: payload,
        options: token != null
            ? Options(headers: {'Authorization': 'Bearer $token'})
            : null,
      );
      debugPrint('response: $response');
      return response;
    } on DioException catch (e) {
      if (e.response != null) {
        return e.response!;
      }
      rethrow;
    }
  }

  /// GET /api/invitation-site/public
  /// Public endpoint — no Bearer token required.
  /// Uses invitation code as query param for visitor context.
  Future<Response> getSites(String invitationCode) async {
    try {
      final response = await _dio.get(
        '/$pathApi/invitation-site/public',
        queryParameters: {
          'token': invitationCode,
          'data-type': 'InvitationLink',
        },
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getSites: ${e.message}');
      debugPrint('Response status: ${e.response?.statusCode}');
      debugPrint('Response data: ${e.response?.data}');
      if (e.response != null) {
        return e.response!;
      }
      rethrow;
    }
  }

  Future<Response> logoutResponse(String token) async {
    try {
      final response = await _dio.get(
        '/$pathApi/_Auth/RevokeToken',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<(bool, String?)> revokeToken(String token) async {
    try {
      final response = await _dio.get(
        '/$pathApi/_Auth/RevokeToken',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      String? msg;
      bool isSuccess = false;

      if (response.data is Map) {
        msg = response.data['msg']?.toString();
        isSuccess =
            response.statusCode == 200 && response.data['status'] == 'success';
      }

      return (isSuccess, msg);
    } on DioException catch (e) {
      debugPrint('Dio Error revokeToken: ${e.message}');
      String? msg;
      if (e.response?.data is Map) {
        msg = e.response?.data['msg']?.toString();
      }
      msg ??= e.message;

      return (false, msg);
    } catch (e) {
      debugPrint('Unknown Error revokeToken: $e');
      return (false, e.toString());
    }
  }

  // Future<Response> getCMSData(String endpoint) async { ... }

  Future<Response> getProfile(String token) async {
    try {
      final response = await _dio.get(
        '/$pathApi/profile/me',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getProfile: ${e.message}');
      if (e.response != null) {
        return e.response!;
      }
      rethrow;
    }
  }

  Future<Response> updateProfile(
    String token,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.put(
        '/$pathApi/profile/me',
        data: payload,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error updateProfile: ${e.message}');
      if (e.response != null) {
        return e.response!;
      }
      rethrow;
    }
  }

  Future<Response> uploadFile(File file) async {
    try {
      String fileName = file.path.split('/').last;
      FormData formData = FormData.fromMap({
        "file_name": fileName,
        "file": await MultipartFile.fromFile(file.path, filename: fileName),
        "path": "face",
      });

      final response = await _dio.post('/cdn/upload', data: formData);
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error uploadFile: ${e.message}');
      if (e.response != null) {
        return e.response!;
      }
      rethrow;
    }
  }

  Future<String?> uploadCdnFile(
    List<int> bytes,
    String filename, {
    String path = 'face',
    bool isFace = true,
  }) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        'file_name': filename,
        'path': path,
        'is_face': isFace ? 'true' : 'false',
      });

      final response = await _dio.post('/cdn/upload', data: formData);
      final dynamic data = response.data;
      if (data is String && data.isNotEmpty) return data;
      if (data is Map) {
        final p = data['collection']?['file_url'] ??
            data['collection']?['path'] ??
            data['collection']?['file_path'] ??
            data['collection']?['url'] ??
            data['collection'] ??
            data['file_url'] ??
            data['path'] ??
            data['url'] ??
            data['file_path'] ??
            data['data']?['file_url'];
        if (p != null) return p.toString();
      }
      return null;
    } catch (e) {
      debugPrint('Dio Error uploadCdnFile: $e');
      return null;
    }
  }

  // ─── Pra Registration ────────────────────────────────────────────────────

  Future<Response> getVisitorTypes(String token) async {
    try {
      final authHeader = token.startsWith('Bearer ') ? token : 'Bearer $token';
      final response = await _dio.get(
        '/$pathApi/invitation-visitor-type',
        options: Options(headers: {'Authorization': authHeader}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getVisitorTypes: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getVisitors(String token) async {
    try {
      final response = await _dio.get(
        '/$pathApi/invitation-visitor',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getVisitors: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getEmployees(String token) async {
    try {
      final response = await _dio.get(
        '/$pathApi/invitation-visitor/employee',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getEmployees: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getHosts(String token) async {
    try {
      final response = await _dio.get(
        '/$pathApi/invitation-visitor/host',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getHosts: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getSitesWithToken(String token) async {
    try {
      final response = await _dio.get(
        '/$pathApi/invitation-site',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getSitesWithToken: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getSiteById(String token, String id) async {
    try {
      final response = await _dio.get(
        '/$pathApi/site/$id',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getSiteById: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getDropPoints(String token) async {
    try {
      final response = await _dio.get(
        '/$pathApi/invitation-site/drop-point',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getDropPoints: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// GET /api/invitation-site/parking/available
  Future<Response> getAvailableParkingSlot(
    String token, {
    required String siteId,
    required String visitorTypeId,
    required String startDate,
    required String endDate,
  }) async {
    try {
      final response = await _dio.get(
        '/$pathApi/invitation-site/parking/available',
        queryParameters: {
          'site-id': siteId,
          'visitor-type-id': visitorTypeId,
          'start-date': startDate,
          'end-date': endDate,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getAvailableParkingSlot: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getVisitorTypeById(String token, String id) async {
    try {
      final response = await _dio.get(
        '/$pathApi/visitor-type/$id',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getVisitorTypeById: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> submitPraFormOperator(
    String token,
    String visitorTypeId,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/on-portal/submit/pra-form',
        queryParameters: {'id': visitorTypeId},
        data: body,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error submitPraFormOperator: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> submitNewVisit(
    String token,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/visitor/new-visit',
        data: body,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error submitNewVisit: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> submitNewVisitGroup(
    String token,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/visitor/new-visit-group',
        data: body,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error submitNewVisitGroup: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> submitNewPraInvite(
    String token,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/visitor/new-pra-invite',
        data: body,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error submitNewPraInvite: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> submitNewPraInviteGroup(
    String token,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/visitor/new-pra-invite-group',
        data: body,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error submitNewPraInviteGroup: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getAccessPass(String token) async {
    try {
      final response = await _dio.get(
        '/$pathApi/dashboard/access-pass',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getAccessPass: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> openParkingBlocker(String token, String trxVisitorId) async {
    try {
      final response = await _dio.post(
        '/$pathApi/dashboard/parking/open-blocker',
        data: {'trx_visitor_id': trxVisitorId},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error openParkingBlocker: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getTodayActivities(
    String token, {
    required String startDate,
    required String endDate,
    int length = 1000,
  }) async {
    try {
      final response = await _dio.get(
        '/$pathApi/dashboard/today/activities',
        queryParameters: {
          'start-date': startDate,
          'end-date': endDate,
          'length': length,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getTodayActivities: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getDashboardOverview(
    String token, {
    bool? today,
    String? startDate,
    String? endDate,
    bool includeDetails = true,
    String? visitorType,
    String? search,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (today == true) {
        queryParams['today'] = true;
      }
      if (includeDetails) {
        queryParams['include-details'] = true;
      }
      if (startDate != null && startDate.isNotEmpty) {
        queryParams['start-date'] = startDate;
      }
      if (endDate != null && endDate.isNotEmpty) {
        queryParams['end-date'] = endDate;
      }
      if (visitorType != null && visitorType.isNotEmpty) {
        queryParams['visitor_type'] = visitorType;
      }
      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }

      final response = await _dio.get(
        '/$pathApi/dashboard-visitor/overview',
        queryParameters: queryParams,
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getDashboardOverview: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> exportDashboardSummary(
    String token,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/dashboard-visitor/export',
        data: body,
        options: Options(
          responseType: ResponseType.bytes,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': '*/*',
          },
        ),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error exportDashboardSummary: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getActiveVisits(String token) async {
    try {
      final response = await _dio.get(
        '/$pathApi/invitation/active-invitation',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getActiveVisits: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getOngoingInvitation(
    String token, {
    String? startDate,
    String? endDate,
    String? siteId,
    String? sitePlaceId,
  }) async {
    try {
      final queryParams = {
        if (startDate != null) 'start_date': startDate,
        if (endDate != null) 'end_date': endDate,
        if (siteId != null) 'site_id': siteId,
        if (sitePlaceId != null) 'site_place_id': sitePlaceId,
      };
      final response = await _dio.get(
        '/$pathApi/invitation/ongoing-invitation',
        queryParameters: queryParams,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getOngoingInvitation: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// GET /api/invitation/history
  Future<Response> getInvitationHistory(
    String token, {
    int draw = 1,
    int start = 0,
    int length = 100,
    String sortDir = 'desc',
    String? startDate,
    String? endDate,
  }) async {
    try {
      final queryParams = {
        'draw': draw,
        'start': start,
        'length': length,
        'sort_dir': sortDir,
        if (startDate != null) 'start-date': startDate,
        if (endDate != null) 'end-date': endDate,
      };
      final response = await _dio.get(
        '/$pathApi/invitation/history',
        queryParameters: queryParams,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getInvitationHistory: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// GET /api/visitor/transaction/dt
  /// Datatable endpoint — returns all visitor transactions (including history).
  Future<Response> getVisitorDt(
    String token, {
    int draw = 1,
    int start = 0,
    int length = 50,
    String search = '',
    String sortDir = 'desc',
  }) async {
    try {
      final response = await _dio.get(
        '/$pathApi/visitor/transaction/dt',
        queryParameters: {
          'draw': draw,
          'start': start,
          'length': length,
          'sort_dir': sortDir,
          'search[value]': search,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getVisitorDt: ${e.message}');
      debugPrint('Dio Error getVisitorDt response: ${e.response?.data}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// GET /api/visitor-provider
  Future<Response> getVisitorProviders(String token) async {
    try {
      final response = await _dio.get(
        '/$pathApi/visitor-provider',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getVisitorProviders: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// POST /api/visitor/quick/new-visit
  Future<Response> createQuickAccessVisit(
    String token,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/visitor/quick/new-visit',
        data: body,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error createQuickAccessVisit: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// GET /api/visitor/{id}
  /// Get full detail of a single visitor transaction by its row ID.
  Future<Response> getVisitorDetail(String token, String id) async {
    try {
      final response = await _dio.get(
        '/$pathApi/visitor/$id',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      // 404 is expected when the ID is a group transaction ID — suppress noisy log
      if (e.response?.statusCode != 404) {
        debugPrint('Dio Error getVisitorDetail: ${e.message}');
      }
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  // ─── Share Link ──────────────────────────────────────────────────────────

  Future<Response> getShareLinkDt(
    String token, {
    int start = 0,
    int length = 10,
    String? sortDir,
  }) async {
    try {
      final response = await _dio.get(
        '/$pathApi/visitor-share-link/dt',
        queryParameters: {
          'start': start,
          'length': length,
          'draw': 1,
          if (sortDir != null) 'sort_dir': sortDir,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getShareLinkDt: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> createShareLink(
    String token,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/visitor-share-link/new',
        data: body,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error createShareLink: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> createShareLinkAndEmail(
    String token,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/visitor-share-link/new',
        data: body,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error createShareLinkAndEmail: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> sendEmailForExistingShareLink(
    String token,
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/visitor-share-link/send-email/$id',
        data: body,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error sendEmailForExistingShareLink: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> deleteShareLink(String token, String id) async {
    try {
      final response = await _dio.delete(
        '/$pathApi/visitor-share-link/$id',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error deleteShareLink: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> getApprovalTickets(
    String token, {
    int draw = 1,
    int start = 0,
    int length = 9999,
    String sortColumn = 'name',
    String sortDir = 'desc',
    String entityType = 'Invitation',
  }) async {
    try {
      final response = await _dio.get(
        '/$pathApi/approval-ticket/with-actors/dt',
        queryParameters: {
          'draw': draw,
          'start': start,
          'length': length,
          'sort_column': sortColumn,
          'sort_dir': sortDir,
          'search[value]': '',
          'search[regex]': 'true',
          'entity-type': entityType,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getApprovalTickets: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> approveTicket(
    String token,
    String approvalTicketId,
    String actorId,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/approval-ticket/$approvalTicketId/approve',
        data: '"$actorId"',
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error approveTicket: ${e.message}');
      debugPrint('Dio Error approveTicket response data: ${e.response?.data}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  Future<Response> rejectTicket(
    String token,
    String approvalTicketId,
    String actorId,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/approval-ticket/$approvalTicketId/reject',
        data: '"$actorId"',
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error rejectTicket: ${e.message}');
      debugPrint('Dio Error rejectTicket response data: ${e.response?.data}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// GET /api/visitor/transaction/{transactionVisitorId}/visitors
  Future<Response> getTransactionVisitors(
    String token,
    String transactionVisitorId,
  ) async {
    try {
      final response = await _dio.get(
        '/$pathApi/visitor/transaction/$transactionVisitorId/visitors',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getTransactionVisitors: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// POST /api/approval-ticket/{approvalTicketId}/approve-meetinghost
  Future<Response> approveMeetingHost(
    String token,
    String approvalTicketId,
    List<String> listTrxVisitorId,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/approval-ticket/$approvalTicketId/approve-meetinghost',
        data: {'list_trx_visitor_id': listTrxVisitorId},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error approveMeetingHost: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// GET /api/approval-ticket/entity/{entityId}/history
  Future<Response> getApprovalTicketHistory(
    String token,
    String entityId,
  ) async {
    try {
      final response = await _dio.get(
        '/$pathApi/approval-ticket/entity/$entityId/history',
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        ),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getApprovalTicketHistory: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// POST /api/profile/password
  Future<Response> changePassword(
    String token,
    String oldPassword,
    String newPassword,
    String conPassword,
  ) async {
    try {
      final payload = {
        'old_password': oldPassword,
        'new_password': newPassword,
        'con_password': conPassword,
      };
      debugPrint('changePassword payload: $payload');
      debugPrint('jsonEncode(payload): ${jsonEncode(payload)}');
      debugPrint('runes new_password: ${newPassword.runes.toList()}');
      debugPrint('runes con_password: ${conPassword.runes.toList()}');
      final response = await _dio.put(
        '/$pathApi/profile/password',
        data: payload,
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
          contentType: 'application/json',
        ),
      );
      debugPrint('changePassword response status: ${response.statusCode}');
      debugPrint('changePassword response body: ${response.data}');
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error changePassword status: ${e.response?.statusCode}');
      debugPrint('Dio Error changePassword body: ${e.response?.data}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// POST /api/visitor/transaction/{transaction_visitor_id}/cancel
  Future<Response> cancelVisitorTransaction(
    String token,
    String transactionVisitorId,
  ) async {
    try {
      final response = await _dio.post(
        '/$pathApi/visitor/transaction/$transactionVisitorId/cancel',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error cancelVisitorTransaction: ${e.message}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// GET /api/visitor/add-visit/form/{transactionVisitorId}
  Future<Response> getAddVisitorForm(
    String token,
    String transactionVisitorId,
  ) async {
    try {
      debugPrint('[ApiService] GET /$pathApi/visitor/add-visit/form/$transactionVisitorId');
      final response = await _dio.get(
        '/$pathApi/visitor/add-visit/form/$transactionVisitorId',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      debugPrint('[ApiService] getAddVisitorForm response: ${response.statusCode}');
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error getAddVisitorForm: ${e.message}');
      debugPrint('getAddVisitorForm status: ${e.response?.statusCode}, body: ${e.response?.data}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }

  /// POST /api/visitor/add-visit
  Future<Response> submitAddVisitor(
    String token,
    Map<String, dynamic> payload,
  ) async {
    try {
      debugPrint('[ApiService] POST /$pathApi/visitor/add-visit trxId: ${payload['transaction_visitor_id']}');
      final response = await _dio.post(
        '/$pathApi/visitor/add-visit',
        data: payload,
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
      debugPrint('[ApiService] submitAddVisitor response: ${response.statusCode}, body: ${response.data}');
      return response;
    } on DioException catch (e) {
      debugPrint('Dio Error submitAddVisitor: ${e.message}');
      debugPrint('submitAddVisitor status: ${e.response?.statusCode}, body: ${e.response?.data}');
      if (e.response != null) return e.response!;
      rethrow;
    }
  }
}

