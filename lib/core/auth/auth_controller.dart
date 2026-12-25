import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/bee2bix_api.dart';
import '../utils/formatters.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone = '',
    this.shopName = '',
    this.location = '',
    this.shopLogoUrl,
  });

  final int id;
  final String name;
  final String email;
  final String role;
  final String phone;
  final String shopName;
  final String location;
  final String? shopLogoUrl;

  String get displayShopName => shopName.isNotEmpty ? shopName : name;

  AuthUser copyWith({
    String? name,
    String? email,
    String? phone,
    String? shopName,
    String? location,
    String? shopLogoUrl,
  }) {
    return AuthUser(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role,
      phone: phone ?? this.phone,
      shopName: shopName ?? this.shopName,
      location: location ?? this.location,
      shopLogoUrl: shopLogoUrl ?? this.shopLogoUrl,
    );
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: asInt(json['id']),
      name: asString(json['name'], 'Shop Owner'),
      email: asString(json['email']),
      role: asString(json['role'], 'shop_owner'),
      phone: asString(json['phone']),
      shopName: asString(json['shop_name']),
      location: asString(json['location']),
      shopLogoUrl: json['shop_logo_url']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'phone': phone,
        'shop_name': shopName,
        'location': location,
        'shop_logo_url': shopLogoUrl,
      };
}

class AuthController extends ChangeNotifier {
  static const _kTokenKey = 'bee2bix_auth_token';
  static const _kUserKey = 'bee2bix_auth_user';
  static const _kBaseUrlKey = 'bee2bix_api_base_url';

  bool _initializing = true;
  AuthUser? _user;
  String? _token;
  String _baseUrl = Bee2BixApi.defaultBaseUrl;

  bool get isInitializing => _initializing;
  bool get isAuthenticated => _token != null && _user != null;
  AuthUser? get user => _user;
  String get baseUrl => _baseUrl;

  Future<void> initialize() async {
    _initializing = true;
    notifyListeners();

    Bee2BixApi.instance.onUnauthorized = () {
      forceSignOut();
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString(_kBaseUrlKey);
      if (savedUrl != null && savedUrl.trim().isNotEmpty) {
        _baseUrl = savedUrl.trim();
      }
      Bee2BixApi.instance.configure(baseUrl: _baseUrl);

      final savedToken = prefs.getString(_kTokenKey);
      final savedUserJson = prefs.getString(_kUserKey);

      if (savedToken != null && savedToken.isNotEmpty && savedUserJson != null) {
        _token = savedToken;
        Bee2BixApi.instance.setToken(savedToken);
        _user = AuthUser.fromJson(asMap(jsonDecode(savedUserJson)));
        // Refresh shop branding quietly in background
        unawaitedRefreshProfile();
      }
    } catch (_) {
      _token = null;
      _user = null;
    } finally {
      _initializing = false;
      notifyListeners();
    }
  }

  Future<void> updateBaseUrl(String newBaseUrl) async {
    final cleaned = newBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    if (cleaned.isEmpty) return;
    _baseUrl = cleaned;
    Bee2BixApi.instance.configure(baseUrl: _baseUrl);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kBaseUrlKey, _baseUrl);
    notifyListeners();
  }

  Future<void> login({
    required String email,
    required String password,
    String? customBaseUrl,
  }) async {
    if (customBaseUrl != null && customBaseUrl.trim().isNotEmpty) {
      await updateBaseUrl(customBaseUrl);
    }

    final response = await Bee2BixApi.instance.login(
      email: email,
      password: password,
    );

    final userMap = asMap(response['user']);
    final role = asString(userMap['role']);
    if (role != 'shop_owner') {
      throw ApiException(
        'This mobile app is exclusively for Shop Owner accounts. Please sign in with your registered Shop Owner email & password.',
        statusCode: 403,
      );
    }

    final token = asString(response['token']);
    if (token.isEmpty) {
      throw ApiException('Authentication succeeded, but no session token was returned.');
    }

    _token = token;
    Bee2BixApi.instance.setToken(token);
    _user = AuthUser.fromJson(userMap);

    // Fetch shop profile to enrich header with shop name & logo
    try {
      final profileRes = await Bee2BixApi.instance.shopProfile();
      final p = asMap(profileRes['profile']);
      _user = _user!.copyWith(
        name: asString(p['owner_name'], _user!.name),
        email: asString(p['email'], _user!.email),
        phone: asString(p['contact_no'], _user!.phone),
        shopName: asString(p['shop_name'], _user!.name),
        location: asString(p['location'], _user!.location),
        shopLogoUrl: p['shop_logo_url']?.toString(),
      );
    } catch (_) {
      // Non-fatal: dashboard will still load
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTokenKey, token);
    await prefs.setString(_kUserKey, jsonEncode(_user!.toJson()));
    notifyListeners();
  }

  Future<void> refreshProfile() async {
    if (!isAuthenticated) return;
    try {
      final profileRes = await Bee2BixApi.instance.shopProfile();
      final p = asMap(profileRes['profile']);
      if (_user != null && p.isNotEmpty) {
        _user = _user!.copyWith(
          name: asString(p['owner_name'], _user!.name),
          email: asString(p['email'], _user!.email),
          phone: asString(p['contact_no'], _user!.phone),
          shopName: asString(p['shop_name'], _user!.shopName),
          location: asString(p['location'], _user!.location),
          shopLogoUrl: p['shop_logo_url']?.toString(),
        );
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kUserKey, jsonEncode(_user!.toJson()));
        notifyListeners();
      }
    } catch (_) {}
  }

  void unawaitedRefreshProfile() {
    refreshProfile();
  }

  Future<void> logout() async {
    try {
      if (_token != null) {
        await Bee2BixApi.instance.logout();
      }
    } catch (_) {
      // Clear local session regardless of network state
    }
    await forceSignOut();
  }

  Future<void> forceSignOut() async {
    _token = null;
    _user = null;
    Bee2BixApi.instance.setToken(null);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kTokenKey);
    await prefs.remove(_kUserKey);
    notifyListeners();
  }
}
