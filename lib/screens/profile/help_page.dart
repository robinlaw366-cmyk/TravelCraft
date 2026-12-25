import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../theme/design_tokens.dart';
import '../../widgets/common/app_toast.dart';
import '../../theme/app_tokens.dart';

/// 帮助与反馈页：常见问题 + 反馈入口。
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const _faqs = <(String, String)>[
    (
      '怎么开始一本手账？',
      '在书架点「新的手账本」起个名字就能开编。一次旅行一本，'
          '页里拖照片、贴纸和 tag，文字可多可少，编排就是内容。',
    ),
    (
      '素材是干什么的？',
      '旅途中随手拍一张、记一句话先存进素材，事后慢慢编进页里。'
          '素材带 tag，筛选后可以批量编入。',
    ),
    (
      '怎么分享整本手账？',
      '打开手账本选长拼图导出，整本或选几页拼成一条长卷发出去；'
          '分享前可以开脱敏，酒店和金额会被糊掉。',
    ),
    (
      '旧版的攻略还在吗？',
      '旧攻略已自动迁移成手账本，旧数据没有被删除。'
          '旧版工具（体检、副驾、记账等）已整体移除，只留手账。',
    ),
    (
      '我的数据存在哪里？',
      '手账和素材都存在这台设备上，不用登录。'
          '删除手账本不可恢复，请谨慎操作。',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('帮助与反馈')),
      body: ListView(
        padding: EdgeInsets.all(DesignTokens.spacingMd),
        children: [
          Text(
            '常见问题',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 8.h),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < _faqs.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 16),
                  ExpansionTile(
                    title: Text(_faqs[i].$1, style: TextStyle(fontSize: 15.sp)),
                    childrenPadding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _faqs[i].$2,
                        style: TextStyle(
                          fontSize: 14.sp,
                          height: 1.5,
                          color: context.tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 24.h),
          Card(
            child: ListTile(
              leading: Icon(CupertinoIcons.ellipses_bubble,
                  color: context.tokens.primaryDeep),
              title: const Text('意见反馈'),
              subtitle: const Text('复制反馈模板，粘贴到任意渠道发送给我们'),
              trailing: const Icon(CupertinoIcons.doc_on_doc),
              onTap: () => AppToast.copy(
                context,
                text: '【旅记反馈】\n'
                    '问题描述：\n'
                    '出现页面：\n'
                    '期望结果：\n',
                successMessage: '反馈模板已复制',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
