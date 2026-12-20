// Real unit tests for AllocationEngine (P2 fix — forensic audit, test
// infrastructure). Pure, deterministic, zero-Firestore logic — exactly
// the kind of code this codebase's own doc comment says is "fully
// unit-testable without a Firestore emulator," which nothing here
// actually did before this fix (the entire test/ directory was one fake
// smoke test).
import 'package:test/test.dart';
import 'package:ps_laser_samples/allocation_engine.dart';

AllocationCandidate candidate(String id, {int load = 0}) =>
    AllocationCandidate(employeeId: id, employeeName: 'Worker $id', activeJobCount: load);

void main() {
  group('AllocationEngine.proposeSplit', () {
    test('returns an empty list for a non-positive quantity', () {
      expect(
        AllocationEngine.proposeSplit(
          totalQuantity: 0,
          candidates: [candidate('a')],
          selectedWorkerIds: {'a'},
        ),
        isEmpty,
      );
      expect(
        AllocationEngine.proposeSplit(
          totalQuantity: -5,
          candidates: [candidate('a')],
          selectedWorkerIds: {'a'},
        ),
        isEmpty,
      );
    });

    test('returns an empty list when no workers are selected', () {
      expect(
        AllocationEngine.proposeSplit(
          totalQuantity: 100,
          candidates: [candidate('a'), candidate('b')],
          selectedWorkerIds: {},
        ),
        isEmpty,
      );
    });

    test('returns an empty list when selected ids match no real candidate', () {
      expect(
        AllocationEngine.proposeSplit(
          totalQuantity: 100,
          candidates: [candidate('a')],
          selectedWorkerIds: {'ghost'},
        ),
        isEmpty,
      );
    });

    test('a quantity that divides evenly is split exactly equally', () {
      final result = AllocationEngine.proposeSplit(
        totalQuantity: 90,
        candidates: [candidate('a'), candidate('b'), candidate('c')],
        selectedWorkerIds: {'a', 'b', 'c'},
      );
      expect(result, hasLength(3));
      expect(result.every((r) => r.quantity == 30), isTrue);
    });

    test(
      'a quantity that does NOT divide evenly always sums to exactly the total — never lost to rounding, never over-allocated',
      () {
        for (final total in [1, 7, 10, 11, 13, 97, 1000, 1001]) {
          final result = AllocationEngine.proposeSplit(
            totalQuantity: total.toDouble(),
            candidates: [candidate('a'), candidate('b'), candidate('c')],
            selectedWorkerIds: {'a', 'b', 'c'},
          );
          expect(
            AllocationEngine.totalOf(result),
            total.toDouble(),
            reason: 'total=$total should split to exactly $total, got ${AllocationEngine.totalOf(result)}',
          );
        }
      },
    );

    test('the remainder is handed to the LEAST-loaded workers first', () {
      // 10 across 3 workers = base 3, remainder 1 — the single extra unit
      // must go to whichever selected worker has the lowest activeJobCount.
      final result = AllocationEngine.proposeSplit(
        totalQuantity: 10,
        candidates: [
          candidate('busy', load: 5),
          candidate('idle', load: 0),
          candidate('medium', load: 2),
        ],
        selectedWorkerIds: {'busy', 'idle', 'medium'},
      );

      final byId = {for (final r in result) r.employeeId: r.quantity};
      expect(byId['idle'], 4); // least loaded — gets base + the remainder unit
      expect(byId['busy'], 3);
      expect(byId['medium'], 3);
    });

    test('only SELECTED candidates are ever included, even if others are eligible', () {
      final result = AllocationEngine.proposeSplit(
        totalQuantity: 10,
        candidates: [candidate('a'), candidate('b'), candidate('c')],
        selectedWorkerIds: {'a', 'c'},
      );
      final ids = result.map((r) => r.employeeId).toSet();
      expect(ids, {'a', 'c'});
      expect(ids.contains('b'), isFalse);
    });

    test('ties in workload break deterministically by employeeId — same inputs always produce the same output', () {
      final candidates = [candidate('z', load: 1), candidate('a', load: 1), candidate('m', load: 1)];
      final first = AllocationEngine.proposeSplit(
        totalQuantity: 10,
        candidates: candidates,
        selectedWorkerIds: {'z', 'a', 'm'},
      );
      final second = AllocationEngine.proposeSplit(
        totalQuantity: 10,
        candidates: candidates,
        selectedWorkerIds: {'z', 'a', 'm'},
      );
      expect(
        first.map((r) => '${r.employeeId}:${r.quantity}').toList(),
        second.map((r) => '${r.employeeId}:${r.quantity}').toList(),
      );
      // The lexicographically-first id among equal-load workers gets the
      // remainder first (a comes before m comes before z).
      final byId = {for (final r in first) r.employeeId: r.quantity};
      expect(byId['a'], 4);
    });

    test('a fractional total quantity is rounded to the nearest whole unit before splitting', () {
      final result = AllocationEngine.proposeSplit(
        totalQuantity: 10.6,
        candidates: [candidate('a')],
        selectedWorkerIds: {'a'},
      );
      expect(AllocationEngine.totalOf(result), 11); // 10.6 rounds to 11
    });

    test('a single selected worker gets the entire quantity', () {
      final result = AllocationEngine.proposeSplit(
        totalQuantity: 47,
        candidates: [candidate('solo')],
        selectedWorkerIds: {'solo'},
      );
      expect(result, hasLength(1));
      expect(result.first.quantity, 47);
    });
  });

  group('AllocationEngine.totalOf', () {
    test('sums an empty list to zero', () {
      expect(AllocationEngine.totalOf([]), 0);
    });

    test('sums a supervisor-edited (arbitrary) list of quantities correctly', () {
      final rows = [
        const ProposedAllocation(employeeId: 'a', employeeName: 'A', quantity: 12.5),
        const ProposedAllocation(employeeId: 'b', employeeName: 'B', quantity: 7.5),
      ];
      expect(AllocationEngine.totalOf(rows), 20);
    });
  });

  group('ProposedAllocation.copyWith', () {
    test('replaces only the quantity, leaving id/name untouched', () {
      const original = ProposedAllocation(employeeId: 'a', employeeName: 'Alice', quantity: 10);
      final edited = original.copyWith(quantity: 25);
      expect(edited.employeeId, 'a');
      expect(edited.employeeName, 'Alice');
      expect(edited.quantity, 25);
    });

    test('with no argument, returns an equivalent (unchanged) copy', () {
      const original = ProposedAllocation(employeeId: 'a', employeeName: 'Alice', quantity: 10);
      final copy = original.copyWith();
      expect(copy.quantity, original.quantity);
    });
  });
}
