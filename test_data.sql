-- Market POS Test Veritabanı Doldurma SQL'i (Temiz veritabanı için)
-- ÖNCE: DELETE FROM sqlite_sequence;
-- lib/core/database_helper.dart tablolarına uygun

-- 1. KATEGORİLER (Önce bunları ekle)
INSERT OR IGNORE INTO categories (name, icon) VALUES ('Kasap', 'restaurant');
INSERT OR IGNORE INTO categories (name, icon) VALUES ('Manav', 'shopping_bag');
INSERT OR IGNORE INTO categories (name, icon) VALUES ('Süt Ürünleri', 'local_drink');
INSERT INTO categories (name, icon) VALUES ('Temizlik', 'cleaning_services');
INSERT INTO categories (name, icon) VALUES ('Elektronik', 'smartphone');

-- 2. MÜŞTERİLER ekle
INSERT OR IGNORE INTO customers (name, phone, balance, createdAt) VALUES 
('Ahmet Yılmaz', '05551234567', 245.50, datetime('now')),
('Ayşe Demir', '05559876543', 0.0, datetime('now')),
('Mehmet Kaya', '05553334444', 89.25, datetime('now'));

-- 3. ÜRÜNLER ekle (benzersiz barcode ile - OR REPLACE)
INSERT OR REPLACE INTO products (barcode, name, buyPrice, sellPrice, stock, minStockLevel, unit, categoryId, taxRate, createdAt) VALUES 
('100001', 'Dana Kıyma 1kg', 250.00, 320.00, 45.5, 10, 'Kg', 1, 20, datetime('now')),
('100002', 'Tavuk Göğsü 1kg', 140.00, 185.00, 32.0, 5, 'Kg', 1, 18, datetime('now')),
('200001', 'Elma 1kg', 25.00, 35.00, 120.0, 20, 'Kg', 2, 8, datetime('now')),
('200002', 'Domates 1kg', 18.00, 25.00, 80.0, 15, 'Kg', 2, 8, datetime('now')),
('300001', 'Süt Tam Yağlı 1L', 15.00, 20.00, 28.0, 5, 'Lt', 3, 10, datetime('now')),
('300002', 'Yoğurt 1kg', 22.00, 32.00, 65.5, 10, 'Kg', 3, 10, datetime('now')),
('400001', 'Kola 2.5L', 28.00, 42.00, 24.0, 6, 'Lt', 4, 18, datetime('now')),
('400002', 'Su 0.5L', 2.50, 4.00, 150.0, 20, 'Lt', 4, 20, datetime('now')),
('500001', 'Ruffles 90g', 12.00, 18.00, 48.0, 10, 'Adet', 5, 20, datetime('now')),
('500002', 'Çikolata 100g', 22.00, 32.00, 36.0, 8, 'Adet', 5, 20, datetime('now')),
('600001', 'Çamaşır Deterjanı 2kg', 85.00, 120.00, 18.0, 5, 'Kg', 6, 20, datetime('now')),
('700001', 'Kulaklık', 150.00, 250.00, 12.0, 2, 'Adet', 7, 20, datetime('now')),
('111111', 'Test Ürünü', 10.00, 15.00, 100.0, 5, 'Adet', 1, 20, datetime('now'));

-- 4. Örnek Satışlar ekle (satış_id manuel oluşturuyoruz)
-- KULLANIM:
-- 1. Uygulamayı kapat
-- 2. Komut satırından: sqlite3 market_v3_final.db < test_data.sql  
-- 3. Uygulamayı aç, POS ekranında test ürünleri görünecek!

-- NOT: C:\Users\berk\AppData\Local\Google\Android\sdk\platform-tools\dbPath altında db dosyasını bul
