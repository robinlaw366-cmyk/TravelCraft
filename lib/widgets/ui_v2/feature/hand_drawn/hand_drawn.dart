// lib/widgets/ui_v2/feature/hand_drawn/hand_drawn.dart
/// Hand-drawn style elements for TravelCraft
///
/// This library provides hand-drawn visual elements to add
/// a warm, organic feel to the app.
///
/// **Icons**:
/// - `SpotIcon` - 景点图标 (山峰+旗帜)
/// - `FoodIcon` - 美食图标 (碗+筷子)
/// - `TransportIcon` - 交通图标 (汽车)
/// - `HotelIcon` - 住宿图标 (房子)
/// - `NoteIcon` - 笔记图标 (笔记本)
/// - `AddIcon` - 添加图标 (圆形+加号)
///
/// **Decorations**:
/// - `DoodleBorder` - 手绘边框
/// - `DoodleDivider` - 手绘分割线
/// - `DoodleCorner` - 角落装饰
/// - `DoodleCornerDecorator` - 角落装饰包装器
///
/// **Usage**:
/// ```dart
/// // 手绘图标
/// SpotIcon(color: context.tokens.primary, size: 24)
///
/// // 手绘边框
/// DoodleBorder(
///   style: DoodleStyle.wave,
///   child: Text('Hello'),
/// )
///
/// // 带装饰的分割线
/// DoodleDivider(decoration: DividerDecoration.star)
///
/// // 角落装饰
/// DoodleCornerDecorator(
///   showTopLeft: true,
///   showBottomRight: true,
///   style: DoodleCornerStyle.flower,
///   child: Card(...),
/// )
/// ```
library;

export 'hand_drawn_icon.dart';
export 'doodle_border.dart';
export 'doodle_divider.dart';
export 'doodle_corner.dart';
