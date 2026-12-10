import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:metis_mobile/route/route_constants.dart';
import 'package:metis_mobile/providers/product_provider.dart';

import '/components/Banner/M/banner_m_with_counter.dart';
import '../../../../components/product/product_card.dart';
import '../../../../constants.dart';

class FlashSale extends StatelessWidget {
  const FlashSale({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ProductProvider>(
      builder: (context, productProvider, child) {
        // Just slice some products for the flash sale section
        final products = productProvider.products
            .where((p) => p.defaultDiscount > 0)
            .toList();
        if (products.isEmpty) {
          return const SizedBox();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BannerMWithCounter(
              duration: const Duration(hours: 8),
              text: "Super Flash Sale \n50% Off",
              press: () {},
            ),
            const SizedBox(height: defaultPadding / 2),
            Padding(
              padding: const EdgeInsets.all(defaultPadding),
              child: Text(
                "Flash sale",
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
