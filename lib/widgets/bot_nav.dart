import 'package:flutter/material.dart';
import 'package:redhope/core/size.dart';
import 'package:redhope/core/theme.dart';
import 'package:redhope/screens/pages/history.dart';
import 'package:redhope/screens/pages/homepage.dart';
import 'package:redhope/screens/pages/mapscreen.dart';

class BotNav extends StatefulWidget {
  const BotNav({super.key});

  @override
  State<BotNav> createState() => _BotNavState();
}

class _BotNavState extends State<BotNav> {
  int _selectedIndex = 0;

  static const List<Widget> _pages = <Widget>[
    HomeScreen(),
    HistoryPage(),
    MapPage(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final s = S.of(context);

    return Scaffold(
      body: Center(
        child: _pages.elementAt(_selectedIndex),
      ),
      bottomNavigationBar: Container(
        // margin: EdgeInsets.all(s.pad(0.015)),
        decoration: BoxDecoration(
          color: colors.bg,
          borderRadius: BorderRadius.circular(s.rad(0.00)), //corners
          boxShadow: [
            BoxShadow(
              color: colors.text.withOpacity(0.1),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(s.rad(0.05)),
          child: BottomNavigationBar(
            items: <BottomNavigationBarItem>[
              _buildNavItem(
                s: s,
                colors: colors,
                iconData: Icons.home_outlined,
                activeIconData: Icons.home,
                label: 'Home',
                isSelected: _selectedIndex == 0,
              ),
              _buildNavItem(
                s: s,
                colors: colors,
                iconData: Icons.bookmark_border_rounded ,
                activeIconData: Icons.bookmark,
                label: 'History',
                isSelected: _selectedIndex == 1,
              ),
              _buildNavItem(
                s: s,
                colors: colors,
                iconData: Icons.location_on_outlined,
                activeIconData: Icons.location_on,
                label: 'Map',
                isSelected: _selectedIndex == 2,
              ),
            ],
            currentIndex: _selectedIndex,
            selectedItemColor: colors.primary,
            unselectedItemColor: colors.textMuted,
            onTap: _onItemTapped,
            showSelectedLabels: false,
            showUnselectedLabels: false,
            backgroundColor: colors.bg,
            elevation: 0,
            type: BottomNavigationBarType.fixed,
          ),
        ),
      ),
    );
  }

  BottomNavigationBarItem _buildNavItem({
    required S s,
    required AppPalette colors,
    required IconData iconData,
    required IconData activeIconData,
    required String label,
    required bool isSelected,
  }) {
    return BottomNavigationBarItem(
      icon: Icon(iconData, size: s.sp(0.035)),
      activeIcon: Container(
        padding: EdgeInsets.symmetric(
          horizontal: s.wp(0.04),
          vertical: s.hp(0.012),
        ),
        decoration: BoxDecoration(
          color: colors.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(s.rad(0.04)),
        
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(activeIconData, size: s.sp(0.03)),
            SizedBox(width: s.wp(0.018)),
            Text(
              label,
              style: TextStyle(
                fontSize: s.sp(0.02),
                fontWeight: FontWeight.w600,
                color: colors.primary,
                fontFamily: "POP"
              ),
            ),
          ],
        ),
      ),
      label: '', // Label is handled inside the activeIcon
    );
  }
}

