import 'package:hive_flutter/hive_flutter.dart';
import '../models/customer_model.dart' as customer_model;

class CustomerService {
  final String _boxName = 'customers';

  // Tüm müşterileri getir (şimdi sqflite kullanılıyor, Hive deprecated)
  List<customer_model.Customer> getAllCustomers() {
    throw UnimplementedError('Use customer_provider.dart instead');
  }

  // Deprecated - customer_provider.dart kullanın
  Future<void> addCustomer(customer_model.Customer customer) async {
    throw UnimplementedError('Use customer_provider.dart instead');
  }

  // Deprecated
  Future<void> updateBalance(String customerId, double amount) async {
    throw UnimplementedError('Use customer_provider.dart instead');
  }
}
