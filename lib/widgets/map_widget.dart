import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:latlong2/latlong.dart';

import '../models/card_item.dart';
import '../services/map_service.dart';
import '../theme/app_tokens.dart';
import '../utils/card_order.dart';
import 'ui/map_ambience_background.dart';

/// 开源地图组件（flutter_map + OpenStreetMap 瓦片，无需 key）。
///
/// 与卡片列表同屏联动：
/// - 标记带序号（与列表展示顺序一致），珊瑚虚线按行程顺序连线；
/// - 点标记回调 [onCardSelected]，由详情页滚动列表到对应卡片并高亮；
/// - 外部选中变化（点卡片）时地图聚焦到该标记；
/// - 无坐标卡片不打标记，列表侧点击时由详情页提示。
///
/// 卡片坐标是存储格式 GCJ-02，显示前转 WGS-84。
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
  final MapController _mapController = MapController();
  bool _isMapReady = false;

  LatLng _toWgs(CardItem card) {
    final (lat, lng) =
        CoordinateConverter.gcj02ToWgs84(card.latitude!, card.longitude!);
    return LatLng(lat, lng);
  }

  @override
  void didUpdateWidget(MapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isMapReady) return;
    if (!isSameCard(widget.selectedCard, oldWidget.selectedCard)) {
      // 选中变化优先聚焦标记，不再全图适配把焦点冲掉。
      _moveToSelectedCard();
    } else if (widget.cards != oldWidget.cards) {
      Future.delayed(const Duration(milliseconds: 100), _moveToAllMarkers);
    }
  }

  void _moveToSelectedCard() {
    final card = widget.selectedCard;
    if (card == null || !card.hasLocation) return;
    final zoom = _mapController.camera.zoom;
    _mapController.move(_toWgs(card), zoom < 13.5 ? 13.5 : zoom);
  }

  void _moveToAllMarkers() {
    if (!mounted || !_isMapReady) return;
    final points = locatedInDisplayOrder(widget.cards).map(_toWgs).toList();
    if (points.isEmpty) return;
    if (points.length == 1) {
      _mapController.move(points.first, 15);
    } else {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.all(50),
        ),
      );
    }
  }

  List<Marker> _buildMarkers() {
    final located = locatedInDisplayOrder(widget.cards);
    return [
      for (var i = 0; i < located.length; i++) _buildMarker(located[i], i + 1),
    ];
  }

  Marker _buildMarker(CardItem card, int sequence) {
    final tokens = context.tokens;
    final isSelected = isSameCard(widget.selectedCard, card);
    final pinColor = isSelected ? tokens.primary : tokens.accent;
    return Marker(
      point: _toWgs(card),
      width: 44,
      height: 44,
      alignment: Alignment.topCenter,
      child: Semantics(
        button: true,
        label: '第$sequence站 ${card.locationName}${isSelected ? '，已选中' : ''}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onCardSelected?.call(card),
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Icon(
                CupertinoIcons.placemark_fill,
                size: isSelected ? 42 : 34,
                color: pinColor,
                shadows: [
                  Shadow(
                    color: tokens.shadow.withValues(alpha: 0.35),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              Positioned(
                top: isSelected ? 7 : 5,
                child: Text(
                  '$sequence',
                  style: TextStyle(
                    fontSize: isSelected ? 13 : 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final located = locatedInDisplayOrder(widget.cards);
    if (located.isEmpty) {
      return _buildPlaceholder(
        widget.cards.isEmpty ? '添加行程后，这里会显示地图' : '暂无地图标记（站点还没有坐标）',
      );
    }

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: _toWgs(located.first),
        initialZoom: MapConfig.defaultZoom,
        onMapReady: () {
          _isMapReady = true;
          Future.delayed(const Duration(milliseconds: 500), _moveToAllMarkers);
        },
      ),
      children: [
        TileLayer(
          urlTemplate: MapConfig.tileUrlTemplate,
          userAgentPackageName: 'com.travelcraft.app',
        ),
        if (located.length > 1)
          PolylineLayer(
            polylines: [
              Polyline(
                points: located.map(_toWgs).toList(),
                color: context.tokens.route.withValues(alpha: 0.85),
                strokeWidth: 3,
                pattern: StrokePattern.dashed(segments: const [8, 6]),
              ),
            ],
          ),
        MarkerLayer(markers: _buildMarkers()),
        const RichAttributionWidget(
          attributions: [
            TextSourceAttribution('© OpenStreetMap contributors'),
          ],
        ),
      ],
    );
  }

  Widget _buildPlaceholder(String message) {
    return Container(
      decoration: BoxDecoration(gradient: context.tokens.mapGradient),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const RouteMotif(),
            SizedBox(height: 8.h),
            Text(
              message,
              style: TextStyle(
                  fontSize: 14.sp, color: context.tokens.inkSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
