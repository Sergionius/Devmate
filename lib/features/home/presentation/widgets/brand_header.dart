import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../l10n/l10n.dart';

/// Static in-content header used on web/desktop: logo, wordmark and the
/// search/settings actions scroll away together with the page content.
class BrandHeader extends StatelessWidget {
  const BrandHeader({
    super.key,
    required this.onOpenSettings,
    required this.onOpenSearch,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onOpenSearch;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.asset(
          'assets/branding/devmate_source.png',
          width: 42,
          height: 42,
          semanticLabel: context.l10n.logoSemantics,
        ),
      ),
      const SizedBox(width: 11),
      const Text(
        'devmate',
        style: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
        ),
      ),
      const Spacer(),
      IconButton(
        tooltip: context.l10n.searchTitle,
        onPressed: onOpenSearch,
        icon: Icon(Icons.search_rounded, size: 23, color: context.colors.muted),
      ),
      IconButton(
        tooltip: context.l10n.settingsTitle,
        onPressed: onOpenSettings,
        icon: Icon(
          Icons.settings_rounded,
          size: 21,
          color: context.colors.muted,
        ),
      ),
    ],
  );
}
