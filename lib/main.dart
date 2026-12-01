// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

void main() {
  runApp(const HapiTashApp());
}

const Color royalBlue = Color(0xFF155EEF);
const Color deepBlue = Color(0xFF102A56);
const Color aqua = Color(0xFF38D9E6);
const Color softBackground = Color(0xFFF4F8FF);
const Color gold = Color(0xFFFFC857);

class HapiTashApp extends StatelessWidget {
  const HapiTashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hapi Tash',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: softBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: royalBlue,
          primary: royalBlue,
          secondary: aqua,
          surface: Colors.white,
        ),
        fontFamily: 'Roboto',
      ),
      home: const MainScreen(),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int selectedIndex = 0;

  static const List<_PageInfo> pages = [
    _PageInfo('Home', Icons.home_rounded),
    _PageInfo('Room', Icons.mic_rounded),
    _PageInfo('Game', Icons.style_rounded),
    _PageInfo('Wallet', Icons.account_balance_wallet_rounded),
    _PageInfo('Friend', Icons.people_alt_rounded),
    _PageInfo('Profile', Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final page = pages[selectedIndex];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(title: page.title),
            Expanded(
              child: selectedIndex == 0
                  ? const _HomeFoundation()
                  : _EmptyFoundation(
                      title: page.title,
                      icon: page.icon,
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _BottomNavigation(
        selectedIndex: selectedIndex,
        onSelect: (index) => setState(() => selectedIndex = index),
      ),
    );
  }
}

class _PageInfo {
  final String title;
  final IconData icon;
  const _PageInfo(this.title, this.icon);
}

class _TopBar extends StatelessWidget {
  final String title;
  const _TopBar({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: Row(
        children: [
          Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [royalBlue, aqua],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.diamond_rounded,
                color: Colors.white, size: 23),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'HAPI TASH',
                  style: TextStyle(
                    color: deepBlue,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.3,
                    fontSize: 17,
                  ),
                ),
                Text(
                  title,
                  style: TextStyle(
                    color: Colors.blueGrey.shade500,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          _roundAction(Icons.notifications_none_rounded),
          const SizedBox(width: 9),
          _roundAction(Icons.mail_outline_rounded),
        ],
      ),
    );
  }

  Widget _roundAction(IconData icon) {
    return Container(
      height: 39,
      width: 39,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFE6EDFA)),
      ),
      child: Icon(icon, color: deepBlue, size: 20),
    );
  }
}

class _HomeFoundation extends StatelessWidget {
  const _HomeFoundation();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(21),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            gradient: const LinearGradient(
              colors: [Color(0xFF155EEF), Color(0xFF123A91)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: royalBlue.withValues(alpha: 0.20),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -12,
                top: -18,
                child: Icon(Icons.auto_awesome,
                    size: 112, color: Colors.white.withValues(alpha: 0.10)),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('WELCOME TO YOUR WORLD',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w800,
                        )),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Play. Connect.\nHave a great time.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      height: 1.18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'Your Hapi Tash experience starts here.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 19),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
                    decoration: BoxDecoration(
                      color: aqua,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Text('Explore Hapi Tash',
                        style: TextStyle(
                          color: deepBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        )),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text('Your spaces',
            style: TextStyle(
              color: deepBlue,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            )),
        const SizedBox(height: 5),
        Text(
          'Choose a section from the navigation below.',
          style: TextStyle(color: Colors.blueGrey.shade500, fontSize: 12),
        ),
        const SizedBox(height: 15),
        const Row(
          children: [
            Expanded(
              child: _QuickTile(
                icon: Icons.mic_rounded,
                title: 'Live Rooms',
                subtitle: 'Meet & talk',
                tint: Color(0xFFE8F8FF),
                iconColor: Color(0xFF1599C7),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _QuickTile(
                icon: Icons.style_rounded,
                title: 'Games',
                subtitle: 'Play together',
                tint: Color(0xFFFFF5E2),
                iconColor: Color(0xFFE5A329),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color tint;
  final Color iconColor;

  const _QuickTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tint,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EEF8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 43,
            width: 43,
            decoration:
                BoxDecoration(color: tint, borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: iconColor, size: 23),
          ),
          const SizedBox(height: 13),
          Text(title,
              style: const TextStyle(
                  color: deepBlue, fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 3),
          Text(subtitle,
              style: TextStyle(color: Colors.blueGrey.shade500, fontSize: 10)),
        ],
      ),
    );
  }
}

class _EmptyFoundation extends StatelessWidget {
  final String title;
  final IconData icon;
  const _EmptyFoundation({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 82,
              width: 82,
              decoration: BoxDecoration(
                color: const Color(0xFFE7F1FF),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Icon(icon, color: royalBlue, size: 39),
            ),
            const SizedBox(height: 18),
            Text(title,
                style: const TextStyle(
                    color: deepBlue,
                    fontSize: 23,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 7),
            Text(
              '$title page foundation is ready.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.blueGrey.shade500, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomNavigation extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _BottomNavigation({
    required this.selectedIndex,
    required this.onSelect,
  });

  static const items = [
    _PageInfo('Home', Icons.home_rounded),
    _PageInfo('Room', Icons.mic_rounded),
    _PageInfo('Game', Icons.style_rounded),
    _PageInfo('Wallet', Icons.account_balance_wallet_rounded),
    _PageInfo('Friend', Icons.people_alt_rounded),
    _PageInfo('Profile', Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 9, 5, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFE8EEF8))),
        boxShadow: [
          BoxShadow(
            color: deepBlue.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: List.generate(items.length, (index) {
            final selected = selectedIndex == index;
            final item = items[index];
            return Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onSelect(index),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item.icon,
                        size: 22,
                        color: selected ? royalBlue : Colors.blueGrey.shade300,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.title,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight:
                              selected ? FontWeight.w900 : FontWeight.w600,
                          color:
                              selected ? royalBlue : Colors.blueGrey.shade400,
                        ),
                      ),
                      const SizedBox(height: 3),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 3,
                        width: selected ? 17 : 4,
                        decoration: BoxDecoration(
                          color: selected ? aqua : Colors.transparent,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
