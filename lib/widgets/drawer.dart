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
final String? photoUrl = userData?['photoURL'];

    return Drawer(
      backgroundColor: colors.bg,

      shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.zero, // Remove curves
  ),
  
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          UserAccountsDrawerHeader(
            accountName: Text(
              name,
              style: TextStyle(
                fontSize: s.sp(0.025),
                fontWeight: FontWeight.bold,
                color: colors.onPrimary,
              ),
            ),
            accountEmail: Text(
              email,
              style: TextStyle(
                fontSize: s.sp(0.018),
                color: colors.onPrimary.withOpacity(0.9),
              ),
            ),
            currentAccountPicture: CircleAvatar(
              backgroundColor: colors.onPrimary,
              backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
              child: photoUrl == null
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'U',
                      style: TextStyle(
                        fontSize: s.sp(0.04),
                        color: colors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            decoration: BoxDecoration(
              color: colors.primary,
            ),
          ),
          ListTile(
            leading: Icon(Icons.logout, color: colors.textMuted),
            title: Text('Logout', style: TextStyle(fontSize: s.sp(0.022), color: colors.text)),
            onTap: () {
              AuthService().signOut();
              Navigator.pop(context); // Close the drawer
            },
          ),
        ],
      ),
    );
  }
}
