import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/card_item.dart';
import '../../models/guide.dart';
import '../../theme/app_tokens.dart';
import '../../theme/motion_tokens.dart';
import '../../utils/journal.dart';
import '../common/app_toast.dart';

/// B 双核手账区：机器自动生成、风格可选、糗事配图成章、
/// 私藏/分享双导出（分享默认脱敏）。用户只点选确认。
class JournalSection extends StatefulWidget {
  final Guide guide;
  final List<CardItem> cards;
  final List<String> nightlyNote;
  const JournalSection({
    super.key,
    required this.guide,
    required this.cards,
    this.nightlyNote = const [],
  });

  @override
  State<JournalSection> createState() => _JournalSectionState();
}

class _JournalSectionState extends State<JournalSection> {
  JournalStyle _style = JournalStyle.collage;
  List<Mishap> _mishaps = [];

  String get _key => 'journal_mishaps_${widget.guide.objectId ?? 'local'}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || !mounted) return;
    final list = (jsonDecode(raw) as List)
        .map((e) => Mishap.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    setState(() => _mishaps = list);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode(_mishaps.map((m) => m.toMap()).toList()));
  }

  Future<void> _addMishap() async {
    final controller = TextEditingController();
    String? imagePath;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              20.w, 20.h, 20.w, MediaQuery.viewInsetsOf(ctx).bottom + 24.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('记一件糗事 / 踩坑',
                  style: TextStyle(
                      fontSize: 17.sp, fontWeight: FontWeight.w600)),
              SizedBox(height: 6.h),
              Text('一句话加一张图就够，机器会整理进手账并盖章。',
                  style: TextStyle(
                      fontSize: 13.sp, color: ctx.tokens.inkSecondary)),
              SizedBox(height: 14.h),
              TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(
                    hintText: '比如：在洱海边迷路，绕了三圈'),
              ),
              SizedBox(height: 12.h),
              Row(children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await ImagePicker()
                        .pickImage(source: ImageSource.gallery);
                    if (picked != null) {
                      setSheet(() => imagePath = picked.path);
                    }
                  },
                  icon: const Icon(CupertinoIcons.photo, size: 18),
                  label: Text(imagePath == null ? '配图' : '已配图'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('记下来'),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
    if (ok == true && controller.text.trim().isNotEmpty && mounted) {
      setState(() => _mishaps = [
            ..._mishaps,
            Mishap(
                text: controller.text.trim(),
                imagePath: imagePath,
                at: DateTime.now()),
          ]);
      await _save();
      if (mounted) AppToast.success(context, message: '已入账，盖章完成');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final phase = phaseFor(widget.guide, DateTime.now());
    final pages = buildJournal(widget.guide, widget.cards, _mishaps,
        nightlyNote: widget.nightlyNote);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: Text('旅行手账',
                style:
                    TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600)),
          ),
          Text(phaseHeadline(phase),
              style: TextStyle(fontSize: 12.sp, color: tokens.inkSecondary)),
        ]),
        SizedBox(height: 6.h),
        Text('机器已按行程自动生成，你只点选确认；想改再改。',
            style: TextStyle(fontSize: 13.sp, color: tokens.inkSecondary)),
        SizedBox(height: 12.h),
        Wrap(
          spacing: 8.w,
          children: [
            for (final s in JournalStyle.values)
              ChoiceChip(
                label: Text(s.label),
                selected: _style == s,
                onSelected: (_) => setState(() => _style = s),
              ),
          ],
        ),
        SizedBox(height: 12.h),
        AnimatedSwitcher(
          duration: MotionTokens.duration(context, MotionTokens.standard),
          switchInCurve: MotionTokens.curve,
          switchOutCurve: MotionTokens.curve,
          child: SizedBox(
            key: ValueKey(_style),
            height: 210.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: pages.length,
              separatorBuilder: (_, __) => SizedBox(width: 10.w),
              itemBuilder: (_, i) => _pageCard(context, pages[i]),
            ),
          ),
        ),
        SizedBox(height: 12.h),
        Wrap(spacing: 8.w, runSpacing: 8.h, children: [
          OutlinedButton.icon(
            onPressed: _addMishap,
            icon: const Icon(CupertinoIcons.bandage, size: 18),
            label: const Text('记糗事/踩坑'),
          ),
          OutlinedButton.icon(
            onPressed: () => Share.share(
                journalShareText(widget.guide, pages, desensitized: true),
                subject: '分享手账（已脱敏）'),
            icon: const Icon(CupertinoIcons.share, size: 18),
            label: const Text('分享（脱敏）'),
          ),
          OutlinedButton.icon(
            onPressed: () => Share.share(
                journalShareText(widget.guide, pages, desensitized: false),
                subject: '私藏手账'),
            icon: const Icon(CupertinoIcons.lock, size: 18),
            label: const Text('私藏导出'),
          ),
        ]),
      ],
    );
  }

  Widget _pageCard(BuildContext context, JournalPageData page) {
    final tokens = context.tokens;
    final (bg, fg, radius, rotate) = switch (_style) {
      JournalStyle.collage => (tokens.cardAlt, tokens.ink, 6.0, -0.01),
      JournalStyle.magazine => (tokens.card, tokens.ink, 16.0, 0.0),
      JournalStyle.sticker => (tokens.accentContainer, tokens.ink, 22.0, 0.01),
    };
    final mishap = page.kind == 'mishap'
        ? _mishaps.where((m) => m.text == page.body).firstOrNull
        : null;
    return Transform.rotate(
      angle: rotate,
      child: Container(
        width: 150.w,
        padding: EdgeInsets.all(14.r),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark &&
                  _style == JournalStyle.collage
              ? tokens.cardAlt
              : bg,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_style == JournalStyle.sticker)
              Icon(CupertinoIcons.star_fill, size: 16.sp, color: tokens.accent),
            Text(page.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: _style == JournalStyle.magazine ? 18.sp : 15.sp,
                    fontWeight: FontWeight.w700,
                    color: fg)),
            SizedBox(height: 8.h),
            if (mishap?.imagePath != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(File(mishap!.imagePath!),
                    height: 70.h, width: double.infinity, fit: BoxFit.cover),
              ),
            SizedBox(height: 6.h),
            Expanded(
              child: Text(page.body,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12.sp, height: 1.45, color: tokens.inkSecondary)),
            ),
          ],
        ),
      ),
    );
  }
}
