/// AA 记账分摊纯逻辑（可单测）：余额计算 + 最简转账。
///
/// 金额以「分」为整数单位计算，避免浮点误差；除不尽时余数分
/// 依次分给参与人前几位，保证余额总和恒为 0。

class AaExpense {
  final String id;
  final String payer;
  final double amount;
  final List<String> participants;
  final String note;
  final DateTime? createdAt;

  const AaExpense({
    required this.id,
    required this.payer,
    required this.amount,
    required this.participants,
    this.note = '',
    this.createdAt,
  });

  factory AaExpense.fromMap(Map<String, dynamic> map) {
    double asDouble(dynamic v) =>
        v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);
    final rawParts = map['participants'];
    return AaExpense(
      id: '${map['id'] ?? ''}',
      payer: '${map['payer'] ?? ''}',
      amount: asDouble(map['amount']),
      participants: rawParts is List
          ? rawParts.map((e) => '$e').where((e) => e.isNotEmpty).toList()
          : const [],
      note: '${map['note'] ?? ''}',
      createdAt: DateTime.tryParse('${map['createdAt'] ?? ''}'),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'payer': payer,
        'amount': amount,
        'participants': participants,
        'note': note,
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      };
}

class AaTransfer {
  final String from;
  final String to;
  final double amount;
  const AaTransfer(
      {required this.from, required this.to, required this.amount});

  String get text => '$from → $to ¥${amount.toStringAsFixed(2)}';
}

/// 每人余额（元，正=应收，负=应付）。[members] 之外出现在账目里的人也会纳入。
Map<String, double> computeBalances(
    List<String> members, List<AaExpense> expenses) {
  final cents = <String, int>{for (final m in members) m: 0};
  for (final e in expenses) {
    if (e.participants.isEmpty || e.amount <= 0) continue;
    final totalCents = (e.amount * 100).round();
    cents[e.payer] = (cents[e.payer] ?? 0) + totalCents;
    final base = totalCents ~/ e.participants.length;
    var remainder = totalCents - base * e.participants.length;
    for (final p in e.participants) {
      var share = base;
      if (remainder > 0) {
        share += 1;
        remainder -= 1;
      }
      cents[p] = (cents[p] ?? 0) - share;
    }
  }
  return cents.map((k, v) => MapEntry(k, v / 100));
}

/// 贪心最简转账：最大债权人与最大债务人配对，笔数最少。
List<AaTransfer> settleTransfers(Map<String, double> balances) {
  final cents = balances.map((k, v) => MapEntry(k, (v * 100).round()))
    ..removeWhere((_, v) => v == 0);
  final transfers = <AaTransfer>[];
  while (cents.isNotEmpty) {
    final creditor = cents.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final debtor = cents.entries.reduce((a, b) => a.value <= b.value ? a : b);
    if (creditor.value <= 0 || debtor.value >= 0) break;
    final pay = creditor.value < -debtor.value ? creditor.value : -debtor.value;
    transfers
        .add(AaTransfer(from: debtor.key, to: creditor.key, amount: pay / 100));
    cents[creditor.key] = creditor.value - pay;
    cents[debtor.key] = debtor.value + pay;
    cents.removeWhere((_, v) => v == 0);
  }
  return transfers;
}

/// 复制结算单文本（规格：AA 双端都有「复制结算单」）。
String buildSettlementText({
  required String guideTitle,
  required List<String> members,
  required List<AaExpense> expenses,
}) {
  final total = expenses.fold(0.0, (s, e) => s + e.amount);
  final balances = computeBalances(members, expenses);
  final transfers = settleTransfers(balances);
  final lines = <String>[
    '【$guideTitle · AA 结算单】',
    '总支出 ¥${total.toStringAsFixed(2)}，共 ${expenses.length} 笔',
    '',
    '每人余额：',
    for (final e in balances.entries)
      '${e.key}：${e.value >= 0 ? '应收' : '应付'} ¥${e.value.abs().toStringAsFixed(2)}',
    '',
    if (transfers.isEmpty)
      '已结清，无需转账。'
    else ...[
      '转账方案：',
      for (final t in transfers) t.text,
    ],
  ];
  return lines.join('\n');
}
