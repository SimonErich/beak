import 'package:beak_core/beak_core.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../state/use_beak_read.dart';
import 'beak_resource_repository.dart';

// --8<-- [start:useBeakTableCapabilities]
/// What the server lets the current account do with the records of [table],
/// so a screen can leave out the create button or the delete action it would
/// only refuse.
///
/// Until the answer arrives, and when the source cannot answer or fails to,
/// everything is allowed: the capabilities guide presentation and the server
/// rechecks its policy on every request. Pass [recordId] to ask about one
/// record, for a policy that decides per record.
BeakAccessCapabilities useBeakTableCapabilities(
  BeakDataSource source,
  String table, {
  Object? recordId,
}) {
  final repository = useMemoized(() => BeakResourceRepository(source), [
    source,
  ]);
  final read = useBeakRead<BeakAccessCapabilities>(
    () => switch (source) {
      final BeakCapabilityDataSource capable => repository.run(
        () => capable.capabilities(table, id: recordId),
      ),
      _ => Future.value(const BeakOk(BeakAccessCapabilities())),
    },
    initial: const BeakAccessCapabilities(),
    keys: [source, table, recordId],
  );
  return read.data;
}
// --8<-- [end:useBeakTableCapabilities]
