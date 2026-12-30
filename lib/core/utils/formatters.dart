import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/bee2bix_theme.dart';

final NumberFormat _currencyFmt = NumberFormat('#,##0.00', 'en_US');
final NumberFormat _compactCurrencyFmt = NumberFormat('#,##0', 'en_US');

String formatLkr(num? amount, {bool compact = false}) {
  final value = (amount ?? 0).toDouble();
  final prefix = value < 0 ? '-LKR ' : 'LKR ';
  final absVal = value.abs();
  return '$prefix${compact ? _compactCurrencyFmt.format(absVal) : _currencyFmt.format(absVal)}';
}

String formatQty(num? value) {
  final v = (value ?? 0).toDouble();
  if ((v - v.roundToDouble()).abs() < 0.0001) {
    return v.round().toString();
  }
  return v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

double asDouble(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? fallback;
}

int asInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? fallback;
}

String asString(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString();
}

bool asBool(dynamic value, [bool fallback = false]) {
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  final s = value.toString().toLowerCase();
  if (s == 'true' || s == '1' || s == 'yes') return true;
  if (s == 'false' || s == '0' || s == 'no') return false;
  return fallback;
}

Map<String, dynamic> asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((k, v) => MapEntry(k.toString(), v));
  }
  return <String, dynamic>{};
}

List<Map<String, dynamic>> asMapList(dynamic value) {
  if (value is List) {
    return value.map(asMap).toList();
  }
  return <Map<String, dynamic>>[];
}

String humanizeStatus(String status) {
  return status
      .replaceAll('_', ' ')
      .split(' ')
      .where((p) => p.isNotEmpty)
      .map((p) => '${p[0].toUpperCase()}${p.substring(1)}')
      .join(' ');
}

({Color bg, Color fg}) statusPalette(String status) {
  switch (status.toLowerCase()) {
    case 'approved':
    case 'delivered':
    case 'paid':
    case 'completed':
    case 'active':
    case 'resellable':
      return (bg: BeeColors.emeraldSoft, fg: BeeColors.emerald);
    case 'out_for_delivery':
    case 'ready_for_delivery':
    case 'accepted':
    case 'partial':
      return (bg: BeeColors.skySoft, fg: BeeColors.sky);
    case 'pending':
    case 'unpaid':
      return (bg: BeeColors.amberSoft, fg: BeeColors.amber);
    case 'cancelled':
    case 'rejected':
    case 'voided':
    case 'suspended':
    case 'damaged':
    case 'expired':
      return (bg: BeeColors.roseSoft, fg: BeeColors.rose);
    default:
      return (bg: BeeColors.lightGrey, fg: BeeColors.navy);
  }
}

/// Cleans raw barcode/QR output from camera, Bluetooth, or USB-OTG scanners:
/// strips spaces, tabs, CR/LF, control/GS1 bytes, AIM prefixes (]E0, ]C1, etc.),
/// and extracts 13/14-digit GTIN from GS1-128 / GS1 DataMatrix codes.
String cleanBarcode(String? raw) {
  if (raw == null || raw.isEmpty) return '';

  var value = raw.replaceAll(RegExp(r'[\x00-\x1F\x7F\uFEFF\u200B-\u200D]+'), '').trim();
  if (value.isEmpty) return '';

  if (RegExp(r'^\][A-Za-z][0-9A-Za-z]').hasMatch(value)) {
    value = value.substring(3);
  }

  if (value.contains('|')) {
    return value
        .split('|')
        .map((p) => p.replaceAll(RegExp(r'\s+'), '').trim())
        .join('|');
  }

  final compact = value.replaceAll(RegExp(r'\s+'), '');
  if (compact.isEmpty) return '';

  final parenGs1 = RegExp(r'^\(01\)(\d{14})').firstMatch(compact);
  if (parenGs1 != null) {
    final gtin = parenGs1.group(1)!;
    return gtin.startsWith('0') ? gtin.substring(1) : gtin;
  }

  if (compact.length > 16) {
    final rawGs1 = RegExp(r'^01(\d{14})').firstMatch(compact);
    if (rawGs1 != null) {
      final gtin = rawGs1.group(1)!;
      return gtin.startsWith('0') ? gtin.substring(1) : gtin;
    }
  }

  return compact;
}

List<String> barcodeCandidates(String? raw) {
  final cleaned = cleanBarcode(raw);
  if (cleaned.isEmpty) return const [];

  final set = <String>{cleaned, cleaned.toLowerCase()};

  if (RegExp(r'^\d{8,14}$').hasMatch(cleaned)) {
    if (cleaned.length == 12) {
      set.add('0$cleaned');
      set.add('00$cleaned');
    } else if (cleaned.length == 13) {
      set.add('0$cleaned');
      if (cleaned.startsWith('0')) {
        set.add(cleaned.substring(1));
      }
    } else if (cleaned.length == 14 && cleaned.startsWith('0')) {
      final ean13 = cleaned.substring(1);
      set.add(ean13);
      if (ean13.startsWith('0')) {
        set.add(ean13.substring(1));
      }
    }
  }

  return set.toList();
}

bool matchesBarcode(String? stored, String? scannedRaw) {
  if (stored == null || stored.isEmpty || scannedRaw == null || scannedRaw.isEmpty) {
    return false;
  }
  final storedSet = barcodeCandidates(stored).toSet();
  if (storedSet.isEmpty) return false;
  for (final c in barcodeCandidates(scannedRaw)) {
    if (storedSet.contains(c)) return true;
  }
  return false;
}
