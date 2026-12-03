import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:turfpro_owner/common/constants/colors.dart';
import 'package:turfpro_owner/owner_booking/presentation/blocs/auth/auth_cubit.dart';

/// Pops the current route when there is a previous route on the stack
/// (e.g. an existing owner adding another location or ground). Otherwise,
/// prompts the onboarding user to confirm logging out.
Future<void> handleOnboardingOrPop(BuildContext context) async {
  if (Navigator.canPop(context)) {
    Navigator.pop(context);
    return;
  }
  await showOnboardingLogoutDialog(context);
}

/// Shows a confirmation dialog before logging out an onboarding owner who has
/// not yet completed their initial location and ground setup.
Future<void> showOnboardingLogoutDialog(BuildContext context) async {
  final shouldLogout = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Log out?'),
      content: const Text(
        'You need at least one location and ground to continue. Do you want to log out?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Stay'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: const Text('Log out'),
        ),
      ],
    ),
  );

  if (shouldLogout == true && context.mounted) {
    await context.read<AuthCubit>().logout();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }
}
