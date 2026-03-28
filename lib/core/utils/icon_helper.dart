import 'package:flutter/material.dart';

class IconHelper {
  static IconData getIcon(String? iconName) {
    switch (iconName) {
      case 'apple':
        return Icons.apple;
      case 'beverage':
        return Icons.local_drink;
      case 'bread':
        return Icons.bakery_dining;
      case 'snack':
        return Icons.fastfood;
      case 'cleaning':
        return Icons.cleaning_services;
      case 'meat':
        return Icons.kebab_dining;
      case 'dairy':
        return Icons.egg_alt;
      default:
        return Icons.category_rounded; // İkon yoksa bunu basar
    }
  }
}
