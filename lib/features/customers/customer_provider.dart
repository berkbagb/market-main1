import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:market/core/database_helper.dart';
import 'package:market/core/models/customer_model.dart'; // Model yolunu kontrol et
import 'dart:developer' as dev;

/// Global Provider - Tüm uygulama bu provider üzerinden müşterilere erişir.
final customersProvider =
    StateNotifierProvider<CustomerNotifier, List<Customer>>((ref) {
      return CustomerNotifier();
    });

class CustomerNotifier extends StateNotifier<List<Customer>> {
  CustomerNotifier() : super([]) {
    refresh(); // Uygulama ilk açıldığında listeyi yükle
  }

  /// 1. Veritabanından Müşterileri Çek (Arama ve Sıralama)
  Future<void> refresh({String? query}) async {
    try {
      final db = await DatabaseHelper.instance.database;
      List<Map<String, dynamic>> maps;

      // Borcu olanları en başa, sonra isme göre sıralayarak daha kullanışlı bir liste sunarız
      const String orderBy = 'balance DESC, name ASC';

      if (query == null || query.trim().isEmpty) {
        maps = await db.query('customers', orderBy: orderBy);
      } else {
        final cleanQuery = query.trim();
        maps = await db.query(
          'customers',
          where: 'name LIKE ? OR phone LIKE ?',
          whereArgs: ['%$cleanQuery%', '%$cleanQuery%'],
          orderBy: orderBy,
        );
      }

      state = maps.map((m) => Customer.fromMap(m)).toList();
    } catch (e) {
      dev.log("Müşteri listesi çekilirken hata oluştu: $e");
    }
  }

  /// 2. Yeni Müşteri Ekle
  Future<void> addCustomer(String name, String phone) async {
    try {
      if (name.trim().isEmpty) return;

      final newCustomer = Customer(
        name: name.trim(),
        phone: phone.trim(),
        balance: 0.0,
        points: 0.0,
        createdAt: DateTime.now().toIso8601String(),
      );

      // Modelin toMap metodunu kullanarak daha temiz bir ekleme yapıyoruz
      await DatabaseHelper.instance.insertCustomer(newCustomer.toMap());

      await refresh();
      dev.log("Yeni müşteri eklendi: $name");
    } catch (e) {
      dev.log("Müşteri eklenirken hata: $e");
    }
  }

  /// 3. Müşteri Bilgilerini Güncelle (Ad-Telefon)
  Future<void> updateCustomer(int id, String name, String phone) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.update(
        'customers',
        {'name': name.trim(), 'phone': phone.trim()},
        where: 'id = ?',
        whereArgs: [id],
      );
      await refresh();
      dev.log("Müşteri bilgileri güncellendi (ID: $id)");
    } catch (e) {
      dev.log("Müşteri güncellenirken hata: $e");
    }
  }

  /// 4. Bakiye Güncelleme (Merkezi Fonksiyon)
  /// Borç eklemek için: (+) pozitif değer, Ödeme için: (-) negatif değer.
  Future<void> updateBalance(int customerId, double amount) async {
    try {
      // DatabaseHelper içindeki merkezi metodu kullanır (Daha güvenli)
      await DatabaseHelper.instance.updateCustomerBalance(customerId, amount);
      await refresh();
      dev.log("Müşteri bakiyesi güncellendi (Miktar: $amount)");
    } catch (e) {
      dev.log("Bakiye güncellenirken hata: $e");
    }
  }

  /// 5. Sadakat Puanı Güncelleme
  /// Satış yapıldığında müşteriye puan kazandırmak için kullanılır.
  Future<void> updatePoints(int customerId, double pointsToAdd) async {
    try {
      final db = await DatabaseHelper.instance.database;
      // Atomik SQL işlemi: Mevcut puanın üzerine ekleme yapar
      await db.execute(
        'UPDATE customers SET points = points + ? WHERE id = ?',
        [pointsToAdd, customerId],
      );
      await refresh();
      dev.log("Müşteri puanı güncellendi (+ $pointsToAdd)");
    } catch (e) {
      dev.log("Puan güncellenirken hata: $e");
    }
  }

  /// 6. Müşteri Sil
  Future<void> deleteCustomer(int id) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.delete('customers', where: 'id = ?', whereArgs: [id]);
      await refresh();
      dev.log("Müşteri silindi (ID: $id)");
    } catch (e) {
      dev.log("Müşteri silinirken hata: $e");
    }
  }
}
