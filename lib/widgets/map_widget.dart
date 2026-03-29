import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:amap_flutter_map_plus_x/amap_flutter_map.dart';
import 'package:amap_flutter_base_plus/amap_flutter_base_plus.dart';

import '../../models/card_item.dart';
import '../../services/amap_config.dart';
import '../../theme/app_colors.dart';

/// 高德地图组件
/// 显示卡片位置标记，支持选择交互
class MapWidget extends StatefulWidget {
  final List<CardItem> cards;
  final CardItem? selectedCard;
  final Function(CardItem)? onCardSelected;

  const MapWidget({
    super.key,
    required this.cards,
    this.selectedCard,
    this.onCardSelected,
  });

  @override
  State<MapWidget> createState() => _MapWidgetState();
}

class _MapWidgetState extends State<MapWidget> {
  AMapController? _mapController;
  bool _isMapReady = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didUpdateWidget(MapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cards != oldWidget.cards) {
      // 卡片变化时移动到所有标记
      Future.delayed(const Duration(milliseconds: 100), () {
        _moveToAllMarkers();
      });
    }
    if (widget.selectedCard != oldWidget.selectedCard) {
      _moveToSelectedCard();
    }
  }

  /// 移动到选中的卡片位置
  void _moveToSelectedCard() {
    if (_mapController == null || widget.selectedCard == null) return;
    if (!widget.selectedCard!.hasLocation) return;

    _mapController!.moveCamera(
      CameraUpdate.newLatLng(
        LatLng(widget.selectedCard!.latitude!, widget.selectedCard!.longitude!),
      ),
    );
  }

  /// 移动到所有标记的可见范围
  void _moveToAllMarkers() {
    if (_mapController == null) return;

    final cardsWithLocation = widget.cards.where((c) => c.hasLocation).toList();
    if (cardsWithLocation.isEmpty) return;

    if (cardsWithLocation.length == 1) {
      _mapController!.moveCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(cardsWithLocation.first.latitude!, cardsWithLocation.first.longitude!),
          15,
        ),
      );
    } else {
      final latitudes = cardsWithLocation.map((c) => c.latitude!).toList();
      final longitudes = cardsWithLocation.map((c) => c.longitude!).toList();

      final minLat = latitudes.reduce((a, b) => a < b ? a : b);
      final maxLat = latitudes.reduce((a, b) => a > b ? a : b);
      final minLng = longitudes.reduce((a, b) => a < b ? a : b);
      final maxLng = longitudes.reduce((a, b) => a > b ? a : b);

      _mapController!.moveCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(minLat, minLng),
            northeast: LatLng(maxLat, maxLng),
          ),
          50.0, // padding
        ),
      );
    }
  }

  /// 构建地图标记
  Set<Marker> _buildMarkers() {
    final markers = <Marker>{};
    final cardsWithLocation = widget.cards.where((c) => c.hasLocation).toList();

    for (final card in cardsWithLocation) {
      final objectId = card.objectId;
      if (objectId == null) continue;

      final isSelected = widget.selectedCard?.objectId == objectId;

      markers.add(Marker(
        position: LatLng(card.latitude!, card.longitude!),
        infoWindow: InfoWindow(
          title: card.locationName,
          snippet: card.time != null ? '时间: ${card.time}' : null,
        ),
        icon: isSelected
            ? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure)
            : BitmapDescriptor.defaultMarker,
        onTap: (markerId) {
          widget.onCardSelected?.call(card);
        },
      ));
    }

    return markers;
  }

  @override
  Widget build(BuildContext context) {
    final cardsWithLocation = widget.cards.where((c) => c.hasLocation).toList();

    // 检查Key是否已配置
    if (!AMapConfig.isConfigured) {
      return _buildPlaceholder('请配置高德地图Key');
    }

    // 无位置数据
    if (cardsWithLocation.isEmpty) {
      return _buildPlaceholder('暂无地图标记');
    }

    return AMapWidget(
          privacyStatement: AMapConfig.privacyStatement,
          initialCameraPosition: CameraPosition(
            target: LatLng(
              cardsWithLocation.first.latitude!,
              cardsWithLocation.first.longitude!,
            ),
            zoom: AMapConfig.defaultZoom,
          ),
          onMapCreated: (controller) {
            _mapController = controller;
            _isMapReady = true;
            // 延迟移动到所有标记
            Future.delayed(const Duration(milliseconds: 500), () {
              _moveToAllMarkers();
            });
          },
          markers: _buildMarkers(),
          onCameraMove: (_) {},
          onCameraMoveEnd: (_) {},
          myLocationStyleOptions: MyLocationStyleOptions(false),
        );
  }

  /// 构建占位符
  Widget _buildPlaceholder(String message) {
    return Container(
      color: AppColors.background,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.map_outlined, size: 48.sp, color: AppColors.textSecondary),
            SizedBox(height: 8.h),
            Text(
              message,
              style: TextStyle(
                fontSize: 14.sp,
                color: AppColors.textSecondary,
              ),
            ),
            if (!AMapConfig.isConfigured) ...[
              SizedBox(height: 8.h),
              Text(
                '申请地址: console.amap.com',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: AppColors.textHint,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}