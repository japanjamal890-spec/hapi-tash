import 'package:flutter/material.dart';

class HapiGamePage extends StatelessWidget {
  final String? photoUrl;
  final String chips;
  final String diamonds;
  final String myRank;
  final String worldRank;
  final VoidCallback? onSettings;

  const HapiGamePage({
    super.key,
    this.photoUrl,
    this.chips = '0',
    this.diamonds = '0',
    this.myRank = '-',
    this.worldRank = '-',
    this.onSettings,
  });

  static const double _sourceWidth = 864;
  static const double _sourceHeight = 1536;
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
      builder: (ctx) => AlertDialog(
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
            onPressed: () => Navigator.pop(ctx),
            child: const Text('CLOSE'),
          ),
        ],
      ),
    );
  }

  void openSettings(BuildContext context) {
    if (onSettings != null) {
      onSettings!();
      return;
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF06265C),
        title: const Text(
          'Settings',
          style: TextStyle(color: Colors.amber),
        ),
        content: const Text(
          'Game settings',
          style: TextStyle(color: Colors.white),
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

  BoxDecoration goldBox() {
    return BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF1769A4),
          Color(0xFF07366D),
          Color(0xFF03234D),
        ],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: const Color(0xFFE6B84D),
        width: 1.5,
      ),
      boxShadow: const [
        BoxShadow(
          color: Colors.black38,
          blurRadius: 5,
          offset: Offset(0, 3),
        ),
      ],
    );
  }

  Widget balanceBox(IconData icon, String amount) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: goldBox(),
      child: Row(
        children: [
          Icon(icon, color: Colors.amber, size: 23),
          const SizedBox(width: 4),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                amount,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget rankBox(
    String label,
    String number,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 6,
      ),
      decoration: goldBox(),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF104A80),
              border: Border.all(
                color: Colors.amber,
                width: 2,
              ),
            ),
            child: Icon(
              icon,
              color: Colors.amber,
              size: 23,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: Color(0xFFFFDA78),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '#$number',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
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
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;

            final headerHeight =
                (h * 0.12).clamp(58.0, 76.0).toDouble();

            final rankHeight =
                (h * 0.10).clamp(52.0, 68.0).toDouble();

            final topSpace = headerHeight + rankHeight + 12;
            final imageHeight = h - topSpace;

            Widget hotspot(
              double x,
              double y,
              double width,
              double height,
              VoidCallback onTap,
            ) {
              return Positioned(
                left: w * x / _sourceWidth,
                top: imageHeight * y / _visibleHeight,
                width: w * width / _sourceWidth,
                height: imageHeight * height / _visibleHeight,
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

            return Stack(
              children: [
                // Full page background
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFF0877B8),
                          Color(0xFF03285A),
                          Color(0xFF001B43),
                        ],
                      ),
                    ),
                  ),
                ),

                // Game PNG shifted down
                Positioned(
                  left: 0,
                  right: 0,
                  top: topSpace,
                  bottom: 0,
                  child: ClipRect(
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          top: 0,
                          width: w,
                          height: imageHeight *
                              _sourceHeight /
                              _visibleHeight,
                          child: Image.asset(
                            'assets/game/game_background.png',
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.high,
                          ),
                        ),

                        // Existing shop in PNG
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

                // Top bar: DP, chips, diamonds, settings
                Positioned(
                  left: 8,
                  right: 8,
                  top: 3,
                  height: headerHeight - 6,
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFFFD166),
                        ),
                        child: ClipOval(
                          child: photoUrl != null &&
                                  photoUrl!.isNotEmpty
                              ? Image.network(
                                  photoUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const Icon(Icons.person),
                                )
                              : const ColoredBox(
                                  color: Color(0xFF174A80),
                                  child: Icon(
                                    Icons.person,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: balanceBox(
                          Icons.monetization_on,
                          chips,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: balanceBox(
                          Icons.diamond,
                          diamonds,
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => openSettings(context),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: goldBox(),
                          child: const Icon(
                            Icons.settings,
                            color: Colors.amber,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Rank boxes directly above game PNG
                Positioned(
                  left: 8,
                  right: 8,
                  top: headerHeight,
                  height: rankHeight,
                  child: Row(
                    children: [
                      Expanded(
                        child: rankBox(
                          'My Rank',
                          myRank,
                          Icons.emoji_events,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: rankBox(
                          'World Rank',
                          worldRank,
                          Icons.public,
                        ),
                      ),
                    ],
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
