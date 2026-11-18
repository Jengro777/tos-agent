import 'merchant_product.dart';

class MerchantCatalog {
  const MerchantCatalog({required this.categories, required this.brands});

  final List<MerchantCategory> categories;
  final List<MerchantBrand> brands;
}
