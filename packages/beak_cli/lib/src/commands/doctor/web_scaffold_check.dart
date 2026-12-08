import 'dart:io';

import 'beak_check.dart';

/// Whether Flutter's `web/` scaffold exists.
///
/// `beak create` delegates it to `flutter create`, which can fail — offline,
/// or behind a proxy — leaving a project that runs everywhere but the web.
BeakCheck webScaffoldCheck(Directory root) {
  final bool present = File('${root.path}/web/index.html').existsSync();
  return BeakCheck(
    status: present ? BeakCheckStatus.ok : BeakCheckStatus.warn,
    label: present ? 'web/ scaffold present' : 'no web/ scaffold',
    remedy: present ? null : 'flutter create --platforms=web .',
  );
}
