import 'package:test/test.dart';
import 'package:ps_laser_samples/gst_math.dart';

void main() {
  group('line amounts', () {
    test('qty × rate rounded to the paisa', () {
      expect(const DocLine(description: 'a', qty: 3, rate: 33.333).amount, 100.0);
      expect(const DocLine(description: 'a', qty: 0.1, rate: 3).amount, 0.3);
      expect(const DocLine(description: 'a', qty: 7, rate: 12.5).amount, 87.5);
    });
  });

  group('GstMath.compute', () {
    final lines = [
      const DocLine(description: 'MANSI', qty: 10, rate: 150),
      const DocLine(description: 'OMKAR', qty: 3, rate: 333.33),
    ]; // 1500 + 999.99 = 2499.99

    test('intra-state (Maharashtra 27): CGST 9% + SGST 9%, round-off to rupee', () {
      final b = GstMath.compute(lines, withGst: true, clientStateCode: '27');
      expect(b.taxable, 2499.99);
      expect(b.cgst, 225.0); // 224.9991 → 225.00
      expect(b.sgst, 225.0);
      expect(b.igst, 0);
      expect(b.interState, isFalse);
      // 2499.99 + 450.00 = 2949.99 → 2950
      expect(b.total, 2950);
      expect(b.roundOff, 0.01);
    });

    test('unknown client state is treated as intra-state', () {
      final b = GstMath.compute(lines, withGst: true, clientStateCode: null);
      expect(b.interState, isFalse);
      expect(b.cgst, greaterThan(0));
      final b2 = GstMath.compute(lines, withGst: true, clientStateCode: '');
      expect(b2.interState, isFalse);
    });

    test('inter-state (Gujarat 24): IGST 18%', () {
      final b = GstMath.compute(lines, withGst: true, clientStateCode: '24');
      expect(b.interState, isTrue);
      expect(b.cgst, 0);
      expect(b.sgst, 0);
      expect(b.igst, 450.0); // 449.9982 → 450.00
      expect(b.total, 2950);
    });

    test('kaccha / non-GST: no tax lines, still rounded to the rupee', () {
      final b = GstMath.compute(lines, withGst: false, clientStateCode: '24');
      expect(b.cgst + b.sgst + b.igst, 0);
      expect(b.interState, isFalse);
      expect(b.taxable, 2499.99);
      expect(b.total, 2500);
      expect(b.roundOff, 0.01);
    });

    test('round-off can be negative', () {
      final b = GstMath.compute([const DocLine(description: 'x', qty: 1, rate: 100.40)], withGst: false);
      expect(b.total, 100);
      expect(b.roundOff, -0.4);
    });

    test('exactly 50 paise rounds up', () {
      final b = GstMath.compute([const DocLine(description: 'x', qty: 1, rate: 100.50)], withGst: false);
      expect(b.total, 101);
      expect(b.roundOff, 0.5);
    });

    test('half-paisa tax rounds up (9% of ₹0.50 = 4.5 paise → 5)', () {
      final b = GstMath.compute([const DocLine(description: 'x', qty: 1, rate: 0.5)], withGst: true);
      expect(b.cgst, 0.05);
      expect(b.sgst, 0.05);
    });

    test('empty bill is all zeros', () {
      final b = GstMath.compute(const [], withGst: true);
      expect(b.total, 0);
      expect(b.roundOff, 0);
    });

    test('a large bill keeps paisa precision', () {
      final b = GstMath.compute(
        List.generate(500, (i) => const DocLine(description: 'x', qty: 3, rate: 0.37)),
        withGst: true,
      );
      expect(b.taxable, 555.0);
      expect(b.cgst, 49.95);
      expect(b.total, 655); // 555 + 99.90 = 654.90 → 655
      expect(b.roundOff, 0.1);
    });
  });

  group('state codes', () {
    test('from GSTIN', () {
      expect(GstMath.stateCodeFromGstin('27AAAAA0000A1Z5'), '27');
      expect(GstMath.stateCodeFromGstin(' 24aaacb1234c1z5 '), '24');
      expect(GstMath.stateCodeFromGstin('ABC'), isNull);
      expect(GstMath.stateCodeFromGstin(null), isNull);
      expect(GstMath.stateCodeFromGstin('XXAAAAA0000A1Z5'), isNull);
    });

    test('names', () {
      expect(GstMath.stateName('27'), 'Maharashtra');
      expect(GstMath.stateName('7'), 'Delhi');
      expect(GstMath.stateName(''), isNull);
    });
  });

  group('amount in words (Indian system)', () {
    test('edge values', () {
      expect(GstMath.amountInWords(0), 'Rupees Zero Only');
      expect(GstMath.amountInWords(1), 'Rupees One Only');
      expect(GstMath.amountInWords(100000), 'Rupees One Lakh Only');
      expect(GstMath.amountInWords(10000000), 'Rupees One Crore Only');
    });

    test('mixed values', () {
      expect(GstMath.amountInWords(2950), 'Rupees Two Thousand Nine Hundred Fifty Only');
      expect(GstMath.amountInWords(115), 'Rupees One Hundred Fifteen Only');
      expect(GstMath.amountInWords(1234567),
          'Rupees Twelve Lakh Thirty Four Thousand Five Hundred Sixty Seven Only');
      expect(GstMath.amountInWords(99999999),
          'Rupees Nine Crore Ninety Nine Lakh Ninety Nine Thousand Nine Hundred Ninety Nine Only');
      expect(GstMath.amountInWords(1000000000), 'Rupees One Hundred Crore Only');
    });

    test('paise', () {
      expect(GstMath.amountInWords(10.5), 'Rupees Ten and Fifty Paise Only');
      expect(GstMath.amountInWords(0.01), 'Rupees Zero and One Paise Only');
      expect(GstMath.amountInWords(1001.99), 'Rupees One Thousand One and Ninety Nine Paise Only');
    });
  });

  group('Indian number formatting', () {
    test('lakh/crore grouping', () {
      expect(GstMath.formatIndian(0), '0.00');
      expect(GstMath.formatIndian(999), '999.00');
      expect(GstMath.formatIndian(1000), '1,000.00');
      expect(GstMath.formatIndian(100000), '1,00,000.00');
      expect(GstMath.formatIndian(12345678.9), '1,23,45,678.90');
      expect(GstMath.formatIndian(-2500), '-2,500.00');
      expect(GstMath.rupees(2950), '₹2,950.00');
      expect(GstMath.rupees(-1), '-₹1.00');
    });
  });
}
