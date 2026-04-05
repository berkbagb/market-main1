-- SON 30/7 GÜN SATIŞ TEST VERİSİ
-- KULLANIM: App KAPALIYKEN
-- sqlite3 market_v3_final.db < test_sales_data.sql

-- 1. Önce ürünleri ekle (test_data.sql'den)
INSERT OR IGNORE INTO products (barcode, name, buyPrice, sellPrice, stock) VALUES 
('8690548010012', 'Test Dana 1kg', 200, 280, 50),
('8690548020019', 'Test Tavuk', 120, 160, 30);

-- 2. Son 30 gün satışları ekle
INSERT INTO sales (totalAmount, totalProfit, paymentMethod, createdAt) VALUES 
(1250.00, 180.00, 'Nakit', datetime('now', '-25 days')),
(890.50, 120.00, 'Kredi Kartı', datetime('now', '-20 days')),
(340.00, 50.00, 'Veresiye', datetime('now', '-10 days')),
(2100.75, 320.00, 'Nakit', datetime('now', '-5 days')),
(670.00, 95.00, 'Kredi Kartı', datetime('now', '-2 days'));

-- 3. Son 7 gün satışlar (gerçek tarihler - 2024)
INSERT INTO sales (totalAmount, totalProfit, paymentMethod, createdAt) VALUES 
(450.00, 65.00, 'Veresiye', '2024-04-02 14:00:00'),
(1890.00, 280.00, 'Nakit', '2024-04-04 16:30:00'),
(760.50, 110.00, 'Kredi Kartı', '2024-04-05 10:15:00');

-- SALE_ITEMS (satış detayları)
INSERT INTO sale_items (saleId, productBarcode, productName, quantity, price) VALUES 
(1, '8690548010012', 'Test Dana 1kg', 1.5, 280),
(2, '8690548010012', 'Test Dana 1kg', 1.0, 280),
(3, '8690548020019', 'Test Tavuk', 2.0, 160),
(4, '8690548010012', 'Test Dana 1kg', 2.5, 280),
(5, '8690548020019', 'Test Tavuk', 3.0, 160),
(6, '8690548010012', 'Test Dana 1kg', 1.0, 280),
(7, '8690548020019', 'Test Tavuk', 1.5, 160),
(8, '8690548010012', 'Test Dana 1kg', 2.0, 280);

-- STOK güncelle
UPDATE products SET stock = stock - 11 WHERE barcode = '8690548010012';
UPDATE products SET stock = stock - 6.5 WHERE barcode = '8690548020019';

PRINT '✅ Test satışlar eklendi! Raporlarda Nakit/Kredi/Veresiye göreceksiniz!';

