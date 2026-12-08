import 'dart:convert';

import 'package:beak_core/beak_core.dart';

import 'beak_form_commit_repository.dart';
import 'beak_run.dart';

/// Receipt-aware batch execution with cancellation between independent records.
///
/// Each graph keeps its own transaction guarantee. The batch is not one shared
/// transaction; completed records remain saved when a later record fails.
final class BeakBatchRepository {
  /// Uses the same graph transport and receipt boundary as configured forms.
  BeakBatchRepository(this.source);

  /// Commit-capable source, normally the panel's mutation-aware source.
  final BeakCommitDataSource source;
  final Map<String, String> _plans = {};
  final Map<String, BeakSaveResult> _receipts = {};
  bool _running = false;
  bool _cancelled = false;

  /// Confirmed or uncertain receipts, in execution order.
  List<BeakSaveResult> get receipts => List.unmodifiable(_receipts.values);

  /// Stops before the next record; an in-flight write still receives its receipt.
  void cancel() => _cancelled = true;

  /// Executes until complete, cancelled, rejected or uncertain; safe to resume.
  Future<BeakResult<List<BeakSaveResult>>> execute(
    List<BeakSavePlan> plans, {
    void Function(int completed, int total)? onProgress,
  }) => beakRun(() async {
    if (_running) {
      throw const BeakConfigurationException('A batch is already running.');
    }
    final ids = <String>{};
    for (final plan in plans) {
      final signature = jsonEncode(plan.toJson());
      if (!ids.add(plan.saveId) ||
          (_plans[plan.saveId] != null && _plans[plan.saveId] != signature)) {
        throw const BeakConflictException(
          'A batch save identity was reused with different content.',
        );
      }
      _plans[plan.saveId] = signature;
    }
    _running = true;
    _cancelled = false;
    try {
      var completed = 0;
      for (final plan in plans) {
        final previous = _receipts[plan.saveId];
        if (previous?.hasUnknown ?? false) break;
        if (previous?.complete ?? false) {
          onProgress?.call(++completed, plans.length);
          continue;
        }
        if (_cancelled) break;
        final receipt = await BeakFormCommitRepository(source).commit(plan);
        _receipts[plan.saveId] = receipt;
        if (!receipt.complete) break;
        onProgress?.call(++completed, plans.length);
      }
      return [
        for (final plan in plans)
          if (_receipts[plan.saveId] case final BeakSaveResult receipt) receipt,
      ];
    } finally {
      _running = false;
    }
  });

  /// Resolves an uncertain record before execution can resume.
  Future<BeakResult<BeakSaveResult>> recover(String saveId) =>
      beakRun(() async {
        if (_running || !_plans.containsKey(saveId)) {
          throw const BeakConfigurationException(
            'Wait for this batch before recovering a known save.',
          );
        }
        final receipt = await BeakFormCommitRepository(source).recover(
          saveId,
          operationIds: [
            for (final outcome
                in _receipts[saveId]?.outcomes ?? const <BeakOperationResult>[])
              outcome.id,
          ],
        );
        _receipts[saveId] = receipt;
        return receipt;
      });
}
