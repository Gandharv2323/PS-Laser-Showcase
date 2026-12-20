/// Production Workflow V2 — pure, deterministic job-splitting logic.
///
/// Deliberately has zero Firestore access: the Allocate Jobs screen reads
/// eligibility + workload from Firestore, hands plain data in here, and
/// gets a plain proposal back. That makes it safely re-callable as a
/// supervisor edits quantities before accepting (no stale-read risk from
/// re-querying), and fully unit-testable without a Firestore emulator.
///
/// System proposes → authorized user reviews/edits → accept → the caller
/// (AllocateJobsScreen) is what actually creates ProductionJob docs. This
/// class never writes anything.
library;

/// One worker's current eligibility + workload, as read by the caller from
/// machines/{machineId}/eligibleWorkers and a productionJobs collection-group
/// count — see EligibleWorker.activeJobCount in production_models.dart.
class AllocationCandidate {
  final String employeeId;
  final String employeeName;
  final int activeJobCount;

  const AllocationCandidate({
    required this.employeeId,
    required this.employeeName,
    this.activeJobCount = 0,
  });
}

/// One row of the proposed (or supervisor-edited) split.
class ProposedAllocation {
  final String employeeId;
  final String employeeName;
  final double quantity;

  const ProposedAllocation({
    required this.employeeId,
    required this.employeeName,
    required this.quantity,
  });

  ProposedAllocation copyWith({double? quantity}) => ProposedAllocation(
    employeeId: employeeId,
    employeeName: employeeName,
    quantity: quantity ?? this.quantity,
  );
}

class AllocationEngine {
  AllocationEngine._();

  /// Splits [totalQuantity] across [selectedWorkerIds] (a subset of
  /// [candidates]), least-loaded (lowest activeJobCount) worker first, so
  /// the default proposal steers new work away from whoever already has
  /// the most assigned jobs — the only real workload signal this app has
  /// (no scheduling/availability data exists anywhere).
  ///
  /// Balanced integer split: base = floor(total/n), and the remainder
  /// (total - base*n) is handed out one whole unit at a time to the
  /// least-loaded workers first, so the returned quantities always sum to
  /// exactly totalQuantity — never lost to rounding, never over-allocated.
  ///
  /// Returns an empty list if totalQuantity <= 0 or no workers are
  /// selected — the caller is expected to show a validation message in
  /// that case, not treat an empty result as a Firestore error.
  static List<ProposedAllocation> proposeSplit({
    required double totalQuantity,
    required List<AllocationCandidate> candidates,
    required Set<String> selectedWorkerIds,
  }) {
    if (totalQuantity <= 0 || selectedWorkerIds.isEmpty) return [];

    final selected = candidates.where((c) => selectedWorkerIds.contains(c.employeeId)).toList()
      ..sort((a, b) {
        final byLoad = a.activeJobCount.compareTo(b.activeJobCount);
        if (byLoad != 0) return byLoad;
        return a.employeeId.compareTo(b.employeeId); // deterministic tie-break
      });
    if (selected.isEmpty) return [];

    final n = selected.length;
    // Work in whole units so the remainder distribution below is exact —
    // production quantities are always integer piece-counts in practice,
    // and this avoids floating-point drift across many small remainders.
    final totalUnits = totalQuantity.round();
    final base = totalUnits ~/ n;
    var remainder = totalUnits - (base * n);

    final result = <ProposedAllocation>[];
    for (final c in selected) {
      var qty = base;
      if (remainder > 0) {
        qty += 1;
        remainder -= 1;
      }
      result.add(ProposedAllocation(employeeId: c.employeeId, employeeName: c.employeeName, quantity: qty.toDouble()));
    }
    return result;
  }

  /// Sum of quantity across every row — used by the review screen to
  /// validate the (possibly supervisor-edited) proposal before accepting.
  static double totalOf(List<ProposedAllocation> allocations) =>
      allocations.fold(0.0, (sum, a) => sum + a.quantity);
}
