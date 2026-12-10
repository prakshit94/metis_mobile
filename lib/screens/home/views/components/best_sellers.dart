import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:metis_mobile/components/product/product_card.dart';
import 'package:metis_mobile/providers/product_provider.dart';

import '../../../../constants.dart';
import '../../../../route/route_constants.dart';

class BestSellers extends StatelessWidget {
  const BestSellers({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ProductProvider>(
      builder: (context, productProvider, child) {
        final products = productProvider.products.reversed
            .toList(); // just to differentiate from popular
        if (productProvider.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (products.isEmpty) {
          return const SizedBox();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: defaultPadding / 2),
            Padding(
              padding: const EdgeInsets.all(defaultPadding),
              child: Text(
                "Best sellers",
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            SizedBox(
              height: 220,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: products.length > 5 ? 5 : products.length,
                itemBuilder: (context, index) {
                  final p = products[index];
                  final isLast =
                      index == (products.length > 5 ? 4 : products.length - 1);
                  return Padding(
                    padding: EdgeInsets.only(
                      left: defaultPadding,
                      right: isLast ? defaultPadding : 0,
                    ),
                    child: ProductCard(
                      image: p.imageUrl,
                      brandName: p.brand?.name ?? '',
                      title: p.name,
                      price: p.mrp,
                      priceAfetDiscount: p.sellingPrice,
                      dicountpercent: p.defaultDiscount.toInt(),
                      press: () {
                        Navigator.pushNamed(
                          context,
                          productDetailsScreenRoute,
                          arguments: index.isEven,
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
