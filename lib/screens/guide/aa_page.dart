import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:uuid/uuid.dart';

import '../../models/guide.dart';
import '../../services/aa_store.dart';
import '../../theme/app_tokens.dart';
import '../../utils/aa_split.dart';
import '../../utils/alignment_rules.dart';
import '../../widgets/common/app_toast.dart';
import '../../widgets/common/modern_loading.dart';
import '../../widgets/common/undo_snack_bar.dart';

/// AA 记账：按攻略记成员与共同支出，算每人应收/应付与最简转账方案。
///
/// 成员与账目只存本机（[AaStore]）；攻略还没有 id（未保存）时只放内存。
/// 删除成员不会删除已有账目，账目里出现的人仍会参与余额计算。
class AaPage extends StatefulWidget {
  final Guide guide;

  /// 测试注入：任一非空时只用内存数据，不读写 [AaStore]。
  final List<String>? initialMembers;
  final List<AaExpense>? initialExpenses;

  const AaPage({
    super.key,
    required this.guide,
    this.initialMembers,
    this.initialExpenses,
  });

  @override
  State<AaPage> createState() => _AaPageState();
}

class _AaPageState extends State<AaPage> {
  final AaStore _store = AaStore();
  final TextEditingController _memberController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _lineController = TextEditingController();

  List<String> _members = [];
  List<AaExpense> _expenses = [];
  bool _loading = true;

  String? _payer;
  final Set<String> _participants = {};

  bool get _injected =>
      widget.initialMembers != null || widget.initialExpenses != null;

  String? get _guideId {
    final id = widget.guide.objectId;
    return (id == null || id.isEmpty) ? null : id;
  }

  /// 注入数据或攻略未保存时只放内存，不落盘。
  bool get _persist => !_injected && _guideId != null;

  @override
  void initState() {
    super.initState();
    if (_injected) {
      _members = [...?widget.initialMembers];
      _expenses = [...?widget.initialExpenses];
      _loading = false;
      _syncSelection(selectAllParticipants: true);
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _memberController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    _lineController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final guideId = _guideId;
    if (guideId == null) {
      setState(() => _loading = false);
      return;
    }
    final members = await _store.loadMembers(guideId);
    final expenses = await _store.loadExpenses(guideId);
    if (!mounted) return;
    setState(() {
      _members = members;
      _expenses = expenses;
      _loading = false;
      _syncSelection(selectAllParticipants: true);
    });
  }

  /// 付款人/参与人跟随成员名单：失效的选择清掉，付款人缺省取第一位。
  void _syncSelection({bool selectAllParticipants = false}) {
    if (_payer == null || !_members.contains(_payer)) {
      _payer = _members.firstOrNull;
    }
    _participants.removeWhere((name) => !_members.contains(name));
    if (selectAllParticipants) _participants.addAll(_members);
  }

  Future<void> _addMember() async {
    final name = _memberController.text.trim();
    if (name.isEmpty) {
      AppToast.show(context, message: '先输入成员名字吧');
      return;
    }
    if (_members.contains(name)) {
      AppToast.show(context, message: '「$name」已经在成员里了');
      return;
    }
    setState(() {
      _members.add(name);
      _participants.add(name);
      _syncSelection();
    });
    _memberController.clear();
    if (_persist) await _store.saveMembers(_guideId!, _members);
  }

  Future<void> _removeMember(String name) async {
    // 只移出成员名单，已有账目保留；立即生效 + 5 秒撤销。
    final snapshot = [..._members];
    final participantSnapshot = {..._participants};
    setState(() {
      _members.remove(name);
      _syncSelection();
    });
    if (_persist) await _store.saveMembers(_guideId!, _members);
    if (!mounted) return;
    showUndoSnackBar(
      context,
      message: '已移除成员「$name」（账目保留）',
      onUndo: () async {
        if (mounted) {
          setState(() {
            _members = snapshot;
            _participants
              ..clear()
              ..addAll(participantSnapshot);
            _syncSelection();
          });
        }
        if (_persist) await _store.saveMembers(_guideId!, snapshot);
      },
    );
  }

  Future<void> _addExpense() async {
    if (_members.isEmpty) {
      AppToast.show(context, message: '先添加成员再记账吧');
      return;
    }
    final payer = _payer;
    if (payer == null) {
      AppToast.show(context, message: '先选一位付款人');
      return;
    }
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      AppToast.show(context, message: '请输入正确的金额');
      return;
    }
    // 参与人按成员顺序排列，分摊余数分配更可预期。
    final participants =
        _members.where(_participants.contains).toList(growable: false);
    if (participants.isEmpty) {
      AppToast.show(context, message: '至少选一位参与人');
      return;
    }
    final expense = AaExpense(
      id: 'aa-${const Uuid().v4()}',
      payer: payer,
      amount: amount,
      participants: participants,
      note: _noteController.text.trim(),
      createdAt: DateTime.now(),
    );
    setState(() => _expenses.insert(0, expense));
    _amountController.clear();
    _noteController.clear();
    if (_persist) await _store.addExpense(_guideId!, expense);
    if (!mounted) return;
    AppToast.success(context, message: '已记一笔');
  }

  /// 一句话记账：解析预览确认后入账（规格 1.10）。
  Future<void> _parseLine() async {
    if (_members.isEmpty) {
      AppToast.show(context, message: '先添加成员再记账吧');
      return;
    }
    final parsed = parseExpenseLine(_lineController.text, _members);
    if (parsed == null) {
      AppToast.show(context, message: '没解析出金额，试试「晚餐 320 我付的」或用下面表单');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认这笔账'),
        content: Text(
            '${parsed.title} ¥${parsed.amount.toStringAsFixed(2)}\n付款人：${parsed.payer}\n平摊：${parsed.participants.join('、')}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('入账')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final expense = AaExpense(
      id: 'aa-${const Uuid().v4()}',
      payer: parsed.payer,
      amount: parsed.amount,
      participants: parsed.participants,
      note: parsed.title,
      createdAt: DateTime.now(),
    );
    setState(() => _expenses.insert(0, expense));
    _lineController.clear();
    if (_persist) await _store.addExpense(_guideId!, expense);
    if (mounted) AppToast.success(context, message: '已记一笔');
  }

  Future<void> _copySettlement() async {
    await AppToast.copy(
      context,
      text: buildSettlementText(
        guideTitle: widget.guide.title.trim().isEmpty
            ? '这趟旅行'
            : widget.guide.title.trim(),
        members: _members,
        expenses: _expenses,
      ),
      successMessage: '结算单已复制，可发群里',
    );
  }

  Future<void> _removeExpense(AaExpense expense) async {
    final snapshot = [..._expenses];
    setState(() => _expenses.removeWhere((e) => e.id == expense.id));
    if (_persist) await _store.removeExpense(_guideId!, expense.id);
    if (!mounted) return;
    showUndoSnackBar(
      context,
      message: '已删除这笔账目',
      onUndo: () async {
        if (mounted) setState(() => _expenses = snapshot);
        if (_persist) await _store.saveExpenses(_guideId!, snapshot);
      },
    );
  }

  double get _total => _expenses.fold(0, (sum, e) => sum + e.amount);

  String _money(double value) => '¥${value.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        title: const Text('AA 记账'),
        backgroundColor: tokens.background,
        foregroundColor: tokens.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: _loading
          ? const AppSkeletonList(itemCount: 3)
          : ListView(
              padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 32.h),
              children: [
                _summaryCard(tokens),
                SizedBox(height: 20.h),
                _sectionTitle(tokens, '成员'),
                SizedBox(height: 10.h),
                _membersCard(tokens),
                SizedBox(height: 20.h),
                _sectionTitle(tokens, '记一笔'),
                SizedBox(height: 10.h),
                _addExpenseCard(tokens),
                SizedBox(height: 20.h),
                _sectionTitle(tokens, '账目'),
                SizedBox(height: 10.h),
                _expensesCard(tokens),
                SizedBox(height: 20.h),
                _sectionTitle(tokens, '余额'),
                SizedBox(height: 10.h),
                _balancesCard(tokens),
                SizedBox(height: 20.h),
                _sectionTitle(tokens, '最简转账方案'),
                SizedBox(height: 10.h),
                _transfersCard(tokens),
                SizedBox(height: 16.h),
                OutlinedButton.icon(
                  onPressed: _expenses.isEmpty ? null : _copySettlement,
                  icon: const Icon(CupertinoIcons.doc_on_doc, size: 17),
                  label: const Text('复制结算单'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: Size(double.infinity, 48.h)),
                ),
              ],
            ),
    );
  }

  Widget _sectionTitle(AppTokens tokens, String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 15.sp,
        fontWeight: FontWeight.w600,
        color: tokens.ink,
      ),
    );
  }

  Widget _card(AppTokens tokens, Widget child) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card.r),
        border: Border.all(color: tokens.outlineSoft),
        boxShadow: tokens.cardShadow,
      ),
      child: child,
    );
  }

  InputDecoration _inputDecoration(
    AppTokens tokens, {
    String? label,
    String? hint,
    String? prefix,
  }) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md.r),
          borderSide: BorderSide(color: color),
        );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefix,
      labelStyle: TextStyle(fontSize: 14.sp, color: tokens.inkSecondary),
      hintStyle: TextStyle(fontSize: 14.sp, color: tokens.inkHint),
      filled: true,
      fillColor: tokens.cardAlt,
      contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
      border: border(tokens.outlineSoft),
      enabledBorder: border(tokens.outlineSoft),
      focusedBorder: border(tokens.primary),
    );
  }

  Widget _summaryCard(AppTokens tokens) {
    final title = widget.guide.title.trim();
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '总支出',
            style: TextStyle(
              fontSize: 13.sp,
              color: tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            _money(_total),
            style: TextStyle(
              fontSize: 28.sp,
              fontWeight: FontWeight.w700,
              color: tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            '${title.isEmpty ? '这趟旅行' : title} · ${_members.length} 人 · ${_expenses.length} 笔',
            style: TextStyle(
              fontSize: 12.sp,
              color: tokens.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _membersCard(AppTokens tokens) {
    return _card(
      tokens,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _memberController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addMember(),
                  style: TextStyle(fontSize: 15.sp, color: tokens.ink),
                  decoration: _inputDecoration(
                    tokens,
                    hint: '添加成员，如：小明',
                  ),
                ),
              ),
              SizedBox(width: 10.w),
              FilledButton(
                onPressed: _addMember,
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.buttonTintStrong,
                  foregroundColor: tokens.buttonForeground,
                  minimumSize: Size(72.w, 50.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md.r),
                  ),
                ),
                child: Text(
                  '添加',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          if (_members.isEmpty)
            Text(
              '还没有成员，先把同行的人加进来。',
              style: TextStyle(fontSize: 13.sp, color: tokens.inkSecondary),
            )
          else ...[
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                for (final name in _members)
                  Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    decoration: BoxDecoration(
                      color: tokens.cardAlt,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: tokens.outlineSoft),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(left: 14.w),
                          child: Text(name,
                              style: TextStyle(
                                  fontSize: 14.sp, color: tokens.ink)),
                        ),
                        IconButton(
                          icon: Icon(CupertinoIcons.xmark, size: 15.sp),
                          color: tokens.inkSecondary,
                          tooltip: '移除成员 $name',
                          constraints:
                              const BoxConstraints(minWidth: 44, minHeight: 44),
                          onPressed: () => _removeMember(name),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            SizedBox(height: 8.h),
            Text(
              '删除成员不会删除已有账目。',
              style: TextStyle(fontSize: 12.sp, color: tokens.inkHint),
            ),
          ],
        ],
      ),
    );
  }

  Widget _addExpenseCard(AppTokens tokens) {
    if (_members.isEmpty) {
      return _card(
        tokens,
        Text(
          '添加成员后就可以记账了。',
          style: TextStyle(fontSize: 13.sp, color: tokens.inkSecondary),
        ),
      );
    }
    return _card(
      tokens,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _lineController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _parseLine(),
                  style: TextStyle(fontSize: 15.sp, color: tokens.ink),
                  decoration:
                      _inputDecoration(tokens, hint: '一句话记账：晚餐火锅 320 我付的'),
                ),
              ),
              SizedBox(width: 10.w),
              FilledButton(
                onPressed: _parseLine,
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.buttonTintStrong,
                  foregroundColor: tokens.buttonForeground,
                  minimumSize: Size(0, 48.h),
                ),
                child: const Text('记账'),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          InputDecorator(
            decoration: _inputDecoration(tokens, label: '付款人'),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _payer,
                isExpanded: true,
                isDense: true,
                icon: Icon(
                  CupertinoIcons.chevron_down,
                  size: 20.sp,
                  color: tokens.inkSecondary,
                ),
                dropdownColor: tokens.card,
                items: [
                  for (final name in _members)
                    DropdownMenuItem(value: name, child: Text(name)),
                ],
                onChanged: (name) => setState(() => _payer = name),
              ),
            ),
          ),
          SizedBox(height: 12.h),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
            ],
            style: TextStyle(fontSize: 15.sp, color: tokens.ink),
            decoration: _inputDecoration(tokens, label: '金额', prefix: '¥ '),
          ),
          SizedBox(height: 14.h),
          Text(
            '参与人（一起分摊的人）',
            style: TextStyle(fontSize: 13.sp, color: tokens.inkSecondary),
          ),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              for (final name in _members)
                FilterChip(
                  label: Text(name),
                  labelStyle: TextStyle(fontSize: 14.sp, color: tokens.ink),
                  selected: _participants.contains(name),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _participants.add(name);
                    } else {
                      _participants.remove(name);
                    }
                  }),
                  backgroundColor: tokens.backgroundAlt,
                  selectedColor: tokens.isDark ? tokens.cardAlt : tokens.card,
                  checkmarkColor: tokens.primary,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                ),
            ],
          ),
          SizedBox(height: 12.h),
          TextField(
            controller: _noteController,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _addExpense(),
            style: TextStyle(fontSize: 15.sp, color: tokens.ink),
            decoration: _inputDecoration(
              tokens,
              label: '备注（可选）',
              hint: '如：晚餐、打车、门票',
            ),
          ),
          SizedBox(height: 16.h),
          FilledButton.icon(
            onPressed: _addExpense,
            icon: Icon(CupertinoIcons.plus, size: 18.sp),
            label: const Text('记一笔'),
            style: FilledButton.styleFrom(
              backgroundColor: tokens.buttonTintStrong,
              foregroundColor: tokens.buttonForeground,
              minimumSize: Size(double.infinity, 48.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md.r),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _expensesCard(AppTokens tokens) {
    if (_expenses.isEmpty) {
      return _card(
        tokens,
        Text(
          '还没有账目，谁先垫了钱就记一笔。',
          style: TextStyle(fontSize: 13.sp, color: tokens.inkSecondary),
        ),
      );
    }
    return _card(
      tokens,
      Column(
        children: [
          for (var i = 0; i < _expenses.length; i++) ...[
            if (i > 0) Divider(height: 20.h, color: tokens.outlineSoft),
            _expenseRow(tokens, _expenses[i]),
          ],
        ],
      ),
    );
  }

  Widget _expenseRow(AppTokens tokens, AaExpense expense) {
    final note = expense.note.trim();
    final date = expense.createdAt;
    final subtitleParts = <String>[
      '${expense.payer} 付',
      '${expense.participants.join('、')} 分摊',
      if (date != null) '${date.month}月${date.day}日',
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36.r,
          height: 36.r,
          decoration: BoxDecoration(
            color: tokens.primaryContainer,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            expense.payer.isEmpty ? '?' : expense.payer.characters.first,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: tokens.inkSecondary,
            ),
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                note.isEmpty ? '${expense.payer} 付款' : note,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w500,
                  color: tokens.ink,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                subtitleParts.join(' · '),
                style: TextStyle(
                  fontSize: 12.sp,
                  height: 1.4,
                  color: tokens.inkSecondary,
                ),
              ),
            ],
          ),
        ),
        SizedBox(width: 8.w),
        Text(
          _money(expense.amount),
          style: TextStyle(
            fontSize: 15.sp,
            fontWeight: FontWeight.w600,
            color: tokens.ink,
          ),
        ),
        IconButton(
          onPressed: () => _removeExpense(expense),
          icon: const Icon(CupertinoIcons.trash),
          iconSize: 20.sp,
          color: tokens.inkSecondary,
          tooltip: '删除账目',
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        ),
      ],
    );
  }

  Widget _balancesCard(AppTokens tokens) {
    final balances = computeBalances(_members, _expenses);
    if (balances.isEmpty) {
      return _card(
        tokens,
        Text(
          '添加成员并记账后，这里会显示每人应收还是应付。',
          style: TextStyle(fontSize: 13.sp, color: tokens.inkSecondary),
        ),
      );
    }
    return _card(
      tokens,
      Column(
        children: [
          for (var i = 0; i < balances.length; i++) ...[
            if (i > 0) Divider(height: 20.h, color: tokens.outlineSoft),
            _balanceRow(tokens, balances.entries.elementAt(i)),
          ],
        ],
      ),
    );
  }

  Widget _balanceRow(AppTokens tokens, MapEntry<String, double> entry) {
    final value = entry.value;
    final (label, color) = switch (value) {
      > 0.005 => ('应收 ${_money(value)}', tokens.success),
      < -0.005 => ('应付 ${_money(-value)}', tokens.accentInk),
      _ => ('已结清', tokens.inkSecondary),
    };
    return Row(
      children: [
        Expanded(
          child: Text(
            entry.key,
            style: TextStyle(fontSize: 15.sp, color: tokens.ink),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 15.sp,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _transfersCard(AppTokens tokens) {
    final transfers = settleTransfers(computeBalances(_members, _expenses));
    if (transfers.isEmpty) {
      return _card(
        tokens,
        Text(
          _expenses.isEmpty ? '记账后，这里会算出笔数最少的转账方案。' : '全部结清，不用互相转账了。',
          style: TextStyle(fontSize: 13.sp, color: tokens.inkSecondary),
        ),
      );
    }
    return _card(
      tokens,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < transfers.length; i++) ...[
            if (i > 0) SizedBox(height: 10.h),
            Row(
              children: [
                Icon(
                  CupertinoIcons.arrow_left_right,
                  size: 18.sp,
                  color: tokens.primary,
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    transfers[i].text,
                    style: TextStyle(fontSize: 15.sp, color: tokens.ink),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
