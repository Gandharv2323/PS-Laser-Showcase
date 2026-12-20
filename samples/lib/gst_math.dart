/// Pure money math for PS Laser documents (GST Tax Invoice, Kaccha bill /
/// estimate, Quotation, Khata). No Firestore, no Flutter — everything here
/// is unit-tested in test/gst_math_test.dart.
///
/// All arithmetic is done in integer PAISE so a long bill never drifts by a
/// paisa the way repeated double additions do. Values are converted back to
/// rupees (double, 2 decimals) only at the edges.
library;

/// One item line on a bill or quotation. Same shape as the `items` array
/// stored on `invoices/{id}` and `quotes/{id}` (see CONTRACT.md).
class DocLine {
  final String description;
  final String hsnSac;
  final double qty;
  final String unit;
  final double rate;

  const DocLine({
    required this.description,
    this.hsnSac = '',
    required this.qty,
    this.unit = 'pcs',
    required this.rate,
  });

  /// qty × rate, rounded to the paisa.
  int get amountPaise => toPaise(qty * rate);
  double get amount => fromPaise(amountPaise);

  Map<String, dynamic> toMap() => {
    'description': description,
    'hsn_sac': hsnSac,
    'qty': qty,
    'unit': unit,
    'rate': rate,
    'amount': amount,
  };

  factory DocLine.fromMap(Map<String, dynamic> m) => DocLine(
    description: m['description'] as String? ?? '',
    hsnSac: m['hsn_sac'] as String? ?? '',
    qty: (m['qty'] as num?)?.toDouble() ?? 0,
    unit: m['unit'] as String? ?? 'pcs',
    rate: (m['rate'] as num?)?.toDouble() ?? 0,
  );
}

/// Result of [GstMath.compute]. All amounts in rupees, already rounded to
/// the paisa; [total] is rounded to the whole rupee and [roundOff] is the
/// (possibly negative) adjustment that got it there.
class TaxBreakup {
  final double taxable;
  final double cgst;
  final double sgst;
  final double igst;
  final double roundOff;
  final double total;
  final bool withGst;
  final bool interState;

  const TaxBreakup({
    required this.taxable,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.roundOff,
    required this.total,
    required this.withGst,
    required this.interState,
  });

  double get totalTax => fromPaise(toPaise(cgst) + toPaise(sgst) + toPaise(igst));

  Map<String, dynamic> toMap() => {
    'taxable': taxable,
    'cgst': cgst,
    'sgst': sgst,
    'igst': igst,
    'round_off': roundOff,
    'total': total,
  };
}

int toPaise(double rupees) => (rupees * 100).round();
double fromPaise(int paise) => paise / 100.0;

class GstMath {
  GstMath._();

  /// Maharashtra.
  static const String homeStateCode = '27';

  /// Total GST rate on laser-cut / fabricated sheet-metal goods.
  static const double gstRatePercent = 18;

  /// GSTIN's first two digits are the state code (e.g. 27 = Maharashtra).
  /// Returns null for anything that doesn't look like a GSTIN.
  static String? stateCodeFromGstin(String? gstin) {
    final g = gstin?.trim().toUpperCase() ?? '';
    if (g.length != 15) return null;
    final code = g.substring(0, 2);
    final n = int.tryParse(code);
    if (n == null || n < 1 || n > 99) return null;
    return code;
  }

  /// GST state codes → state / UT names (for "Place of supply").
  static const stateNames = <String, String>{
    '01': 'Jammu & Kashmir', '02': 'Himachal Pradesh', '03': 'Punjab',
    '04': 'Chandigarh', '05': 'Uttarakhand', '06': 'Haryana', '07': 'Delhi',
    '08': 'Rajasthan', '09': 'Uttar Pradesh', '10': 'Bihar', '11': 'Sikkim',
    '12': 'Arunachal Pradesh', '13': 'Nagaland', '14': 'Manipur',
    '15': 'Mizoram', '16': 'Tripura', '17': 'Meghalaya', '18': 'Assam',
    '19': 'West Bengal', '20': 'Jharkhand', '21': 'Odisha',
    '22': 'Chhattisgarh', '23': 'Madhya Pradesh', '24': 'Gujarat',
    '26': 'Dadra & Nagar Haveli and Daman & Diu', '27': 'Maharashtra',
    '29': 'Karnataka', '30': 'Goa', '31': 'Lakshadweep', '32': 'Kerala',
    '33': 'Tamil Nadu', '34': 'Puducherry', '35': 'Andaman & Nicobar Islands',
    '36': 'Telangana', '37': 'Andhra Pradesh', '38': 'Ladakh',
  };

  static String? stateName(String? code) {
    final c = code?.trim() ?? '';
    if (c.isEmpty) return null;
    return stateNames[c.padLeft(2, '0')];
  }

  /// Inter-state only when the client's state is KNOWN and differs from
  /// the shop's — an unknown state (walk-in client, no GSTIN) is treated as
  /// a local Maharashtra supply, which is what it nearly always is.
  static bool isInterState(String? clientStateCode, {String homeState = homeStateCode}) {
    final c = clientStateCode?.trim() ?? '';
    if (c.isEmpty) return false;
    return c.padLeft(2, '0') != homeState.padLeft(2, '0');
  }

  /// Taxable value = Σ line amounts. With GST: intra-state → CGST 9% +
  /// SGST 9% (each rounded to the paisa), inter-state → IGST 18%. Without
  /// GST (kaccha bill / estimate / non-GST quote) no tax lines at all.
  /// Grand total is rounded to the nearest rupee (half up) and the
  /// difference is reported as [TaxBreakup.roundOff].
  static TaxBreakup compute(
    List<DocLine> lines, {
    required bool withGst,
    String? clientStateCode,
    String homeState = homeStateCode,
  }) {
    final taxableP = lines.fold<int>(0, (s, l) => s + l.amountPaise);
    final inter = withGst && isInterState(clientStateCode, homeState: homeState);
    var cgstP = 0, sgstP = 0, igstP = 0;
    if (withGst) {
      if (inter) {
        igstP = _pct(taxableP, gstRatePercent);
      } else {
        cgstP = _pct(taxableP, gstRatePercent / 2);
        sgstP = _pct(taxableP, gstRatePercent / 2);
      }
    }
    final grossP = taxableP + cgstP + sgstP + igstP;
    final totalP = roundToRupeePaise(grossP);
    return TaxBreakup(
      taxable: fromPaise(taxableP),
      cgst: fromPaise(cgstP),
      sgst: fromPaise(sgstP),
      igst: fromPaise(igstP),
      roundOff: fromPaise(totalP - grossP),
      total: fromPaise(totalP),
      withGst: withGst,
      interState: inter,
    );
  }

  /// Percentage of a paise amount, rounded half-up to the paisa. Uses
  /// integer math (basis points) so 9% of ₹0.50 is exactly 4.5 → 5 paise.
  static int _pct(int paise, double percent) {
    final bp = (percent * 100).round(); // 9% → 900 basis points
    return (paise * bp + 5000) ~/ 10000;
  }

  /// Rounds a paise amount to the nearest whole rupee, 50 paise and above
  /// going up (the usual Indian billing convention).
  static int roundToRupeePaise(int paise) {
    if (paise >= 0) return ((paise + 50) ~/ 100) * 100;
    return -(((-paise) + 50) ~/ 100) * 100;
  }

  // ── Amount in words (Indian numbering) ─────────────────────────────────────

  static const _ones = [
    'Zero', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight',
    'Nine', 'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen',
    'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen',
  ];
  static const _tens = [
    '', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy',
    'Eighty', 'Ninety',
  ];

  static String _below100(int n) {
    if (n < 20) return _ones[n];
    final t = _tens[n ~/ 10];
    return n % 10 == 0 ? t : '$t ${_ones[n % 10]}';
  }

  static String _below1000(int n) {
    final h = n ~/ 100, r = n % 100;
    if (h == 0) return _below100(r);
    return r == 0 ? '${_ones[h]} Hundred' : '${_ones[h]} Hundred ${_below100(r)}';
  }

  /// Integer to words in the Indian system: thousand, lakh, crore (a crore
  /// count above 99 is itself spelled out, e.g. "One Hundred Crore").
  static String numberToWords(int n) {
    if (n < 0) return 'Minus ${numberToWords(-n)}';
    if (n == 0) return 'Zero';
    final parts = <String>[];
    final crore = n ~/ 10000000;
    var rest = n % 10000000;
    if (crore > 0) parts.add('${numberToWords(crore)} Crore');
    final lakh = rest ~/ 100000;
    rest %= 100000;
    if (lakh > 0) parts.add('${_below100(lakh)} Lakh');
    final thousand = rest ~/ 1000;
    rest %= 1000;
    if (thousand > 0) parts.add('${_below100(thousand)} Thousand');
    if (rest > 0) parts.add(_below1000(rest));
    return parts.join(' ');
  }

  /// "Rupees One Lakh Twenty Thousand Only", "Rupees Ten and Fifty Paise
  /// Only", "Rupees Zero Only".
  static String amountInWords(double amount) {
    final totalPaise = toPaise(amount.abs());
    final rupees = totalPaise ~/ 100;
    final paise = totalPaise % 100;
    final sign = amount < 0 ? 'Minus ' : '';
    final r = 'Rupees $sign${numberToWords(rupees)}';
    if (paise == 0) return '$r Only';
    return '$r and ${_below100(paise)} Paise Only';
  }

  /// Indian digit grouping: 1234567.5 → "12,34,567.50".
  static String formatIndian(double amount, {int decimals = 2}) {
    final neg = amount < 0;
    final fixed = amount.abs().toStringAsFixed(decimals);
    final dot = fixed.indexOf('.');
    var intPart = dot >= 0 ? fixed.substring(0, dot) : fixed;
    final frac = dot >= 0 ? fixed.substring(dot) : '';
    if (intPart.length > 3) {
      final last3 = intPart.substring(intPart.length - 3);
      var head = intPart.substring(0, intPart.length - 3);
      final groups = <String>[];
      while (head.length > 2) {
        groups.insert(0, head.substring(head.length - 2));
        head = head.substring(0, head.length - 2);
      }
      if (head.isNotEmpty) groups.insert(0, head);
      intPart = '${groups.join(',')},$last3';
    }
    return '${neg ? '-' : ''}$intPart$frac';
  }

  /// "₹12,34,567.00"
  static String rupees(double amount, {int decimals = 2}) {
    final s = formatIndian(amount, decimals: decimals);
    return s.startsWith('-') ? '-₹${s.substring(1)}' : '₹$s';
  }
}
