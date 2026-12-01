// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

void main() {
  runApp(const HapiTashApp());
}

class HapiTashColors {
  static const navy = Color(0xFF102B63);
  static const royal = Color(0xFF1757D5);
  static const royalDark = Color(0xFF123F9D);
  static const aqua = Color(0xFF28C9D5);
  static const aquaLight = Color(0xFFE5FAFC);
  static const gold = Color(0xFFE5B84B);
  static const background = Color(0xFFF3F7FF);
  static const surface = Colors.white;
  static const text = Color(0xFF172B4D);
  static const muted = Color(0xFF75849B);
  static const line = Color(0xFFE5ECF6);
}

class HapiTashApp extends StatelessWidget {
  const HapiTashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hapi Tash',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: HapiTashColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: HapiTashColors.royal,
          primary: HapiTashColors.royal,
          secondary: HapiTashColors.aqua,
          surface: HapiTashColors.surface,
        ),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: HapiTashColors.background,
          foregroundColor: HapiTashColors.text,
          elevation: 0,
          centerTitle: false,
        ),
      ),
      home: const HapiTashMainScreen(),
    );
  }
}

class HapiTashMainScreen extends StatefulWidget {
  const HapiTashMainScreen({super.key});

  @override
  State<HapiTashMainScreen> createState() => _HapiTashMainScreenState();
}

class _HapiTashMainScreenState extends State<HapiTashMainScreen> {
  int selectedIndex = 0;

  final List<Widget> pages = const [
    HomePage(),
    RoomPage(),
    GamePage(),
    WalletPage(),
    FriendPage(),
    ProfilePage(),
  ];

  final List<NavigationDestination> destinations = const [
    NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
    NavigationDestination(icon: Icon(Icons.mic_none_rounded), selectedIcon: Icon(Icons.mic_rounded), label: 'Room'),
    NavigationDestination(icon: Icon(Icons.style_outlined), selectedIcon: Icon(Icons.style_rounded), label: 'Game'),
    NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet_rounded), label: 'Wallet'),
    NavigationDestination(icon: Icon(Icons.people_alt_outlined), selectedIcon: Icon(Icons.people_alt_rounded), label: 'Friend'),
    NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        height: 72,
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => setState(() => selectedIndex = index),
        backgroundColor: Colors.white,
        indicatorColor: HapiTashColors.aquaLight,
        surfaceTintColor: Colors.white,
        destinations: destinations,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
    );
  }
}

class PageShell extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final List<Widget> actions;

  const PageShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [HapiTashColors.royal, HapiTashColors.aqua],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(Icons.diamond_rounded, color: Colors.white, size: 25),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title.toUpperCase(), style: const TextStyle(color: HapiTashColors.navy, fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
                      const SizedBox(height: 3),
                      Text(subtitle, style: const TextStyle(color: HapiTashColors.muted, fontSize: 12, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
                ...actions,
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class AppActionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const AppActionButton({super.key, required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(width: 42, height: 42, child: Icon(icon, color: HapiTashColors.navy, size: 20)),
        ),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageShell(
      title: 'Hapi Tash',
      subtitle: 'Home',
      actions: const [AppActionButton(icon: Icons.notifications_none_rounded), AppActionButton(icon: Icons.mail_outline_rounded)],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(25),
              gradient: const LinearGradient(colors: [HapiTashColors.royal, HapiTashColors.royalDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
              boxShadow: [BoxShadow(color: HapiTashColors.royal.withOpacity(.18), blurRadius: 22, offset: const Offset(0, 10))],
            ),
            child: Stack(
              children: [
                const Positioned(right: 2, top: 4, child: Icon(Icons.auto_awesome_rounded, size: 90, color: Color(0x3328C9D5))),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(.16), borderRadius: BorderRadius.circular(30)),
                      child: const Text('WELCOME TO YOUR WORLD', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                    ),
                    const SizedBox(height: 20),
                    const Text('Play. Connect.\nHave a great time.', style: TextStyle(color: Colors.white, fontSize: 27, height: 1.18, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 10),
                    Text('Meet friends, join rooms and play together.', style: TextStyle(color: Colors.white.withOpacity(.78), fontSize: 13)),
                    const SizedBox(height: 20),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: HapiTashColors.aqua, foregroundColor: HapiTashColors.navy, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                      onPressed: () {},
                      child: const Text('Explore Hapi Tash', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          const SectionHeading(title: 'Your spaces', subtitle: 'Choose where you want to spend time'),
          const SizedBox(height: 14),
          const Row(
            children: [
              Expanded(child: SpaceCard(icon: Icons.mic_rounded, title: 'Live Rooms', detail: 'Meet & talk', tint: HapiTashColors.aquaLight, iconColor: HapiTashColors.royal)),
              SizedBox(width: 12),
              Expanded(child: SpaceCard(icon: Icons.style_rounded, title: 'Games', detail: 'Play together', tint: Color(0xFFEAF0FF), iconColor: HapiTashColors.royal)),
            ],
          ),
          const SizedBox(height: 25),
          const SectionHeading(title: 'Discover', subtitle: 'More ways to enjoy Hapi Tash'),
          const SizedBox(height: 14),
          const FeatureRow(icon: Icons.people_alt_rounded, title: 'Find your people', detail: 'Connect with friends and communities'),
          const FeatureRow(icon: Icons.emoji_events_rounded, title: 'Play and level up', detail: 'Enjoy games and celebrate achievements'),
        ],
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;
  const SectionHeading({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: HapiTashColors.navy, fontSize: 18, fontWeight: FontWeight.w900)),
      const SizedBox(height: 4),
      Text(subtitle, style: const TextStyle(color: HapiTashColors.muted, fontSize: 12)),
    ]);
  }
}

class SpaceCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final Color tint;
  final Color iconColor;
  const SpaceCard({super.key, required this.icon, required this.title, required this.detail, required this.tint, required this.iconColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: HapiTashColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 44, height: 44, decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: iconColor)),
        const SizedBox(height: 14),
        Text(title, style: const TextStyle(color: HapiTashColors.navy, fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 4),
        Text(detail, style: const TextStyle(color: HapiTashColors.muted, fontSize: 12)),
      ]),
    );
  }
}

class FeatureRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  const FeatureRow({super.key, required this.icon, required this.title, required this.detail});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: HapiTashColors.line)),
      child: Row(children: [
        Container(width: 42, height: 42, decoration: BoxDecoration(color: HapiTashColors.aquaLight, borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: HapiTashColors.royal)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: HapiTashColors.navy, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(detail, style: const TextStyle(color: HapiTashColors.muted, fontSize: 12)),
        ])),
        const Icon(Icons.chevron_right_rounded, color: HapiTashColors.muted),
      ]),
    );
  }
}

class RoomPage extends StatelessWidget {
  const RoomPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageShell(
      title: 'Live Rooms',
      subtitle: 'Talk, listen and connect',
      actions: const [AppActionButton(icon: Icons.search_rounded), AppActionButton(icon: Icons.add_rounded)],
      child: ListView(padding: const EdgeInsets.all(20), children: [
        const BlueBanner(icon: Icons.mic_rounded, title: 'Find your room', subtitle: 'Join conversations and meet people from around the world.'),
        const SizedBox(height: 22),
        const SectionHeading(title: 'Featured rooms', subtitle: 'Rooms you may enjoy'),
        const SizedBox(height: 12),
        const RoomTile(name: 'Friends Lounge', host: 'Hosted by Hapi Community', listeners: '128 listening', color: HapiTashColors.royal),
        const RoomTile(name: 'Tash & Chill', host: 'Hosted by Game Night', listeners: '86 listening', color: HapiTashColors.aqua),
        const RoomTile(name: 'New Friends', host: 'Hosted by Social Club', listeners: '54 listening', color: HapiTashColors.royalDark),
      ]),
    );
  }
}

class RoomTile extends StatelessWidget {
  final String name;
  final String host;
  final String listeners;
  final Color color;
  const RoomTile({super.key, required this.name, required this.host, required this.listeners, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(19), border: Border.all(color: HapiTashColors.line)),
      child: Row(children: [
        Container(width: 52, height: 52, decoration: BoxDecoration(gradient: LinearGradient(colors: [color, HapiTashColors.aqua]), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.headset_mic_rounded, color: Colors.white)),
        const SizedBox(width: 13),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(color: HapiTashColors.navy, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(host, style: const TextStyle(color: HapiTashColors.muted, fontSize: 11)),
          const SizedBox(height: 5),
          Text(listeners, style: const TextStyle(color: HapiTashColors.royal, fontSize: 11, fontWeight: FontWeight.w700)),
        ])),
        const Icon(Icons.arrow_forward_ios_rounded, size: 15, color: HapiTashColors.muted),
      ]),
    );
  }
}

class GamePage extends StatelessWidget {
  const GamePage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageShell(
      title: 'Games',
      subtitle: 'Play together, have fun',
      actions: const [AppActionButton(icon: Icons.emoji_events_outlined)],
      child: ListView(padding: const EdgeInsets.all(20), children: [
        const BlueBanner(icon: Icons.style_rounded, title: 'Game time starts here', subtitle: 'Choose a game and invite your friends to play.'),
        const SizedBox(height: 22),
        const SectionHeading(title: 'Popular games', subtitle: 'More games will be added soon'),
        const SizedBox(height: 12),
        const GameTile(icon: Icons.style_rounded, title: 'Tash Game', detail: 'Classic card table experience', tag: 'COMING SOON'),
        const GameTile(icon: Icons.grid_view_rounded, title: 'Quick Match', detail: 'Fast games with friends', tag: 'COMING SOON'),
        const GameTile(icon: Icons.emoji_events_rounded, title: 'Challenges', detail: 'Play and achieve milestones', tag: 'COMING SOON'),
      ]),
    );
  }
}

class GameTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final String tag;
  const GameTile({super.key, required this.icon, required this.title, required this.detail, required this.tag});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(19), border: Border.all(color: HapiTashColors.line)),
      child: Row(children: [
        Container(width: 52, height: 52, decoration: BoxDecoration(color: HapiTashColors.aquaLight, borderRadius: BorderRadius.circular(16)), child: Icon(icon, color: HapiTashColors.royal, size: 27)),
        const SizedBox(width: 13),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: HapiTashColors.navy, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(detail, style: const TextStyle(color: HapiTashColors.muted, fontSize: 11)),
        ])),
        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), decoration: BoxDecoration(color: const Color(0xFFEAF0FF), borderRadius: BorderRadius.circular(8)), child: Text(tag, style: const TextStyle(color: HapiTashColors.royal, fontSize: 8, fontWeight: FontWeight.w900))),
      ]),
    );
  }
}

class WalletPage extends StatelessWidget {
  const WalletPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageShell(
      title: 'Wallet',
      subtitle: 'Your Hapi Tash balance',
      actions: const [AppActionButton(icon: Icons.history_rounded)],
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [HapiTashColors.royal, HapiTashColors.royalDark]), borderRadius: BorderRadius.circular(24), boxShadow: [BoxShadow(color: HapiTashColors.royal.withOpacity(.16), blurRadius: 20, offset: const Offset(0, 9))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('YOUR BALANCE', style: TextStyle(color: Colors.white.withOpacity(.75), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
            const SizedBox(height: 10),
            const Text('0', style: TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w900)),
            const Text('Coins', style: TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 18),
            Row(children: [
              const Icon(Icons.diamond_rounded, color: HapiTashColors.aqua, size: 22),
              const SizedBox(width: 8),
              const Text('0 Diamonds', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              const Spacer(),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: HapiTashColors.gold, borderRadius: BorderRadius.circular(10)), child: const Text('Coming soon', style: TextStyle(color: HapiTashColors.navy, fontSize: 10, fontWeight: FontWeight.w900))),
            ]),
          ]),
        ),
        const SizedBox(height: 22),
        const SectionHeading(title: 'Wallet activity', subtitle: 'Your recent transactions will appear here'),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(19), border: Border.all(color: HapiTashColors.line)), child: const Column(children: [
          Icon(Icons.receipt_long_rounded, color: HapiTashColors.aqua, size: 38),
          SizedBox(height: 10),
          Text('No activity yet', style: TextStyle(color: HapiTashColors.navy, fontWeight: FontWeight.w800)),
          SizedBox(height: 4),
          Text('Your wallet history will show here.', style: TextStyle(color: HapiTashColors.muted, fontSize: 12)),
        ])),
      ]),
    );
  }
}

class FriendPage extends StatelessWidget {
  const FriendPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageShell(
      title: 'Friends',
      subtitle: 'Your people, your community',
      actions: const [AppActionButton(icon: Icons.search_rounded), AppActionButton(icon: Icons.person_add_alt_1_rounded)],
      child: ListView(padding: const EdgeInsets.all(20), children: [
        const BlueBanner(icon: Icons.people_alt_rounded, title: 'Grow your circle', subtitle: 'Find friends and make every game more fun.'),
        const SizedBox(height: 22),
        const SectionHeading(title: 'Your friends', subtitle: 'Your friend list will appear here'),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.all(25), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(19), border: Border.all(color: HapiTashColors.line)), child: const Column(children: [
          Icon(Icons.group_add_rounded, color: HapiTashColors.royal, size: 42),
          SizedBox(height: 10),
          Text('No friends yet', style: TextStyle(color: HapiTashColors.navy, fontWeight: FontWeight.w900)),
          SizedBox(height: 5),
          Text('When you connect with people, they will appear here.', textAlign: TextAlign.center, style: TextStyle(color: HapiTashColors.muted, fontSize: 12)),
        ])),
      ]),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageShell(
      title: 'My Profile',
      subtitle: 'Your Hapi Tash identity',
      actions: const [AppActionButton(icon: Icons.settings_outlined)],
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: HapiTashColors.line)),
          child: Column(children: [
            Container(width: 82, height: 82, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [HapiTashColors.royal, HapiTashColors.aqua])), child: const Icon(Icons.person_rounded, color: Colors.white, size: 42)),
            const SizedBox(height: 12),
            const Text('Hapi Tash User', style: TextStyle(color: HapiTashColors.navy, fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            const Text('Your profile details will appear here', style: TextStyle(color: HapiTashColors.muted, fontSize: 12)),
            const SizedBox(height: 16),
            Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8), decoration: BoxDecoration(color: HapiTashColors.aquaLight, borderRadius: BorderRadius.circular(10)), child: const Text('USER ID  •  — — — — — —', style: TextStyle(color: HapiTashColors.royal, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: .5))),
          ]),
        ),
        const SizedBox(height: 20),
        const SectionHeading(title: 'Account', subtitle: 'Manage your profile and preferences'),
        const SizedBox(height: 10),
        const ProfileOption(icon: Icons.edit_outlined, title: 'Edit profile'),
        const ProfileOption(icon: Icons.verified_user_outlined, title: 'VIP & decorations'),
        const ProfileOption(icon: Icons.settings_outlined, title: 'Settings'),
      ]),
    );
  }
}

class ProfileOption extends StatelessWidget {
  final IconData icon;
  final String title;
  const ProfileOption({super.key, required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: HapiTashColors.line)),
      child: Row(children: [
        Icon(icon, color: HapiTashColors.royal, size: 21),
        const SizedBox(width: 12),
        Expanded(child: Text(title, style: const TextStyle(color: HapiTashColors.navy, fontWeight: FontWeight.w700))),
        const Icon(Icons.chevron_right_rounded, color: HapiTashColors.muted),
      ]),
    );
  }
}

class BlueBanner extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const BlueBanner({super.key, required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [HapiTashColors.royal, HapiTashColors.royalDark]), borderRadius: BorderRadius.circular(22)),
      child: Row(children: [
        Container(width: 50, height: 50, decoration: BoxDecoration(color: Colors.white.withOpacity(.15), borderRadius: BorderRadius.circular(15)), child: Icon(icon, color: Colors.white, size: 27)),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          Text(subtitle, style: TextStyle(color: Colors.white.withOpacity(.78), fontSize: 11, height: 1.4)),
        ])),
      ]),
    );
  }
}
