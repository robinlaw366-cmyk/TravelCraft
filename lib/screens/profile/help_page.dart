import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../theme/design_tokens.dart';
import '../../widgets/common/app_toast.dart';
import '../../theme/app_tokens.dart';

/// 帮助与反馈页：常见问题 + 反馈入口。
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const _faqs = <(String, String)>[
    (
      '怎么创建一份攻略？',
      '在首页点中间的「+」按钮，填写标题、目的地和日期即可创建；'
          '进入攻略详情后可以按天添加景点、住宿、美食等行程卡片。',
    ),
    (
      '行程卡片怎么排序？',
      '卡片按日期和时间自动排序。在卡片上设置时间后，'
          '相邻节点之间可以添加交通方式，地图会估算距离和时长。',
    ),
    (
      '攻略加载不出来怎么办？',
      '先确认已登录且网络正常，然后在首页下拉刷新。'
          '如果提示登录已过期，请退出后重新登录。',
    ),
    (
      '地图选点没有结果？',
      '检查网络后重试，并尽量输入具体的地点名称；'
          '也可以直接在地图上拖动选点。',
    ),
    (
      '我的数据存在哪里？',
      '攻略和行程卡片保存在云端，登录同一账号即可在不同设备查看。'
          '删除攻略会同时删除其行程卡片，且不可恢复，请谨慎操作。',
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
              onTap: () async {
                await Clipboard.setData(const ClipboardData(
                  text: '【TravelCraft 反馈】\n'
                      '问题描述：\n'
                      '出现页面：\n'
                      '期望结果：\n',
                ));
                if (context.mounted) {
                  AppToast.success(context, message: '反馈模板已复制');
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
