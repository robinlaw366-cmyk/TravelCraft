import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

/// 预设资源配置
///
/// 包含默认头像、攻略封面等预设资源。
/// 封面渐变全面降饱和（灰调地图层色），不与克制强调色冲突；
/// 头像像素配色是角色艺术色，保留原样不入主题令牌。
class PresetAssets {
  PresetAssets._();

  // ==================== 像素风格预设头像 ====================
  /// 像素风格预设头像列表
  /// 每个头像有独特的像素艺术配色
  static const List<PresetAvatar> defaultAvatars = [
    // 探险家 - 绿色帽子+棕色背包
    PresetAvatar(
      id: 'explorer',
      name: '探险家',
      svgPath: '',
      gradientColors: [Color(0xFF2D5A27), Color(0xFF4A7C42), Color(0xFF8FBC8F)],
      icon: CupertinoIcons.compass_fill,
      pixelColors: ['2D5A27', '4A7C42', '8FBC8F', 'D4A574', '8B4513'],
    ),
    // 摄影师 - 深蓝帽子+相机
    PresetAvatar(
      id: 'photographer',
      name: '摄影师',
      svgPath: '',
      gradientColors: [Color(0xFF1E3A5F), Color(0xFF3B5998), Color(0xFF6B8CBF)],
      icon: CupertinoIcons.camera_fill,
      pixelColors: ['1E3A5F', '3B5998', '6B8CBF', 'F5F5DC', '333333'],
    ),
    // 背包客 - 橙色头巾+背包
    PresetAvatar(
      id: 'backpacker',
      name: '背包客',
      svgPath: '',
      gradientColors: [Color(0xFFE85D04), Color(0xFFF48C06), Color(0xFFFAA307)],
      icon: CupertinoIcons.bag_fill,
      pixelColors: ['E85D04', 'F48C06', 'FAA307', '2D5A27', '8B4513'],
    ),
    // 美食家 - 粉色围裙+厨师帽
    PresetAvatar(
      id: 'foodie',
      name: '美食家',
      svgPath: '',
      gradientColors: [Color(0xFFE91E63), Color(0xFFF06292), Color(0xFFF8BBD9)],
      icon: CupertinoIcons.flame_fill,
      pixelColors: ['E91E63', 'F06292', 'FFFFFF', 'FFD700', '8B4513'],
    ),
    // 文化探索者 - 紫色斗篷
    PresetAvatar(
      id: 'cultural',
      name: '文化探索者',
      svgPath: '',
      gradientColors: [Color(0xFF4A148C), Color(0xFF7B1FA2), Color(0xFFBA68C8)],
      icon: CupertinoIcons.building_2_fill,
      pixelColors: ['4A148C', '7B1FA2', 'BA68C8', 'FFD700', 'F5DEB3'],
    ),
    // 海岛爱好者 - 青色泳装+墨镜
    PresetAvatar(
      id: 'beach',
      name: '海岛爱好者',
      svgPath: '',
      gradientColors: [Color(0xFF00ACC1), Color(0xFF26C6DA), Color(0xFF80DEEA)],
      icon: CupertinoIcons.sun_max_fill,
      pixelColors: ['00ACC1', '26C6DA', 'FFE4B5', 'FFD700', '1A1A1A'],
    ),
    // 城市漫游者 - 蓝色西装+眼镜
    PresetAvatar(
      id: 'urban',
      name: '城市漫游者',
      svgPath: '',
      gradientColors: [Color(0xFF1565C0), Color(0xFF1E88E5), Color(0xFF64B5F6)],
      icon: CupertinoIcons.building_2_fill,
      pixelColors: ['1565C0', '1E88E5', 'FFFFFF', '1A1A1A', 'F5DEB3'],
    ),
    // 自然爱好者 - 森绿斗篷+花环
    PresetAvatar(
      id: 'nature',
      name: '自然爱好者',
      svgPath: '',
      gradientColors: [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF66BB6A)],
      icon: CupertinoIcons.tree,
      pixelColors: ['1B5E20', '2E7D32', '66BB6A', 'FF69B4', '8B4513'],
    ),
  ];

  // ==================== 预设攻略封面 ====================
  /// 默认攻略封面列表
  static const List<PresetCover> defaultCovers = [
    // 山川
    PresetCover(
      id: 'mountain',
      name: '山川',
      gradientColors: [Color(0xFF4A7A6B), Color(0xFF7FA893), Color(0xFFC9DCD0)],
      icon: CupertinoIcons.flag_fill,
    ),
    // 海洋
    PresetCover(
      id: 'ocean',
      name: '海洋',
      gradientColors: [Color(0xFF4E7E93), Color(0xFF7FA8BC), Color(0xFFC3DCE6)],
      icon: CupertinoIcons.drop_fill,
    ),
    // 森林
    PresetCover(
      id: 'forest',
      name: '森林',
      gradientColors: [Color(0xFF4C7A5E), Color(0xFF7CA487), Color(0xFFCBDCCB)],
      icon: CupertinoIcons.tree,
    ),
    // 沙漠
    PresetCover(
      id: 'desert',
      name: '沙漠',
      gradientColors: [Color(0xFFA9824E), Color(0xFFC6A468), Color(0xFFEAD9AE)],
      icon: CupertinoIcons.photo,
    ),
    // 城市
    PresetCover(
      id: 'city',
      name: '城市',
      gradientColors: [Color(0xFF46545A), Color(0xFF71838A), Color(0xFFB9C6C9)],
      icon: CupertinoIcons.building_2_fill,
    ),
    // 日落
    PresetCover(
      id: 'sunset',
      name: '日落',
      gradientColors: [Color(0xFFA96A52), Color(0xFFC68A68), Color(0xFFEAD3AC)],
      icon: CupertinoIcons.sunset_fill,
    ),
    // 星空
    PresetCover(
      id: 'starry',
      name: '星空',
      gradientColors: [Color(0xFF2E3B42), Color(0xFF4A5D63), Color(0xFF7E939A)],
      icon: CupertinoIcons.moon_stars_fill,
    ),
    // 花海
    PresetCover(
      id: 'flowers',
      name: '花海',
      gradientColors: [Color(0xFFA87384), Color(0xFFC294A2), Color(0xFFE8D3C8)],
      icon: CupertinoIcons.sparkles,
    ),
  ];

  /// 根据攻略目的地生成推荐封面
  static PresetCover? getRecommendedCover(String? destination) {
    if (destination == null || destination.isEmpty) return null;

    final lowerDest = destination.toLowerCase();

    // 海洋/海岛关键词
    if (lowerDest.contains('海') ||
        lowerDest.contains('岛') ||
        lowerDest.contains('beach') ||
        lowerDest.contains('island')) {
      return defaultCovers.firstWhere((c) => c.id == 'ocean');
    }

    // 山川关键词
    if (lowerDest.contains('山') ||
        lowerDest.contains('mountain') ||
        lowerDest.contains('hill')) {
      return defaultCovers.firstWhere((c) => c.id == 'mountain');
    }

    // 森林/自然关键词
    if (lowerDest.contains('森') ||
        lowerDest.contains('林') ||
        lowerDest.contains('forest') ||
        lowerDest.contains('nature')) {
      return defaultCovers.firstWhere((c) => c.id == 'forest');
    }

    // 城市关键词
    if (lowerDest.contains('市') ||
        lowerDest.contains('城') ||
        lowerDest.contains('city') ||
        lowerDest.contains('urban')) {
      return defaultCovers.firstWhere((c) => c.id == 'city');
    }

    // 沙漠关键词
    if (lowerDest.contains('沙') ||
        lowerDest.contains('漠') ||
        lowerDest.contains('desert')) {
      return defaultCovers.firstWhere((c) => c.id == 'desert');
    }

    // 默认返回海洋主题
    return defaultCovers.firstWhere((c) => c.id == 'ocean');
  }
}

/// 预设头像 - 像素风格
class PresetAvatar {
  final String id;
  final String name;
  final String svgPath;
  final List<Color> gradientColors;
  final IconData icon;
  final List<String> pixelColors; // 像素画配色方案

  const PresetAvatar({
    required this.id,
    required this.name,
    required this.svgPath,
    required this.gradientColors,
    required this.icon,
    this.pixelColors = const [],
  });

  /// 获取渐变
  LinearGradient get gradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradientColors,
      );
}

/// 预设封面
class PresetCover {
  final String id;
  final String name;
  final List<Color> gradientColors;
  final IconData icon;

  const PresetCover({
    required this.id,
    required this.name,
    required this.gradientColors,
    required this.icon,
  });

  /// 获取渐变
  LinearGradient get gradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradientColors,
      );
}
