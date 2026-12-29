import 'package:flutter/material.dart';

class HapiGamePage extends StatelessWidget {
  const HapiGamePage({super.key});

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

  Widget gameBox(
    BuildContext context,
    String name,
    IconData icon, {
    bool large = false,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => openGame(context, name),
        child: Container(
          height: large ? 210 : 115,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF1689D4),
                Color(0xFF073B76),
                Color(0xFF041B3D),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFFFC857),
              width: 2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Colors.black38,
                blurRadius: 10,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: const Color(0xFFFFD36A),
                size: large ? 76 : 38,
              ),
              const SizedBox(height: 10),
              Text(
                name,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: large ? 20 : 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF08284D),
      appBar: AppBar(
        title: const Text('Hapi Tash Games'),
        centerTitle: true,
        backgroundColor: const Color(0xFF075B9F),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          14, 6, 14, 14,
        ),
        child: Column(
          children: [
            Row(
              children: [
                gameBox(
                  context,
                  '2 Players',
                  Icons.style_rounded,
                  large: true,
                ),
                const SizedBox(width: 12),
                gameBox(
                  context,
                  'Team',
                  Icons.groups_rounded,
                  large: true,
                ),
              ],
            ),

            const SizedBox(height: 32),

            Row(
              children: [
                gameBox(
                  context,
                  '4 Players',
                  Icons.people_rounded,
                ),
                const SizedBox(width: 8),
                gameBox(
                  context,
                  'Private',
                  Icons.lock_rounded,
                ),
                const SizedBox(width: 8),
                gameBox(
                  context,
                  'Tournament',
                  Icons.emoji_events_rounded,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
