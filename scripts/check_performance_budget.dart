import 'dart:convert';
import 'dart:io';

/// Compares measured workloads on a user-confirmed comparable environment.
void main(List<String> args) {
  if (args.length != 3 || args[2] != '--confirm-comparable') {
    throw ArgumentError(
      'Use: dart run scripts/check_performance_budget.dart <baseline.json> <candidate.json> --confirm-comparable',
    );
  }
  final baseline =
      jsonDecode(File(args[0]).readAsStringSync()) as Map<String, dynamic>;
  final candidate =
      jsonDecode(File(args[1]).readAsStringSync()) as Map<String, dynamic>;
  for (final key in ['operating_system', 'processors', 'dart_version']) {
    if (baseline[key] != candidate[key]) {
      throw StateError(
        'Environment differs for $key; performance results are not comparable.',
      );
    }
  }
  final oldWorkloads = baseline['workloads'] as Map<String, dynamic>;
  final newWorkloads = candidate['workloads'] as Map<String, dynamic>;
  if (oldWorkloads.length != newWorkloads.length ||
      !oldWorkloads.keys.every(newWorkloads.containsKey)) {
    throw StateError('Workloads differ.');
  }
  var exceeded = false;
  for (final entry in oldWorkloads.entries) {
    final old = entry.value as Map<String, dynamic>;
    final now = newWorkloads[entry.key] as Map<String, dynamic>;
    final budget = (old['proposed_budget_ms'] as num).toDouble();
    final median = (now['median_ms'] as num).toDouble();
    final pass = median <= budget;
    print(
      '${entry.key}: ${pass ? 'PASS' : 'WARNING'} median=${median.toStringAsFixed(3)}ms budget=${budget.toStringAsFixed(3)}ms',
    );
    exceeded |= !pass;
  }
  if (exceeded) exitCode = 1;
}
