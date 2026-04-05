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

// --- NOTIFIER (Mantık ve Veri Yönetimi) ---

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

  Box get _box => Hive.box('settings');

  void _loadSettingsFromHive() {
    try {
      state = StoreInfo(
        name:
            _box.get('storeName', defaultValue: _initialValue().name) as String,
        phone:
            _box.get('storePhone', defaultValue: _initialValue().phone)
                as String,
        address:
            _box.get('storeAddress', defaultValue: _initialValue().address)
                as String,
        footerNote:
            _box.get('footerNote', defaultValue: _initialValue().footerNote)
                as String,
      );
    } catch (e) {
      dev.log("Hive yükleme hatası: $e");
    }
  }

  // --- 1. AYARLARI GÜNCELLE ---
  Future<void> updateSettings({
    required String name,
    required String phone,
    required String address,
    required String footerNote,
  }) async {
    try {
      await _box.putAll({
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
    }
  }

  // --- 2. Z RAPORU (FİNANSAL ÖZET) ---
  /// Veritabanından bugüne ait satış verilerini çeker
  Future<Map<String, double>> getDailyZReport() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final today = DateTime.now().toIso8601String().substring(
        0,
        10,
      ); // YYYY-MM-DD

      // Satışlar tablosundan nakit, kart ve veresiye toplamlarını alıyoruz
      // Not: Bu sorguların çalışması için 'sales' tablonuzun olması gerekir.
      final List<Map<String, dynamic>> result = await db.rawQuery(
        '''
        SELECT 
          SUM(CASE WHEN paymentType = 'Nakit' THEN totalAmount ELSE 0 END) as cash,
          SUM(CASE WHEN paymentType = 'Kart' THEN totalAmount ELSE 0 END) as card,
          SUM(CASE WHEN paymentType = 'Veresiye' THEN totalAmount ELSE 0 END) as debt
        FROM sales 
        WHERE date LIKE ?
      ''',
        ['$today%'],
      );

      if (result.isNotEmpty) {
        return {
          'cash': (result[0]['cash'] ?? 0.0) as double,
          'card': (result[0]['card'] ?? 0.0) as double,
          'debt': (result[0]['debt'] ?? 0.0) as double,
        };
      }
    } catch (e) {
      dev.log("Z Raporu hatası: $e");
    }
    return {'cash': 0.0, 'card': 0.0, 'debt': 0.0};
  }

  // --- 3. GÜVENLİK VE ADMİN ---

  bool checkAdminPassword(String input) {
    final savedPass = _box.get('adminPassword', defaultValue: "1234");
    print(savedPass.toString());
    return input == savedPass.toString();
  }

  Future<void> setAdminPassword(String newPassword) async {
    if (newPassword.length < 4) return;
    await _box.put('adminPassword', newPassword);
    dev.log("Yönetici şifresi güncellendi.");
  }

  // --- 4. SİSTEM SIFIRLAMA (HARD RESET) ---
  Future<bool> resetEntireSystem() async {
    try {
      // SQLite: Tüm tabloları drop et/temizle (DatabaseHelper içinde tanımlı olmalı)
      await DatabaseHelper.instance.windowsTamTemizlik();

      // Hive: Ayarları temizle (Şifre dahil sıfırlanır)
      await _box.clear();

      // Riverpod: Belleği temizle
      state = _initialValue();

      dev.log("TÜM SİSTEM FABRİKA AYARLARINA DÖNDÜRÜLDÜ.");
      return true;
    } catch (e) {
      dev.log("Sıfırlama sırasında kritik hata: $e");
      return false;
    }
  }
}

// --- PROVIDER ---
final settingsProvider = StateNotifierProvider<SettingsNotifier, StoreInfo>((
  ref,
) {
  return SettingsNotifier();
});
