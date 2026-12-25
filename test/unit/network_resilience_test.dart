import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/core/network/api_error_handler.dart';
import 'package:team_ar/core/network/api_error_model.dart';
import 'package:team_ar/core/network/jwt_helper.dart';
import 'package:team_ar/core/network/network_interceptors.dart';
import 'package:team_ar/core/network/session_expiry_handler.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';

String _buildJwt(Map<String, dynamic> payload) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
  final body = base64Url.encode(utf8.encode(jsonEncode(payload)));
  return '$header.$body.signature';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('JwtHelper', () {
    test('detects expired JWT token accurately', () {
      final pastSeconds = DateTime.now()
              .toUtc()
              .subtract(const Duration(minutes: 5))
              .millisecondsSinceEpoch ~/
          1000;
      final expiredToken = _buildJwt({'sub': 'user-1', 'exp': pastSeconds});

      expect(JwtHelper.isTokenExpired(expiredToken), isTrue);
      expect(JwtHelper.extractUserId(expiredToken), equals('user-1'));
    });

    test('accepts valid future JWT token', () {
      final futureSeconds = DateTime.now()
              .toUtc()
              .add(const Duration(hours: 2))
              .millisecondsSinceEpoch ~/
          1000;
      final validToken =
          _buildJwt({'nameid': 'admin-42', 'exp': futureSeconds});

      expect(JwtHelper.isTokenExpired(validToken), isFalse);
      expect(JwtHelper.extractUserId(validToken), equals('admin-42'));
    });

    test('returns false for non-JWT or missing exp', () {
      expect(JwtHelper.isTokenExpired('not-a-jwt'), isFalse);
      expect(JwtHelper.isTokenExpired(_buildJwt({'sub': 'abc'})), isFalse);
    });
  });

  group('ApiErrorHandler', () {
    test('preserves HTTP 401 when response body is empty string', () {
      final options = RequestOptions(path: '/api/Account/GetNewUsers');
      final response = Response<dynamic>(
        requestOptions: options,
        statusCode: 401,
        data: '',
      );
      final err = DioException(
        requestOptions: options,
        response: response,
        type: DioExceptionType.badResponse,
      );

      final model = ApiErrorHandler.handle(err);

      expect(model.statusCode, equals(401));
      expect(model.getErrorsMessage(), contains('تسجيل الدخول'));
    });

    test('preserves HTTP 503 when IIS returns HTML body', () {
      final options = RequestOptions(path: '/api/Account/GetAllUsers');
      final response = Response<dynamic>(
        requestOptions: options,
        statusCode: 503,
        data: '<html><body>Service Unavailable</body></html>',
      );
      final err = DioException(
        requestOptions: options,
        response: response,
        type: DioExceptionType.badResponse,
      );

      final model = ApiErrorHandler.handle(err);

      expect(model.statusCode, equals(503));
      expect(model.getErrorsMessage(), contains('503'));
    });

    test('parses ASP.NET ProblemDetails title/status JSON', () {
      final options = RequestOptions(path: '/api/Account/GetNewUsers');
      final response = Response<dynamic>(
        requestOptions: options,
        statusCode: 500,
        data: {'title': 'Database timeout', 'status': 500},
      );
      final err = DioException(
        requestOptions: options,
        response: response,
        type: DioExceptionType.badResponse,
      );

      final model = ApiErrorHandler.handle(err);

      expect(model.statusCode, equals(500));
      expect(model.getErrorsMessage(), equals('Database timeout'));
    });

    test(
        'maps HandshakeException wrapped in unknown DioException to TLS message',
        () {
      final options = RequestOptions(path: '/api/Base/IsReleased');
      final err = DioException(
        requestOptions: options,
        type: DioExceptionType.unknown,
        error: const HandshakeException('TLS handshake aborted'),
      );

      final model = ApiErrorHandler.handle(err);

      expect(model.getErrorsMessage(), contains('TLS'));
    });

    test('ApiErrorModel handles string and list errors cleanly', () {
      final listErr = ApiErrorModel(errors: ['err1', 'err2']);
      expect(listErr.getErrorsMessage(), equals('err1\nerr2'));

      final strErr = ApiErrorModel(errors: 'bad payload');
      expect(strErr.getErrorsMessage(), equals('bad payload'));
    });
  });

  group('TraineeModel date normalization', () {
    test('handles empty string dates without throwing FormatException', () {
      final model = TraineeModel.fromJson({
        'id': 12,
        'userName': 'Ahmed',
        'startPackage': '',
        'endPackage': 'not-a-date',
      });

      expect(model.id, equals('12'));
      expect(model.startPackage, isNull);
      expect(model.endPackage, isNull);
    });
  });

  group('Network Interceptors', () {
    test('TransientRetryInterceptor retries idempotent GET on 503 and succeeds',
        () async {
      final dio =
          Dio(BaseOptions(baseUrl: 'https://ahmedramadangym.premiumasp.net/'));
      int attempts = 0;

      dio.httpClientAdapter = _FakeAdapter((options) async {
        attempts++;
        if (attempts < 2) {
          return ResponseBody.fromString('Service Unavailable', 503);
        }
        return ResponseBody.fromString(
          'true',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      dio.interceptors.add(
        TransientRetryInterceptor(
          dio,
          maxRetries: 2,
          baseDelay: const Duration(milliseconds: 10),
        ),
      );

      final response = await dio.get<dynamic>('api/Base/IsReleased');
      expect(attempts, equals(2));
      expect(response.statusCode, equals(200));
    });

    test(
        'TransientRetryInterceptor never retries 401 and AuthSessionInterceptor triggers once',
        () async {
      SharedPreferences.setMockInitialValues({});
      int attempts = 0;
      int unauthorizedCalls = 0;

      SessionExpiryHandler.onUnauthorizedOverride = () async {
        unauthorizedCalls++;
      };

      addTearDown(() {
        SessionExpiryHandler.onUnauthorizedOverride = null;
      });

      final dio =
          Dio(BaseOptions(baseUrl: 'https://ahmedramadangym.premiumasp.net/'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        attempts++;
        return ResponseBody.fromString('', 401);
      });

      dio.interceptors.add(
        TransientRetryInterceptor(
          dio,
          maxRetries: 2,
          baseDelay: const Duration(milliseconds: 10),
        ),
      );
      dio.interceptors.add(
        AuthSessionInterceptor(clearInMemoryToken: () {}),
      );

      await expectLater(
        () => dio.get<dynamic>('api/Account/GetNewUsers'),
        throwsA(isA<DioException>()),
      );

      expect(attempts, equals(1));
      expect(unauthorizedCalls, equals(1));
    });

    test(
        'TransientRetryInterceptor retries POST api/Account/Login on connectionTimeout with Connection: close and succeeds',
        () async {
      final dio =
          Dio(BaseOptions(baseUrl: 'https://ahmedramadangym.premiumasp.net/'));
      int attempts = 0;
      String? retryConnectionHeader;

      dio.httpClientAdapter = _FakeAdapter((options) async {
        attempts++;
        if (attempts == 1) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionTimeout,
          );
        }
        retryConnectionHeader = options.headers['Connection']?.toString();
        return ResponseBody.fromString(
          '{"token":"ok"}',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      dio.interceptors.add(
        TransientRetryInterceptor(
          dio,
          maxRetries: 2,
          baseDelay: const Duration(milliseconds: 10),
        ),
      );

      final response = await dio.post<dynamic>(
        'api/Account/Login',
        data: {'email': 'user@test.com', 'password': 'pw'},
      );
      expect(attempts, equals(2));
      expect(retryConnectionHeader, equals('close'));
      expect(response.statusCode, equals(200));
    });

    test(
        'TransientRetryInterceptor never retries mutating POST api/Account/Register on connectionTimeout',
        () async {
      final dio =
          Dio(BaseOptions(baseUrl: 'https://ahmedramadangym.premiumasp.net/'));
      int attempts = 0;

      dio.httpClientAdapter = _FakeAdapter((options) async {
        attempts++;
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
        );
      });

      dio.interceptors.add(
        TransientRetryInterceptor(
          dio,
          maxRetries: 2,
          baseDelay: const Duration(milliseconds: 10),
        ),
      );

      await expectLater(
        () => dio.post<dynamic>('api/Account/Register', data: {'email': 'a'}),
        throwsA(isA<DioException>()),
      );
      expect(attempts, equals(1));
    });

    test(
        'AuthTokenInterceptor strips Authorization on Login and attaches it on protected endpoints',
        () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.token: 'stale_token_123',
      });
      final dio =
          Dio(BaseOptions(baseUrl: 'https://ahmedramadangym.premiumasp.net/'));
      dio.interceptors.add(AuthTokenInterceptor());

      final capturedAuthHeaders = <String, dynamic>{};
      dio.httpClientAdapter = _FakeAdapter((options) async {
        capturedAuthHeaders[options.path] = options.headers['Authorization'];
        return ResponseBody.fromString(
          '{}',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      await dio.post<dynamic>(
        'api/Account/Login',
        data: {'email': 'a'},
        options: Options(headers: {'Authorization': 'Bearer pre_existing'}),
      );
      await dio.get<dynamic>('api/Account/GetNewUsers');

      expect(capturedAuthHeaders.containsKey('api/Account/Login'), isTrue);
      expect(capturedAuthHeaders['api/Account/Login'], isNull);
      expect(
        capturedAuthHeaders['api/Account/GetNewUsers'],
        equals('Bearer stale_token_123'),
      );
    });
  });
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _handler(options);
}
