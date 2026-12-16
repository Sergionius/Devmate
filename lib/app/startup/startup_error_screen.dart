import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design_system/design_system.dart';
import '../../l10n/l10n.dart';
import 'startup_cubit.dart';
import 'startup_state.dart';

/// Blocking startup error screen shown when the initial catalog load failed.
///
/// No application route exists while this screen is visible, so browser
/// navigation, platform back handling, and deep links cannot bypass the
/// failure state. It explains that application data could not be loaded —
/// without storage details or raw exception messages — and offers the only
/// way forward: an explicit retry through the same startup cubit and its
/// existing dependencies. The retry action is disabled while initialization
/// is in progress.
class StartupErrorScreen extends StatelessWidget {
  const StartupErrorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: DevmateSpacing.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 40,
                  color: context.colors.error,
                ),
                const SizedBox(height: DevmateSpacing.lg),
                Text(
                  context.l10n.startupErrorTitle,
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: DevmateSpacing.sm),
                Text(
                  context.l10n.startupErrorMessage,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: DevmateSpacing.xxl),
                BlocBuilder<StartupCubit, StartupState>(
                  builder: (context, state) => FilledButton(
                    onPressed: state is StartupFailed
                        ? () => context.read<StartupCubit>().initialize()
                        : null,
                    child: Text(context.l10n.retry),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
