import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:market/core/database_helper.dart';
import 'dart:developer' as dev;

// --- MODELLER ---
class StoreInfo {
  final String name;
  final String phone;
  final String address;
  final String footerNote;

  StoreInfo({
    required this.name,
    required this.phone,
    required this.address,
    required this.footerNote,
  });

  StoreInfo copyWith({
    String? name,
    String? phone,
    String? address,
    String? footerNote,
  }) {
    return StoreInfo(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      footerNote: footerNote ?? this.footerNote,
    );
  }
}

// --- Z RAPORU DATA ---
class ZReportData {
  final double revenue;
  final int salesCount;
  final Map<String, double> breakdown;

  ZReportData({
    required this.revenue,
    required this.salesCount,
    required this.breakdown,
  });
}

// --- SETTINGS NOTIFIER ---
class SettingsNotifier extends StateNotifier<StoreInfo> {
  SettingsNotifier() : super(_initialValue()) {
    _loadSettingsFromHive();
  }

  static StoreInfo _initialValue() => StoreInfo(
    name: "BERK MARKET",
    phone: "05XX XXX XX XX",
    address: "Merkez / İstanbul",
    footerNote: "Bizi tercih ettiğiniz için teşekkürler!",
  );

  Box? _box;

  Box get box => _box ??= Hive.box('settings');

  void _loadSettingsFromHive() {
    try {
      state = StoreInfo(
        name:
            box.get('storeName', defaultValue: _initialValue().name) as String,
        phone:
            box.get('storePhone', defaultValue: _initialValue().phone)
                as String,
        address:
            box.get('storeAddress', defaultValue: _initialValue().address)
                as String,
        footerNote:
            box.get('footerNote', defaultValue: _initialValue().footerNote)
                as String,
      );
    } catch (e) {
      dev.log("Hive yükleme hatası: $e");
    }
  }

  Future<void> updateSettings({
    required String name,
    required String phone,
    required String address,
    required String footerNote,
  }) async {
    try {
      await box.putAll({
        'storeName': name,
        'storePhone': phone,
        'storeAddress': address,
        'footerNote': footerNote,
      });

      state = state.copyWith(
        name: name,
        phone: phone,
        address: address,
        footerNote: footerNote,
      );
      dev.log("Sistem ayarları güncellendi.");
    } catch (e) {
      dev.log("Ayarlar kaydedilirken hata: $e");
      rethrow;
    }
  }

  bool checkAdminPassword(String input) {
    final savedPass = box.get('adminPassword', defaultValue: "1234");
    return input == savedPass.toString();
  }

  Future<void> setAdminPassword(String newPassword) async {
    if (newPassword.length < 4) {
      throw Exception("Şifre en az 4 karakter olmalı");
    }
    await box.put('adminPassword', newPassword);
    dev.log("Yönetici şifresi güncellendi.");
  }

  Future<bool> resetEntireSystem() async {
    try {
      await DatabaseHelper.instance.windowsTamTemizlik();
      await box.clear();
      state = _initialValue();
      dev.log("Tüm sistem fabrika ayarlarına döndürüldü.");
      return true;
    } catch (e) {
      dev.log("Sıfırlama hatası: $e");
      return false;
    }
  }

  Future<ZReportData> getDailyZReport() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final today = DateTime.now().toIso8601String().substring(0, 10);

      final result = await db.rawQuery(
        '''
        SELECT 
          COUNT(*) as sales_count,
          SUM(totalAmount) as revenue,
          SUM(CASE WHEN paymentMethod = 'Nakit' THEN totalAmount ELSE 0 END) as cash,
          SUM(CASE WHEN paymentMethod = 'Kredi Kartı' THEN totalAmount ELSE 0 END) as card,
          SUM(CASE WHEN paymentMethod = 'Veresiye' THEN totalAmount ELSE 0 END) as debt
        FROM sales 
        WHERE DATE(createdAt) = ?
      ''',
        [today],
      );

      if (result.isNotEmpty && result.first['revenue'] != null) {
        final data = result.first;
        final breakdown = {
          'Nakit': (data['cash'] ?? 0.0) as double,
          'Kredi Kartı': (data['card'] ?? 0.0) as double,
          'Veresiye': (data['debt'] ?? 0.0) as double,
        };
        final revenue = (data['revenue'] ?? 0.0) as double;
        return ZReportData(
          revenue: revenue,
          salesCount: (data['sales_count'] ?? 0) as int,
          breakdown: breakdown,
        );
      }
      return ZReportData(revenue: 0.0, salesCount: 0, breakdown: {});
    } catch (e) {
      dev.log("Z Raporu hatası: $e");
      return ZReportData(revenue: 0.0, salesCount: 0, breakdown: {'Hata': 0.0});
    }
  }
}

// --- PROVIDERS ---
final settingsProvider = StateNotifierProvider<SettingsNotifier, StoreInfo>((
  ref,
) {
  return SettingsNotifier();
});

final zReportProvider = FutureProvider<ZReportData>((ref) async {
  final settings = ref.read(settingsProvider.notifier);
  return settings.getDailyZReport();
});
