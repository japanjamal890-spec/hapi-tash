import 'package:flutter/material.dart';

class HapiWalletPage extends StatelessWidget {
  final VoidCallback onBack;

  const HapiWalletPage({
    super.key,
    required this.onBack,
  });

  static const prices = [
    '0.99', '2.99', '8.99',
    '18.99', '39.99', '69.99',
  ];

  static const diamonds = [
    '4,000', '15.0K', '33.0K',
    '63.0K', '155.0K', '250.0K',
  ];

  static const chips = [
    '15.0K', '150.0K', '1.7M',
    '2.10M', '5.6M', '12.10M',
  ];

  void showPack(
    BuildContext context,
    String name,
    int index,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF06265C),
        title: Text(
          name,
          style: const TextStyle(
            color: Colors.amber,
          ),
        ),
        content: Text(
          'Price: USD ${prices[index]}\n'
          'Purchase coming soon.',
          style: const TextStyle(
            color: Colors.white,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('CLOSE'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF05245A),
      body: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            final h = box.maxHeight;

            Widget tapArea(
              double x,
              double y,
              double width,
              double height,
              VoidCallback action,
            ) {
              return Positioned(
                left: w * x,
                top: h * y,
                width: w * width,
                height: h * height,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: action,
                  child: const SizedBox.expand(),
                ),
              );
            }

            return Stack(
              fit: StackFit.expand,
              children: [
                // Full page wallet background
                Positioned.fill(
                  child: Image.asset(
                    'assets/wallet/wallet_background.png',
                    fit: BoxFit.fill,
                    alignment: Alignment.center,
                    filterQuality: FilterQuality.high,
                  ),
                ),

                // Back button
                tapArea(
                  0.01, 0.01, 0.12, 0.11,
                  onBack,
                ),

                // Diamond packs
                for (int i = 0; i < 6; i++)
                  tapArea(
                    0.04 + (i % 3) * 0.32,
                    0.23 + (i ~/ 3) * 0.195,
                    0.30,
                    0.18,
                    () => showPack(
                      context,
                      '${diamonds[i]} Diamonds',
                      i,
                    ),
                  ),

                // Chip packs
                for (int i = 0; i < 6; i++)
                  tapArea(
                    0.04 + (i % 3) * 0.32,
                    0.625 + (i ~/ 3) * 0.18,
                    0.30,
                    0.17,
                    () => showPack(
                      context,
                      '${chips[i]} Chips',
                      i,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
