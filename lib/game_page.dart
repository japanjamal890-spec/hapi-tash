
import 'package:flutter/material.dart';

class HapiGamePage extends StatelessWidget {
  const HapiGamePage({super.key});

  static const double _visibleImageFraction = 0.89;

  void openGame(BuildContext context, String name) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: const Color(0xFF08284D),
          appBar: AppBar(
            title: Text(name),
            backgroundColor: const Color(0xFF075B9F),
          ),
          body: const Center(
            child: Text(
              'Game Lobby',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void openShop(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF063D28),
        title: const Text(
          'Shop',
          style: TextStyle(
            color: Color(0xFFFFD166),
          ),
        ),
        content: const Text(
          'Shop is coming soon.',
          style: TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('CLOSE'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF061B3A),
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;

            Widget gameArea(
              String name,
              double x,
              double y,
              double w,
              double h,
            ) {
              return Positioned(
                left: width * x,
                top: height * y / _visibleImageFraction,
                width: width * w,
                height: height * h / _visibleImageFraction,
                child: Semantics(
                  button: true,
                  label: name,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => openGame(context, name),
                    ),
                  ),
                ),
              );
            }

            return SizedBox(
              width: width,
              height: height,
              child: ClipRect(
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      top: 0,
                      width: width,
                      height: height / _visibleImageFraction,
                      child: Image.asset(
                        'assets/game/game_background.png',
                        fit: BoxFit.fill,
                        alignment: Alignment.topCenter,
                      ),
                    ),

                    gameArea(
                      '2 Players',
                      0.06,
                      0.414,
                      0.43,
                      0.19,
                    ),

                    gameArea(
                      'Team',
                      0.51,
                      0.414,
                      0.43,
                      0.19,
                    ),

                    gameArea(
                      '4 Players',
                      0.015,
                      0.63,
                      0.32,
                      0.19,
                    ),

                    gameArea(
                      'Private',
                      0.35,
                      0.63,
                      0.30,
                      0.19,
                    ),

                    gameArea(
                      'Tournament',
                      0.665,
                      0.63,
                      0.32,
                      0.19,
                    ),

                    Positioned(
                      top: 8,
                      right: 8,
                      child: Material(
                        color: const Color(0xFF07552E),
                        shape: const CircleBorder(
                          side: BorderSide(
                            color: Color(0xFFFFD166),
                            width: 2,
                          ),
                        ),
                        child: IconButton(
                          tooltip: 'Shop',
                          onPressed: () => openShop(context),
                          icon: const Icon(
                            Icons.shopping_cart_rounded,
                            color: Color(0xFFFFD166),
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
