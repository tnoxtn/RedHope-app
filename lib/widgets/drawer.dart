import 'package:flutter/material.dart';
import 'package:redhope/core/size.dart';
import 'package:redhope/core/theme.dart';
import 'package:redhope/services/auth_service.dart';

class DrawerMenu extends StatelessWidget {
  final Map<String, dynamic>? userData;

  const DrawerMenu({super.key, this.userData});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final s = S.of(context);

    final String name = userData?['fullName'] ?? userData?['displayName'] ?? 'User';
    final String email = userData?['email'] ?? 'No email';
    final String phone = userData?['phone'] ?? 'No number';

    return Drawer(
      backgroundColor: colors.onPrimary, // single modern color
      shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.zero, // makes it sharp
  ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile section
            Padding(
              padding: EdgeInsets.all(s.pad(0.05)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  
                  SizedBox(height: s.hp(0.02)),
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: s.sp(0.037),
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                      fontFamily: "SGR"
                    ),
                  ),
                  SizedBox(height: s.hp(0.01)),
                  Text(
                    phone,
                    style: TextStyle(
                      fontSize: s.sp(0.025),
                      color: colors.text.withOpacity(0.85),
                      fontFamily: "SGR"
                    ),
                  ),
                  Text(
                    email,
                    style: TextStyle(
                      fontSize: s.sp(0.025),
                      color: colors.text.withOpacity(0.85),
                      fontFamily: "SGR"
                    ),
                  ),
                ],
              ),
            ),

            const Spacer(),

            // Logout button at bottom
            Padding(
              padding: EdgeInsets.all(s.pad(0.05)),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(s.rad(0.03)),
                ),
                tileColor: colors.primary.withOpacity(0.8),
                leading: Icon(Icons.logout, color: colors.onPrimary),
                title: Text(
                  "Logout",
                  style: TextStyle(
                    color: colors.onPrimary,
                    fontSize: s.sp(0.024),
                    fontWeight: FontWeight.w600,
                    fontFamily: "SGR"
                  ),
                ),
                onTap: () {
                  AuthService().signOut();
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
