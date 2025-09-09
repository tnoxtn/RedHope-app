import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:redhope/core/size.dart';
import 'package:redhope/core/theme.dart';
import 'package:redhope/screens/pages/donate.dart';
import 'package:redhope/screens/pages/request.dart';

import 'package:redhope/services/auth_service.dart';
import 'package:redhope/tools/nav_helper.dart';
import 'package:redhope/widgets/drawer.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  Map<String, dynamic>? _userData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  // This function now correctly handles the loading and data fetching sequence.
  Future<void> _loadUserData() async {
    // 1. Await the result: The 'await' keyword pauses execution here
    //    until the getUserData() function is complete and returns the data.
    final data = await _authService.getUserData();

    // 2. Check if the widget is still mounted before updating the state.
    //    This prevents errors if the user navigates away quickly.
    if (mounted) {
      // 3. Update the state: This single call to setState rebuilds the widget.
      //    It sets the user data and tells the UI to stop showing the loading indicator.
      setState(() {
        _userData = data;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final colors = context.appColors;

    // This logic now robustly checks for the correct field 'fullName'.
    final String userName = _userData?['fullName'] ?? 'User';

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
  backgroundColor: colors.bg,
  elevation: 0,
  automaticallyImplyLeading: false,
  titleSpacing: s.wp(0.05), // left padding for title
  title: Text(
    'RedHope',
    style: TextStyle(
      color: colors.primary,
      fontSize: s.sp(0.058),
      fontWeight: FontWeight.w900,
      letterSpacing: 3,
      fontFamily: "DOTO",
    ),
  ),
  actions: [
  Padding(
    padding: EdgeInsets.only(right: s.wp(0.05)),
    child: Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.icon.withOpacity(0.1),
      ),
      child: Builder(
        builder: (context) => IconButton(
          icon: Icon(Icons.person, color: colors.icon, size: s.sp(0.04)),
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
      ),
    ),
  ),
],

),

      drawer: DrawerMenu(userData: _userData),
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: s.wp(0.05)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: s.hp(0.02)),
            // This condition correctly shows the loading spinner
            // while the data is being fetched.
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else
              Text(
                'Welcome\n$userName',
                style: TextStyle(
                  fontSize: s.sp(0.040),
                  color: colors.text,
                  fontFamily: "SGR",
                  height: 1.2
                ),
              ),
            SizedBox(height: s.hp(0.04)),
            GestureDetector(
              onTap: (){
                pushScreen(context, RequestPage());
              },
              child: _buildActionCard(
                s: s,
                colors: colors,
                title: 'Request\nFor Blood',
                icon: Icons.bloodtype_rounded,
                isPrimary: true,
              ),
            ),
            SizedBox(height: s.hp(0.025)),
            GestureDetector(
              onTap: () {
                pushScreen(context, DonatePage());
              },
              child: _buildActionCard(
                s: s,
                colors: colors,
                title: 'Donate\nBlood',
                icon: Icons.favorite_rounded,
                isPrimary: false,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required S s,
    required AppPalette colors,
    required String title,
    required IconData icon,
    required bool isPrimary,
  }) {
    return Container(
      height: s.h*0.2,
     padding: EdgeInsets.symmetric(
  horizontal: s.pad(0.04), // horizontal padding
  vertical: s.pad(0.03),     // vertical padding
),

      decoration: BoxDecoration(
        color: isPrimary ? colors.textFieldBG : colors.bg,
        borderRadius: BorderRadius.circular(s.rad(0.04)),
        border: isPrimary ? null : Border.all(color: colors.stroke.withOpacity(0.2)),
        boxShadow: [
          //  if(!isPrimary)
            BoxShadow(
              color: colors.text.withOpacity(0.05),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
        ]
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: s.sp(0.045),
              fontFamily: "SGR",
              height: 1.1,
              color: colors.text,
            ),
          ),
          FaIcon(
            icon,
            size: s.sp(0.05),
            color: isPrimary ? colors.primary : colors.textMuted,
          ),
        ],
      ),
    );
  }
}

