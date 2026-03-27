# HATA DÜZELTME PLANI - BLACKBOXAI

## Ana Hedef: Runtime hatalarını fixle, stok güncellemelerini tamamla

**Durum**: Plan onaylandı, başlıyoruz...

## Yapılacak Adımlar (0/10)
- [x] 1. lib/features/inventory/product_provider.dart: refreshAfterSale() ekle + duplicate provider temizle
- [x] 2. lib/features/pos/market_provider.dart: Duplicate provider'ları kaldır
- [x] 3. lib/core/models/product_model.dart: Null-safety defaults + categoryName getter
- [x] 4. lib/features/inventory/inventory_screen.dart: Kategori badge düzelt (isim göster)
- [x] 5. lib/features/products/products_page.dart: refreshProducts() → loadProducts()
- [x] 6. lib/features/products/add_product_dialog.dart: Kategori categoryId alsın
- [ ] 7. lib/core/database_helper.dart: products tablosuna ALTER TABLE ile kolon ekle
- [x] 8. lib/core/models/customer.dart ve customer.g.dart sil
- [x] 9. flutter pub get && flutter analyze çalıştır
- [x] 10. Test et: Satış yap → stok yenileniyor mu? + attempt_completion

**Not**: Her adım sonrası TODO.md güncellenecek. İlerleme için bekle...

