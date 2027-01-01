import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../utils/formatters.dart';

class ApiException implements Exception {
  ApiException(
    this.message, {
    this.statusCode,
    this.code,
    this.fieldErrors = const {},
  });

  final String message;
  final int? statusCode;
  final String? code;
  final Map<String, String> fieldErrors;

  @override
  String toString() => message;
}

class Bee2BixApi {
  Bee2BixApi._();

  static final Bee2BixApi instance = Bee2BixApi._();

  static const String defaultBaseUrl = 'https://bee2bix.onrender.com/api/v1';

  String _baseUrl = defaultBaseUrl;
  String? _token;
  VoidCallback? onUnauthorized;

  String get baseUrl => _baseUrl;
  String? get token => _token;

  void configure({String? baseUrl, String? token}) {
    if (baseUrl != null && baseUrl.trim().isNotEmpty) {
      _baseUrl = baseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    }
    if (token != null) {
      _token = token.isEmpty ? null : token;
    }
  }

  void setToken(String? token) {
    _token = (token == null || token.isEmpty) ? null : token;
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final raw = '$_baseUrl$cleanPath';
    final parsed = Uri.parse(raw);
    if (query == null || query.isEmpty) return parsed;
    final filtered = <String, String>{};
    query.forEach((key, value) {
      if (value != null && value.toString().trim().isNotEmpty) {
        filtered[key] = value.toString();
      }
    });
    return parsed.replace(queryParameters: filtered.isEmpty ? null : filtered);
  }

  Map<String, String> _headers({bool jsonBody = false}) {
    return {
      'Accept': 'application/json',
      if (jsonBody) 'Content-Type': 'application/json',
      if (_token != null) 'Authorization': 'Bearer $_token',
    };
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
    bool retryOnColdStart = true,
  }) async {
    Future<http.Response> send() async {
      final uri = _uri(path, query);
      final headers = _headers(jsonBody: body != null);
      switch (method) {
        case 'GET':
          return http.get(uri, headers: headers).timeout(const Duration(seconds: 45));
        case 'POST':
          return http
              .post(uri, headers: headers, body: body != null ? jsonEncode(body) : null)
              .timeout(const Duration(seconds: 45));
        case 'PATCH':
          return http
              .patch(uri, headers: headers, body: body != null ? jsonEncode(body) : null)
              .timeout(const Duration(seconds: 45));
        case 'DELETE':
          return http
              .delete(uri, headers: headers, body: body != null ? jsonEncode(body) : null)
              .timeout(const Duration(seconds: 45));
        default:
          throw ApiException('Unsupported HTTP method: $method');
      }
    }

    try {
      var response = await send();
      if (retryOnColdStart && (response.statusCode == 502 || response.statusCode == 503 || response.statusCode == 504)) {
        await Future<void>.delayed(const Duration(seconds: 2));
        response = await send();
      }
      return _decodeResponse(response);
    } on TimeoutException {
      throw ApiException(
        'Server is taking longer than expected (waking up). Please try again in a moment.',
        statusCode: 504,
      );
    } on SocketException {
      throw ApiException(
        'No internet connection or unable to reach Bee2Bix server. Please check your connection.',
        statusCode: 0,
      );
    } on http.ClientException catch (e) {
      throw ApiException('Network error: ${e.message}');
    }
  }

  Future<Map<String, dynamic>> _multipart(
    String path, {
    required Map<String, String> fields,
    String? fileField,
    File? file,
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    try {
      final request = http.MultipartRequest('POST', _uri(path));
      request.headers.addAll(_headers(jsonBody: false));
      request.fields.addAll(fields);
      if (fileField != null) {
        if (fileBytes != null && fileBytes.isNotEmpty) {
          request.files.add(
            http.MultipartFile.fromBytes(
              fileField,
              fileBytes,
              filename: (fileName != null && fileName.isNotEmpty) ? fileName : 'upload.jpg',
            ),
          );
        } else if (file != null) {
          request.files.add(await http.MultipartFile.fromPath(fileField, file.path));
        }
      }
      final streamed = await request.send().timeout(const Duration(seconds: 55));
      final response = await http.Response.fromStream(streamed);
      return _decodeResponse(response);
    } on TimeoutException {
      throw ApiException('Upload timed out. Please try again.', statusCode: 504);
    } on SocketException {
      throw ApiException('Unable to reach Bee2Bix server. Check your internet connection.');
    }
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic> data = {};
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          data = decoded;
        }
      } catch (_) {
        // Non-JSON response (e.g. HTML 502/503)
      }
    }

    if (response.statusCode == 401) {
      if (_token != null) {
        onUnauthorized?.call();
      }
      throw ApiException(
        asString(data['message'], 'Session expired. Please sign in again.'),
        statusCode: 401,
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (data['ok'] == false) {
        throw ApiException(
          asString(data['message'], 'Request failed.'),
          statusCode: response.statusCode,
          code: data['code']?.toString(),
        );
      }
      return data;
    }

    final fieldErrors = <String, String>{};
    if (data['errors'] is Map) {
      (data['errors'] as Map).forEach((k, v) {
        if (v is List && v.isNotEmpty) {
          fieldErrors[k.toString()] = v.first.toString();
        } else if (v != null) {
          fieldErrors[k.toString()] = v.toString();
        }
      });
    } else if (data['fieldErrors'] is Map) {
      (data['fieldErrors'] as Map).forEach((k, v) {
        if (v != null) fieldErrors[k.toString()] = v.toString();
      });
    }

    final firstFieldError = fieldErrors.values.isNotEmpty ? fieldErrors.values.first : null;
    final message = asString(
      data['message'],
      firstFieldError ??
          (response.statusCode >= 500
              ? 'Server error (HTTP ${response.statusCode}). Please try again.'
              : 'Request failed (HTTP ${response.statusCode}).'),
    );

    throw ApiException(
      firstFieldError != null && message == 'The given data was invalid.' ? firstFieldError : message,
      statusCode: response.statusCode,
      code: data['code']?.toString(),
      fieldErrors: fieldErrors,
    );
  }

  // ==================== AUTHENTICATION ====================

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    String deviceName = 'bee2bix-shop-flutter',
  }) {
    return _request(
      'POST',
      '/auth/login',
      body: {
        'email': email.trim(),
        'password': password,
        'device_name': deviceName,
      },
    );
  }

  Future<Map<String, dynamic>> me() => _request('GET', '/auth/me');

  Future<Map<String, dynamic>> logout() => _request('POST', '/auth/logout', retryOnColdStart: false);

  // ==================== DASHBOARD & CATALOG ====================

  Future<Map<String, dynamic>> shopOverview() => _request('GET', '/shop/overview');

  Future<Map<String, dynamic>> deliveriesPulse() => _request('GET', '/shop/deliveries-pulse', retryOnColdStart: false);

  Future<Map<String, dynamic>> distributorCatalog(int distributorId) =>
      _request('GET', '/shop/distributors/$distributorId/catalog');

  // ==================== WHOLESALE ORDERS ====================

  Future<Map<String, dynamic>> shopOrders({String? status, int? distributorId}) =>
      _request('GET', '/shop/orders', query: {
        if (status != null && status != 'all') 'status': status,
        'distributor_id': ?distributorId,
      });

  Future<Map<String, dynamic>> placeOrder({
    required int distributorId,
    required String paymentMethod,
    required List<Map<String, dynamic>> items,
    String? notes,
  }) =>
      _request('POST', '/shop/orders', body: {
        'distributor_id': distributorId,
        'payment_method': paymentMethod,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        'items': items,
      });

  Future<Map<String, dynamic>> confirmOrderReceived(int orderId) =>
      _request('POST', '/shop/orders/$orderId/confirm-received');

  Future<Map<String, dynamic>> cancelOrder(int orderId, {String? reason}) =>
      _request('POST', '/shop/orders/$orderId/cancel', body: {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });

  // ==================== PAYMENTS & SUMMARY ====================

  Future<Map<String, dynamic>> shopPayments() => _request('GET', '/shop/payments');

  Future<Map<String, dynamic>> submitPayment({
    required int distributorId,
    required double amount,
    required String paymentMethod,
    required String paymentDate,
    int? orderId,
    String? paymentReference,
    String? notes,
    File? bankSlip,
    Uint8List? bankSlipBytes,
    String? bankSlipName,
  }) {
    final hasSlip = (bankSlipBytes != null && bankSlipBytes.isNotEmpty) || bankSlip != null;
    return _multipart(
      '/shop/payments',
      fields: {
        'distributor_id': distributorId.toString(),
        'amount': amount.toStringAsFixed(2),
        'payment_method': paymentMethod,
        'payment_date': paymentDate,
        if (orderId != null) 'order_id': orderId.toString(),
        if (paymentReference != null && paymentReference.trim().isNotEmpty)
          'payment_reference': paymentReference.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      fileField: hasSlip ? 'bank_slip' : null,
      file: bankSlip,
      fileBytes: bankSlipBytes,
      fileName: bankSlipName,
    );
  }

  Future<Map<String, dynamic>> orderPaymentsSummary({
    String distributorId = 'all',
    String period = 'all',
    String? from,
    String? to,
  }) =>
      _request('GET', '/shop/order-payments-summary', query: {
        'distributor_id': distributorId,
        'period': period,
        if (from != null && from.isNotEmpty) 'from': from,
        if (to != null && to.isNotEmpty) 'to': to,
      });

  // ==================== RETURNS ====================

  Future<Map<String, dynamic>> shopReturns() => _request('GET', '/shop/returns');

  Future<Map<String, dynamic>> submitReturn({
    required int distributorId,
    required int productId,
    required double quantity,
    required String condition,
    required String reason,
    int? orderId,
    String? notes,
  }) =>
      _request('POST', '/shop/returns', body: {
        'distributor_id': distributorId,
        'product_id': productId,
        'order_id': ?orderId,
        'quantity': quantity,
        'condition': condition,
        'reason': reason.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      });

  // ==================== MY STOCK (INVENTORY) ====================

  Future<Map<String, dynamic>> shopStock() => _request('GET', '/shop/stock');

  Future<Map<String, dynamic>> updateStockProduct(
    int shopProductId,
    Map<String, dynamic> payload,
  ) =>
      _request('PATCH', '/shop/stock/$shopProductId', body: payload);

  Future<Map<String, dynamic>> updateStockBatchExpiry(
    int batchId,
    String? expiryDateIso,
  ) =>
      _request('PATCH', '/shop/stock/batches/$batchId/expiry', body: {
        'expiry_date': expiryDateIso,
      });

  Future<Map<String, dynamic>> recordStockMovement(
    int shopProductId, {
    required String type,
    required double quantity,
    double? unitPrice,
    String? notes,
  }) =>
      _request('POST', '/shop/stock/$shopProductId/movement', body: {
        'type': type,
        'quantity': quantity,
        if (unitPrice != null && unitPrice > 0) 'unit_price': unitPrice,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      });

  Future<Map<String, dynamic>> mergeStockProducts({
    required int sourceProductId,
    required int targetProductId,
  }) =>
      _request('POST', '/shop/stock/merge', body: {
        'source_product_id': sourceProductId,
        'target_product_id': targetProductId,
      });

  // ==================== POS & ACCOUNTS ====================

  Future<Map<String, dynamic>> posProducts() => _request('GET', '/shop/pos/products');

  Future<Map<String, dynamic>> storePosSale(Map<String, dynamic> payload) =>
      _request('POST', '/shop/pos/sales', body: payload);

  Future<Map<String, dynamic>> posSales({String? search, String? status}) =>
      _request('GET', '/shop/pos/sales', query: {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (status != null && status != 'all') 'status': status,
      });

  Future<Map<String, dynamic>> lookupPosBill(String billNumber) =>
      _request('GET', '/shop/pos/sales/lookup', query: {'bill_number': billNumber.trim()});

  Future<Map<String, dynamic>> voidPosSale(
    int saleId, {
    bool restock = true,
    String? reason,
  }) =>
      _request('POST', '/shop/pos/sales/$saleId/void', body: {
        'restock': restock,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });

  Future<Map<String, dynamic>> posCredits() => _request('GET', '/shop/pos/credits');

  Future<Map<String, dynamic>> settlePosCredit(
    int saleId, {
    double? amount,
    required String paymentMethod,
    String? notes,
  }) =>
      _request('POST', '/shop/pos/sales/$saleId/settle-credit', body: {
        if (amount != null && amount > 0) 'amount': amount,
        'payment_method': paymentMethod,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      });

  Future<Map<String, dynamic>> shopAccounts({
    String period = 'month',
    String? from,
    String? to,
  }) =>
      _request('GET', '/shop/accounts', query: {
        'period': period,
        if (from != null && from.isNotEmpty) 'from': from,
        if (to != null && to.isNotEmpty) 'to': to,
      });

  Future<Map<String, dynamic>> storeExpense({
    required String category,
    required String title,
    required double amount,
    required String paymentMethod,
    required String expenseDate,
    String? notes,
  }) =>
      _request('POST', '/shop/accounts/expenses', body: {
        'category': category,
        'title': title.trim(),
        'amount': amount,
        'payment_method': paymentMethod,
        'expense_date': expenseDate,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      });

  Future<Map<String, dynamic>> deleteExpense(int expenseId) =>
      _request('DELETE', '/shop/accounts/expenses/$expenseId');

  // ==================== PROFILE ====================

  Future<Map<String, dynamic>> shopProfile() => _request('GET', '/shop/profile');

  Future<Map<String, dynamic>> updateShopProfile({
    required String shopName,
    required String ownerName,
    required String contactNo,
    required String location,
    required String email,
    File? shopLogo,
    Uint8List? shopLogoBytes,
    String? shopLogoName,
  }) {
    final hasLogo = (shopLogoBytes != null && shopLogoBytes.isNotEmpty) || shopLogo != null;
    return _multipart(
      '/shop/profile',
      fields: {
        'shop_name': shopName.trim(),
        'owner_name': ownerName.trim(),
        'contact_no': contactNo.trim(),
        'location': location.trim(),
        'email': email.trim(),
      },
      fileField: hasLogo ? 'shop_logo' : null,
      file: shopLogo,
      fileBytes: shopLogoBytes,
      fileName: shopLogoName,
    );
  }

  Future<Map<String, dynamic>> updatePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) =>
      _request('POST', '/shop/profile/password', body: {
        'current_password': currentPassword,
        'password': password,
        'password_confirmation': passwordConfirmation,
      });
}
