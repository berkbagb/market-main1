import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'dart:io';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  DatabaseHelper._init();

  static const String _dbName = 'market_v3_final.db';

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB(_dbName);
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async => await db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async {
    // 1. KATEGORİ TABLOSU (Önce bu oluşmalı çünkü Ürünler buna bağlı)
    await db.execute('''
    CREATE TABLE categories (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      icon TEXT
    )
    ''');

    // Varsayılan bir kategori ekle

    // Örnek: İlk kurulumda kategorileri eklerken

    // 2. ÜRÜNLER TABLOSU
    await db.execute('''
    CREATE TABLE products (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      barcode TEXT UNIQUE,
      name TEXT,
      buyPrice REAL,
      sellPrice REAL,
      stock REAL DEFAULT 0,
      minStockLevel REAL DEFAULT 5,
      unit TEXT DEFAULT 'Adet',
      categoryId INTEGER,
      taxRate REAL DEFAULT 20,
      createdAt TEXT,
      FOREIGN KEY (categoryId) REFERENCES categories (id)
    )
    ''');

    // 3. SATIŞLAR TABLOSU
    await db.execute('''
      CREATE TABLE sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT, 
        customerId INTEGER, 
        totalAmount REAL, 
        totalProfit REAL, 
        paymentMethod TEXT, 
        isReturned INTEGER DEFAULT 0, 
        createdAt TEXT
      )
    ''');

    // 4. SATIŞ DETAYLARI TABLOSU
    await db.execute('''
      CREATE TABLE sale_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT, 
        saleId INTEGER, 
        productBarcode TEXT, 
        productName TEXT, 
        quantity REAL, 
        price REAL, 
        buyPriceAtSale REAL,
        FOREIGN KEY (saleId) REFERENCES sales (id) ON DELETE CASCADE
      )
    ''');

    // 5. STOK HAREKET LOGLARI
    await db.execute('''
      CREATE TABLE stock_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        productBarcode TEXT,
        oldStock REAL,
        newStock REAL,
        changeAmount REAL,
        type TEXT, 
        createdAt TEXT
      )
    ''');

    // 6. MÜŞTERİLER TABLOSU
    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        phone TEXT,
        balance REAL DEFAULT 0,
        createdAt TEXT
      )
    ''');
    // Varsayılan "Genel" kategori + örnek kategoriler
    await db.insert('categories', {'name': 'Genel', 'icon': 'category'});
    await db.insert('categories', {'name': 'Manav', 'icon': 'apple'});
    await db.insert('categories', {'name': 'İçecek', 'icon': 'local_drink'});
    await db.insert('categories', {'name': 'Atıştırmalık', 'icon': 'fastfood'});
  }

  // --- KATEGORİ İŞLEMLERİ ---

  Future<List<Map<String, dynamic>>> getAllCategories() async {
    final db = await database;
    return await db.query('categories', orderBy: 'name ASC');
  }

  Future<int> insertCategory(String name) async {
    final db = await database;
    return await db.insert('categories', {'name': name});
  }

  // --- ÜRÜN İŞLEMLERİ ---

  Future<List<Map<String, dynamic>>> getAllProducts() async {
    final db = await database;
    return await db.query('products', orderBy: 'name ASC');
  }

  Future<List<Map<String, dynamic>>> getProducts() async {
    final db = await database;
    return await db.rawQuery('''
    SELECT 
      p.*, 
      c.name AS categoryName -- İşte burası UI'daki o etiketi besleyen yer!
    FROM products p
    LEFT JOIN categories c ON p.categoryId = c.id
  ''');
  }

  Future<int> insert(String table, Map<String, dynamic> data) async {
    final db = await instance.database;
    return await db.insert(
      table,
      data,
      // Aynı ID ile bir şey gelirse (çakışma olursa) üzerine yazmasın, hata vermesin:
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // database_helper.dart içine:
  Future<int> delete(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    final db = await instance.database;
    return await db.delete(table, where: where, whereArgs: whereArgs);
  }

  Future<List<Map<String, dynamic>>> getSalesByRange(
    DateTime start,
    DateTime end,
  ) async {
    final db = await instance.database;
    return await db.query(
      'sales',
      where: 'date(createdAt) BETWEEN date(?) AND date(?) AND isReturned = 0',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'createdAt DESC',
    );
  }

  Future<double> getLifetimeTotal() async {
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT SUM(totalAmount) as total FROM sales',
    );
    return (result.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<int> update(
    String table,
    Map<String, dynamic> data, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    final db = await instance.database;
    return await db.update(table, data, where: where, whereArgs: whereArgs);
  }

  Future<Map<String, dynamic>?> getProductByBarcode(String barcode) async {
    final db = await instance.database;
    // SORGUNUN TAM OLARAK BÖYLE OLDUĞUNDAN EMİN OL
    final List<Map<String, dynamic>> maps = await db.query(
      'products',
      where: 'barcode = ?',
      whereArgs: [barcode.trim()],
      limit: 1,
    );

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  Future<int> insertProduct(Map<String, dynamic> row) async {
    final db = await instance.database;

    // Güvenlik önlemi: Eğer map içinde 'category' kaldıysa onu uçuruyoruz
    final data = Map<String, dynamic>.from(row);
    data.remove('category');

    return await db.insert('products', data);
  }

  Future<int> updateProduct(Map<String, dynamic> row) async {
    final db = await database;
    return await db.update(
      'products',
      row,
      where: 'barcode = ?',
      whereArgs: [row['barcode']],
    );
  }

  Future<int> deleteProduct(int id) async {
    final db = await database;
    return await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  // --- SATIŞ VE MÜŞTERİ İŞLEMLERİ ---

  Future<void> completeSale({
    required double totalAmount,
    required double totalProfit,
    required List<Map<String, dynamic>> items,
    required String paymentMethod,
    int? customerId,
    String? createdAtOverride,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final saleId = await txn.insert('sales', {
        'totalAmount': totalAmount,
        'totalProfit': totalProfit,
        'paymentMethod': paymentMethod,
        'customerId': customerId,
        'createdAt': createdAtOverride ?? DateTime.now().toIso8601String(),
      });

      for (var item in items) {
        await txn.insert('sale_items', {
          'saleId': saleId,
          'productBarcode': item['barcode'],
          'productName': item['name'], // Eklendi
          'quantity': item['qty'],
          'price': item['price'],
        });

        await txn.rawUpdate(
          'UPDATE products SET stock = stock - ? WHERE barcode = ?',
          [item['qty'], item['barcode']],
        );

        await txn.insert('stock_logs', {
          'productBarcode': item['barcode'],
          'changeAmount': -item['qty'],
          'type': 'SALE',
          'createdAt': DateTime.now().toIso8601String(),
        });
      }

      if (paymentMethod == "VERESİYE" && customerId != null) {
        await txn.rawUpdate(
          'UPDATE customers SET balance = balance + ? WHERE id = ?',
          [totalAmount, customerId],
        );
      }
    });
  }

  Future<List<Map<String, dynamic>>> getAllCustomers() async {
    final db = await database;
    return await db.query('customers', orderBy: 'name ASC');
  }

  Future<int> insertCustomer(Map<String, dynamic> row) async {
    final db = await database;
    if (row.containsKey('points')) row.remove('points');
    return await db.insert('customers', row);
  }

  // --- MÜŞTERİ BAKİYE GÜNCELLEME ---
  Future<int> updateCustomerBalance(int customerId, double amount) async {
    final db = await database;
    // Mevcut bakiyeye gönderilen miktarı (artı veya eksi) ekler
    return await db.rawUpdate(
      'UPDATE customers SET balance = balance + ? WHERE id = ?',
      [amount, customerId],
    );
  }

  // --- RAPORLAMA ---

  Future<List<Map<String, dynamic>>> getDailyReport(DateTime date) async {
    final db = await instance.database;
    // Tarihi veritabanındaki formatla eşitle (YYYY-MM-DD)
    final dateStr =
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

    return await db.rawQuery(
      '''
    SELECT
      s.paymentMethod,
      SUM(si.quantity) as totalQty,
      SUM(si.price * si.quantity) as totalSum
    FROM sale_items si
    JOIN sales s ON si.saleId = s.id
    WHERE s.createdAt LIKE ?
    GROUP BY s.paymentMethod
  ''',
      ['$dateStr%'],
    );
  }

  Future<List<Map<String, dynamic>>> getTopSellingProducts(
    DateTime start,
    DateTime end,
  ) async {
    final db = await instance.database;

    // HATA BURADAYDI: Olmayan 'totalPrice' kolonunu SUM yapmaya çalışıyorduk.
    // ÇÖZÜM: (price * quantity) işlemini SQL içinde yapıp 'totalSum' ismini veriyoruz.
    return await db.rawQuery(
      '''
    SELECT 
      productName, 
      SUM(quantity) as totalQty, 
      SUM(price * quantity) as totalSum 
    FROM sale_items 
    WHERE saleId IN (
      SELECT id FROM sales WHERE createdAt BETWEEN ? AND ?
    )
    GROUP BY productName
    ORDER BY totalQty DESC
    LIMIT 25
  ''',
      [start.toIso8601String(), end.toIso8601String()],
    );
  }

  Future<List<Map<String, dynamic>>> getSalesHistory() async {
    final db = await database;
    return await db.query('sales', orderBy: 'createdAt DESC');
  }

  // Kritik stok ürünleri (stock < minStockLevel)
  Future<List<Map<String, dynamic>>> getLowStockProducts() async {
    final db = await database;
    return await db.rawQuery('''
      SELECT name, stock, minStockLevel, sellPrice 
      FROM products 
      WHERE stock < minStockLevel AND stock >= 0 
      ORDER BY stock ASC
      LIMIT 10
    ''');
  }

  // --- SİSTEM TEMİZLİĞİ ---

  Future<void> windowsTamTemizlik() async {
    try {
      if (_database != null) {
        await _database!.close();
        _database = null;
      }
      final dbPath = await getDatabasesPath();
      final mainPath = join(dbPath, _dbName);
      final file = File(mainPath);
      if (await file.exists()) await file.delete();
      await Hive.deleteFromDisk();
      debugPrint("Sistem temizlendi.");
    } catch (e) {
      debugPrint("Hata: $e");
      rethrow;
    }
  }
}
