import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../models/card_item.dart';
import '../../theme/design_tokens.dart';
import '../../services/map_service.dart';
import '../../theme/app_tokens.dart';

/// 交通编辑结果
class TransportResult {
  final TransportType transport;
  final String? notes;
  final bool isDeleted;
  final int? distanceMeters; // 距离（米）
  final int? durationSeconds; // 时长（秒）

  const TransportResult({
    required this.transport,
    this.notes,
    this.isDeleted = false,
    this.distanceMeters,
    this.durationSeconds,
  });

  /// 删除操作的标记
  static const TransportResult deleted =
      TransportResult(transport: TransportType.walk, isDeleted: true);
}

/// 交通编辑弹窗
class TransportDialog extends StatefulWidget {
  final String fromLocation;
  final String toLocation;
  final double? fromLat;
  final double? fromLng;
  final double? toLat;
  final double? toLng;
  final TransportType? currentTransport;
  final String? currentNotes;

  const TransportDialog({
    super.key,
    required this.fromLocation,
    required this.toLocation,
    this.fromLat,
    this.fromLng,
    this.toLat,
    this.toLng,
    this.currentTransport,
    this.currentNotes,
  });

  static Future<TransportResult?> show({
    required BuildContext context,
    required String fromLocation,
    required String toLocation,
    double? fromLat,
    double? fromLng,
    double? toLat,
    double? toLng,
    TransportType? currentTransport,
    String? currentNotes,
  }) {
    return showModalBottomSheet<TransportResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => TransportDialog(
        fromLocation: fromLocation,
        toLocation: toLocation,
        fromLat: fromLat,
        fromLng: fromLng,
        toLat: toLat,
        toLng: toLng,
        currentTransport: currentTransport,
        currentNotes: currentNotes,
      ),
    );
  }

  @override
  State<TransportDialog> createState() => _TransportDialogState();
}

class _TransportDialogState extends State<TransportDialog> {
  late TransportType _selectedTransport;
  late final TextEditingController _notesController;
  RouteResult? _routeResult;
  bool _isLoadingRoute = false;

  @override
  void initState() {
    super.initState();
    _selectedTransport = widget.currentTransport ?? TransportType.walk;
    _notesController = TextEditingController(text: widget.currentNotes ?? '');
    _calculateRoute();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _calculateRoute() async {
    // 检查坐标是否有效
    if (widget.fromLat == null ||
        widget.fromLng == null ||
        widget.toLat == null ||
        widget.toLng == null) {
      return;
    }

    setState(() => _isLoadingRoute = true);

    final result = await RouteService.calculateRoute(
      fromLat: widget.fromLat!,
      fromLng: widget.fromLng!,
      toLat: widget.toLat!,
      toLng: widget.toLng!,
      transportType: _selectedTransport.name,
    );

    if (mounted) {
      setState(() {
        _routeResult = result;
        _isLoadingRoute = false;
      });
    }
  }

  void _onTransportChanged(TransportType type) {
    if (_selectedTransport != type) {
      setState(() => _selectedTransport = type);
      _calculateRoute();
    }
  }

  void _submit() {
    Navigator.pop(
        context,
        TransportResult(
          transport: _selectedTransport,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
          distanceMeters: _routeResult?.distanceMeters.toInt(),
          durationSeconds: _routeResult?.durationSeconds,
        ));
  }

  void _delete() {
    Navigator.pop(context, TransportResult.deleted);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.fromLTRB(
          20.w, 16.h, 20.w, MediaQuery.of(context).viewInsets.bottom + 16.h),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '编辑交通',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w600,
                    color: context.tokens.ink,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(CupertinoIcons.xmark,
                      size: 24.sp, color: context.tokens.inkSecondary),
                ),
              ],
            ),
            SizedBox(height: 16.h),

            // 起点终点显示
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : context.tokens.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.fromLocation,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: context.tokens.ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    child: Icon(CupertinoIcons.arrow_right,
                        size: 20.sp, color: context.tokens.primary),
                  ),
                  Expanded(
                    child: Text(
                      widget.toLocation,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: context.tokens.ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 20.h),

            // 交通类型选择
            Text(
              '选择交通方式',
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
                color: context.tokens.inkSecondary,
              ),
            ),
            SizedBox(height: 12.h),
            Wrap(
              spacing: 10.w,
              runSpacing: 10.h,
              children: TransportType.values.map((type) {
                final isSelected = _selectedTransport == type;
                return GestureDetector(
                  onTap: () => _onTransportChanged(type),
                  child: Container(
                    width:
                        (MediaQuery.of(context).size.width - 40.w - 20.w) / 3,
                    padding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? context.tokens.primary.withValues(alpha: 0.15)
                          : context.tokens.backgroundAlt,
                      borderRadius:
                          BorderRadius.circular(DesignTokens.radiusMd),
                      border: Border.all(
                        color: isSelected
                            ? context.tokens.primary
                            : context.tokens.outline,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(type.icon, style: TextStyle(fontSize: 24.sp)),
                        SizedBox(height: 4.h),
                        Text(
                          type.displayName,
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: isSelected
                                ? context.tokens.primary
                                : context.tokens.inkSecondary,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            SizedBox(height: 20.h),

            // 距离时间显示
            if (_hasValidCoordinates()) ...[
              Text(
                '预计信息',
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                  color: context.tokens.inkSecondary,
                ),
              ),
              SizedBox(height: 8.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                decoration: BoxDecoration(
                  color: context.tokens.cardAlt,
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                ),
                child: _isLoadingRoute
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 16.w,
                            height: 16.w,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.tokens.primary,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Text(
                            '计算中...',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: context.tokens.inkSecondary,
                            ),
                          ),
                        ],
                      )
                    : _routeResult != null
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(CupertinoIcons.resize_h,
                                  size: 18.sp, color: context.tokens.primary),
                              SizedBox(width: 4.w),
                              Text(
                                _routeResult!.distanceText,
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: context.tokens.ink,
                                ),
                              ),
                              SizedBox(width: 16.w),
                              Icon(CupertinoIcons.clock,
                                  size: 18.sp, color: context.tokens.primary),
                              SizedBox(width: 4.w),
                              Text(
                                _routeResult!.durationText,
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: context.tokens.ink,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            '暂无数据',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: context.tokens.inkHint,
                            ),
                          ),
              ),
              SizedBox(height: 20.h),
            ],

            // 备注输入
            Text(
              '备注（可选）',
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
                color: context.tokens.inkSecondary,
              ),
            ),
            SizedBox(height: 8.h),
            TextField(
              controller: _notesController,
              style: TextStyle(fontSize: 15.sp, color: context.tokens.ink),
              decoration: InputDecoration(
                hintText: '例如：航班号、车牌、公交线路等',
                hintStyle: TextStyle(color: context.tokens.inkHint),
                filled: true,
                fillColor: context.tokens.cardAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  borderSide: BorderSide.none,
                ),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              ),
              maxLines: 2,
            ),
            SizedBox(height: 24.h),

            // 操作按钮
            Row(
              children: [
                if (widget.currentTransport != null)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _delete,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.tokens.error,
                        side: BorderSide(color: context.tokens.error),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(DesignTokens.radiusMd),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                      ),
                      child: Text('删除', style: TextStyle(fontSize: 15.sp)),
                    ),
                  ),
                if (widget.currentTransport != null) SizedBox(width: 12.w),
                Expanded(
                  flex: widget.currentTransport != null ? 2 : 1,
                  child: ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.tokens.buttonTintStrong,
                      foregroundColor: context.tokens.buttonForeground,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(DesignTokens.radiusMd),
                      ),
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                    ),
                    child: Text('保存',
                        style: TextStyle(
                            fontSize: 15.sp, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  bool _hasValidCoordinates() {
    return widget.fromLat != null &&
        widget.fromLng != null &&
        widget.toLat != null &&
        widget.toLng != null;
  }
}
