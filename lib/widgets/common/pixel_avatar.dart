import 'dart:math';
import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

/// 像素头像生成器
///
/// 生成类似 Notion 风格的手绘像素人物头像
class PixelAvatarPainter extends CustomPainter {
  final String seed;
  final List<Color> colors;
  final double pixelSize;

  PixelAvatarPainter({
    required this.seed,
    required this.colors,
    this.pixelSize = 4,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(seed.hashCode);

    // 头像网格大小 (12x12 像素)
    const gridSize = 12;
    final cellSize = size.width / gridSize;

    // 生成对称的像素图案
    final grid = List.generate(gridSize, (_) => List.filled(gridSize, -1));

    // 随机填充左半部分，然后镜像到右半部分
    for (int y = 0; y < gridSize; y++) {
      for (int x = 0; x < gridSize ~/ 2; x++) {
        // 根据位置决定填充概率
        double probability = _getProbability(x, y, gridSize);
        if (random.nextDouble() < probability) {
          int colorIndex = random.nextInt(colors.length);
          grid[y][x] = colorIndex;
          grid[y][gridSize - 1 - x] = colorIndex; // 镜像
        }
      }
    }

    // 绘制背景
    final bgPaint = Paint()..color = colors[0].withValues(alpha: 0.15);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    // 绘制像素
    for (int y = 0; y < gridSize; y++) {
      for (int x = 0; x < gridSize; x++) {
        if (grid[y][x] >= 0) {
          final paint = Paint()..color = colors[grid[y][x]];
          canvas.drawRect(
            Rect.fromLTWH(x * cellSize, y * cellSize, cellSize, cellSize),
            paint,
          );
        }
      }
    }
  }

  double _getProbability(int x, int y, int gridSize) {
    // 头部区域 (上半部分) 更高概率
    if (y < gridSize ~/ 3) {
      return 0.7;
    }
    // 脸部区域
    if (y < gridSize * 2 ~/ 3) {
      return 0.5;
    }
    // 身体区域
    return 0.3;
  }

  @override
  bool shouldRepaint(covariant PixelAvatarPainter oldDelegate) {
    // 当 seed 或 colors 改变时需要重绘
    return oldDelegate.seed != seed || oldDelegate.colors != colors;
  }
}

/// 预设的像素头像配置
class PixelAvatarPresets {
  static const Map<String, Map<String, dynamic>> avatars = {
    'explorer': {
      'name': '探险家',
      'skinColor': Color(0xFFD4A574),
      'hairColor': Color(0xFF4A3728),
      'hatColor': Color(0xFF2D5A27),
      'clothesColor': Color(0xFF8B4513),
      'accessory': 'hat',
    },
    'photographer': {
      'name': '摄影师',
      'skinColor': Color(0xFFE8D4B8),
      'hairColor': Color(0xFF2C1810),
      'hatColor': Color(0xFF1E3A5F),
      'clothesColor': Color(0xFF3B5998),
      'accessory': 'cap',
    },
    'backpacker': {
      'name': '背包客',
      'skinColor': Color(0xFFC9A86C),
      'hairColor': Color(0xFF8B4513),
      'hatColor': Color(0xFFE85D04),
      'clothesColor': Color(0xFF2D5A27),
      'accessory': 'bandana',
    },
    'foodie': {
      'name': '美食家',
      'skinColor': Color(0xFFFFE4C4),
      'hairColor': Color(0xFF1A1A1A),
      'hatColor': Color(0xFFFFFFFF),
      'clothesColor': Color(0xFFE91E63),
      'accessory': 'chef_hat',
    },
    'cultural': {
      'name': '文化探索者',
      'skinColor': Color(0xFFD4A574),
      'hairColor': Color(0xFF2C1810),
      'hatColor': Color(0xFF4A148C),
      'clothesColor': Color(0xFF7B1FA2),
      'accessory': 'hood',
    },
    'beach': {
      'name': '海岛爱好者',
      'skinColor': Color(0xFFD4A574),
      'hairColor': Color(0xFF8B4513),
      'hatColor': Color(0xFFFFFFFF),
      'clothesColor': Color(0xFF00ACC1),
      'accessory': 'sunglasses',
    },
    'urban': {
      'name': '城市漫游者',
      'skinColor': Color(0xFFE8D4B8),
      'hairColor': Color(0xFF1A1A1A),
      'hatColor': Color(0xFF1565C0),
      'clothesColor': Color(0xFF1E88E5),
      'accessory': 'glasses',
    },
    'nature': {
      'name': '自然爱好者',
      'skinColor': Color(0xFFC9A86C),
      'hairColor': Color(0xFF4A3728),
      'hatColor': Color(0xFF1B5E20),
      'clothesColor': Color(0xFF2E7D32),
      'accessory': 'flower_crown',
    },
  };

  /// 获取头像颜色列表
  static List<Color> getColors(String avatarId) {
    final config = avatars[avatarId] ?? avatars['explorer']!;
    return [
      config['skinColor'] as Color,
      config['hairColor'] as Color,
      config['hatColor'] as Color,
      config['clothesColor'] as Color,
    ];
  }
}

/// 像素头像 Widget
class PixelAvatar extends StatelessWidget {
  final String avatarId;
  final double size;
  final VoidCallback? onTap;

  const PixelAvatar({
    super.key,
    required this.avatarId,
    this.size = 64,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PixelAvatarPresets.getColors(avatarId);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: context.tokens.cardAlt,
        ),
        child: ClipOval(
          child: CustomPaint(
            key: ValueKey('pixel_avatar_$avatarId'),
            size: Size(size, size),
            painter: PixelAvatarPainter(
              seed: avatarId,
              colors: colors,
            ),
          ),
        ),
      ),
    );
  }
}
