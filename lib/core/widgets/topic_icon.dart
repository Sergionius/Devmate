import 'package:material_ui/material_ui.dart';

/// Icon representing a catalog topic by its stable id; built-in ids map to
/// dedicated glyphs, everything else falls back to a generic hub icon.
IconData iconForTopic(String id) => switch (id) {
  'frontend' => Icons.language_rounded,
  'flutter' => Icons.flutter_dash_rounded,
  'ios' => Icons.phone_iphone_rounded,
  'ai' => Icons.auto_awesome_rounded,
  'architecture' => Icons.account_tree_rounded,
  'complexity' => Icons.functions_rounded,
  'javascript' => Icons.code_rounded,
  'algorithms' => Icons.data_array_rounded,
  'testing' => Icons.science_rounded,
  _ => Icons.hub_rounded,
};
