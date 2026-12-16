/// File name for exports, for example `devmate-backup-2026-02-14-1030.json`.
String transferFileName(String prefix, DateTime now) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '$prefix-${now.year}-${two(now.month)}-${two(now.day)}'
      '-${two(now.hour)}${two(now.minute)}.json';
}
