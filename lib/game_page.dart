
import 'dart:math' as math;
import 'package:flutter/material.dart';

class HapiGamePage extends StatelessWidget {
  const HapiGamePage({super.key});

  static const double _sourceWidth = 864;
  static const double _sourceHeight = 1536;

  // Bottom navigation in the PNG is cropped.
  static const double _visibleHeight = 1350;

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
          style: TextStyle(color: Color(0xFFFFD166)),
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
      backgroundColor: const Color(0xFF001B43),
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final imageWidth = math.min(
              constraints.maxWidth,
              constraints.maxHeight * _sourceWidth / _visibleHeight,
            );

            final imageHeight =
                imageWidth * _visibleHeight / _sourceWidth;

            final fullImageHeight =
                imageWidth * _sourceHeight / _sourceWidth;

            Widget hotspot(
              double x,
              double y,
              double w,
              double h,
              VoidCallback onTap,
            ) {
              return Positioned(
                left: imageWidth * x / _sourceWidth,
                top: imageWidth * y / _sourceWidth,
                width: imageWidth * w / _sourceWidth,
                height: imageWidth * h / _sourceWidth,
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap,
                    child: const SizedBox.expand(),
                  ),
                ),
              );
            }

            return Center(
              child: SizedBox(
                width: imageWidth,
                height: imageHeight,
                child: ClipRect(
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned(
                        left: 0,
                        top: 0,
                        width: imageWidth,
                        height: fullImageHeight,
                        child: Image.asset(
                          'assets/game/game_background.png',
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.high,
                        ),
                      ),

                      // Shop cart already exists in the PNG.
                      // This is only its invisible tap area.
                      hotspot(
                        735, 25, 112, 120,
                        () => openShop(context),
                      ),

                      hotspot(
                        28, 600, 405, 285,
                        () => openGame(context, '2 Players'),
                      ),

                      hotspot(
                        433, 600, 411, 285,
                        () => openGame(context, 'Team'),
                      ),

                      hotspot(
                        14, 907, 280, 278,
                        () => openGame(context, '4 Players'),
                      ),

                      hotspot(
                        297, 907, 270, 278,
                        () => openGame(context, 'Private'),
                      ),

                      hotspot(
                        574, 907, 279, 278,
                        () => openGame(context, 'Tournament'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
