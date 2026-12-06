import 'package:flutter/material.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/utils/main_tab_request.dart';

/// Lingkaran inisial (atau foto) pengguna di header halaman utama.
/// Mengetuknya membuka tab Setting.
class AppAvatarButton extends StatelessWidget {
  const AppAvatarButton({super.key});

  static const _pink = DashboardStyle.rose;

  static String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AuthUser?>(
      valueListenable: AuthService.instance.userNotifier,
      builder: (context, user, _) {
        final avatar = user?.avatarUrl?.trim() ?? '';
        final initials = _initials(user?.name ?? '');
        return Tooltip(
          message: 'Profil',
          child: GestureDetector(
            onTap: () => mainTabRequest.value = 4,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFF27BA4), _pink],
                ),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: _pink.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              child: avatar.startsWith('http')
                  ? Image.network(
                      avatar,
                      width: 38,
                      height: 38,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _initialsText(initials),
                    )
                  : _initialsText(initials),
            ),
          ),
        );
      },
    );
  }

  Widget _initialsText(String initials) => initials.isEmpty
      ? const Icon(Icons.person_rounded, color: Colors.white, size: 20)
      : Text(
          initials,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        );
}
