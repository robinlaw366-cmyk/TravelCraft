import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:latlong2/latlong.dart';

import '../../services/map_service.dart';
import '../../widgets/common/app_toast.dart';
import '../../widgets/ui/glass_surface.dart';
import '../../theme/app_tokens.dart';

/// 位置选择结果（坐标为存储格式 GCJ-02，与历史数据一致）
class LocationResult {
  final String name;
  final String address;
  final double latitude;
  final double longitude;

  const LocationResult({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });
}

/// 位置选择页面
/// 使用 OpenStreetMap（flutter_map）选点，Nominatim 搜索，无需 key。
class LocationPickerPage extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final String? initialName;

  const LocationPickerPage({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.initialName,
  });

  @override
  State<LocationPickerPage> createState() => _LocationPickerPageState();
}

class _LocationPickerPageState extends State<LocationPickerPage> {
  final MapController _mapController = MapController();
  LatLng? _selectedPosition; // WGS-84（地图坐标）
  String _selectedName = '';
  final TextEditingController _searchController = TextEditingController();

  List<PlaceResult> _searchResults = [];
  bool _isSearching = false;
  bool _showSearchResults = false;

  @override
  void initState() {
    super.initState();
    _selectedName = widget.initialName ?? '';
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      final (lat, lng) = CoordinateConverter.gcj02ToWgs84(
          widget.initialLatitude!, widget.initialLongitude!);
      _selectedPosition = LatLng(lat, lng);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// 执行地点搜索。
  ///
  /// Nominatim 政策禁止自动补全式请求，只在用户提交搜索时调用。
  Future<void> _performSearch(String keywords) async {
    if (keywords.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _showSearchResults = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _showSearchResults = true;
    });

    final results = await PlaceSearchService.search(
      keywords: keywords,
      nearLatitude: _selectedPosition?.latitude,
      nearLongitude: _selectedPosition?.longitude,
    );

    if (!mounted) return;
    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
  }

  void _selectPlace(PlaceResult item) {
    if (!mounted) return;
    // Nominatim 返回 WGS-84，转存储格式 GCJ-02
    final (lat, lng) =
        CoordinateConverter.wgs84ToGcj02(item.latitude, item.longitude);
    Navigator.of(context).pop(LocationResult(
      name: item.name,
      address: item.fullAddress,
      latitude: lat,
      longitude: lng,
    ));
  }

  void _confirmSelection() {
    if (!mounted) return;
    if (_selectedPosition == null) {
      AppToast.error(context, message: '请在地图上选择位置');
      return;
    }
    final (lat, lng) = CoordinateConverter.wgs84ToGcj02(
        _selectedPosition!.latitude, _selectedPosition!.longitude);
    Navigator.of(context).pop(LocationResult(
      name: _selectedName.isNotEmpty ? _selectedName : '选中位置',
      address: '',
      latitude: lat,
      longitude: lng,
    ));
  }

  @override
  Widget build(BuildContext context) {
    // 顶栏与搜索框同组共享 backdrop 采样。
    return BackdropGroup(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('选择位置'),
          elevation: 0,
          backgroundColor: Colors.transparent,
          flexibleSpace: const GlassSurface(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
            backdrop: GlassBackdrop.map,
            child: SizedBox.expand(),
          ),
          actions: [
            TextButton(
              onPressed: _selectedPosition != null ? _confirmSelection : null,
              child: Text(
                '确定',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: _selectedPosition != null
                      ? context.tokens.primary
                      : context.tokens.inkHint,
                ),
              ),
            ),
          ],
        ),
        body: Stack(
          children: [
            Positioned.fill(child: _buildMap()),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.placemark_fill,
                      size: 40.sp, color: context.tokens.accent),
                  Container(
                    width: 10.w,
                    height: 10.w,
                    decoration: BoxDecoration(
                      color: context.tokens.accent.withValues(alpha: 0.3),
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
            // 悬浮玻璃搜索框（导航层）
            Positioned(
              left: 16.w,
              right: 16.w,
              top: 12.h,
              child: _buildSearchBar(),
            ),
            Positioned(
              left: 16.w,
              right: 16.w,
              bottom: 16.h,
              child: _buildInfoCard(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return GlassSurface(
      borderRadius: BorderRadius.circular(999),
      backdrop: GlassBackdrop.map,
      padding: EdgeInsets.all(8.r),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: '搜索地点（输入后点搜索）',
              hintStyle:
                  TextStyle(fontSize: 14.sp, color: context.tokens.inkHint),
              prefixIcon: Icon(CupertinoIcons.search,
                  color: context.tokens.inkSecondary, size: 20.sp),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(CupertinoIcons.xmark,
                          color: context.tokens.inkSecondary, size: 20.sp),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchResults = [];
                          _showSearchResults = false;
                        });
                      },
                    )
                  : null,
              filled: true,
              fillColor: context.tokens.card.withValues(alpha: 0.55),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            ),
            onSubmitted: _performSearch,
            onChanged: (_) => setState(() {}),
          ),
          if (_showSearchResults && _searchResults.isNotEmpty)
            Container(
              constraints: BoxConstraints(maxHeight: 200.h),
              margin: EdgeInsets.only(top: 8.h),
              decoration: BoxDecoration(
                color: context.tokens.card,
                borderRadius: BorderRadius.circular(14.r),
                boxShadow: context.tokens.raisedShadow,
              ),
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: _searchResults.length,
                itemBuilder: (context, index) {
                  final item = _searchResults[index];
                  return ListTile(
                    leading: Icon(CupertinoIcons.placemark_fill,
                        color: context.tokens.primary, size: 24.sp),
                    title: Text(
                      item.name,
                      style: TextStyle(
                          fontSize: 14.sp, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      item.fullAddress,
                      style: TextStyle(
                          fontSize: 12.sp, color: context.tokens.inkSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _selectPlace(item),
                  );
                },
              ),
            ),
          if (_showSearchResults && _isSearching)
            Padding(
              padding: EdgeInsets.all(16.r),
              child: Center(
                child: SizedBox(
                  width: 20.sp,
                  height: 20.sp,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(context.tokens.primary),
                  ),
                ),
              ),
            ),
          if (_showSearchResults &&
              !_isSearching &&
              _searchResults.isEmpty &&
              _searchController.text.isNotEmpty)
            Padding(
              padding: EdgeInsets.all(16.r),
              child: Text(
                '未找到相关地点',
                style: TextStyle(
                    fontSize: 14.sp, color: context.tokens.inkSecondary),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMap() {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: _selectedPosition ??
            const LatLng(MapConfig.defaultLatitude, MapConfig.defaultLongitude),
        initialZoom: 15,
        onPositionChanged: (camera, hasGesture) {
          _selectedPosition = camera.center;
        },
      ),
      children: [
        TileLayer(
          urlTemplate: MapConfig.tileUrlTemplate,
          userAgentPackageName: 'com.travelcraft.app',
        ),
        const RichAttributionWidget(
          attributions: [
            TextSourceAttribution('© OpenStreetMap contributors'),
          ],
        ),
      ],
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: context.tokens.raisedShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.placemark_fill,
                  color: context.tokens.primary, size: 20.sp),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  _selectedName.isNotEmpty ? _selectedName : '移动地图选择位置',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w600,
                    color: context.tokens.ink,
                  ),
                ),
              ),
            ],
          ),
          if (_selectedPosition != null) ...[
            SizedBox(height: 8.h),
            Text(
              '经度: ${_selectedPosition!.longitude.toStringAsFixed(6)}, 纬度: ${_selectedPosition!.latitude.toStringAsFixed(6)}',
              style: TextStyle(
                  fontSize: 13.sp, color: context.tokens.inkSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

/// 显示位置选择器的便捷方法
Future<LocationResult?> showLocationPicker(
  BuildContext context, {
  double? initialLatitude,
  double? initialLongitude,
  String? initialName,
}) async {
  return await Navigator.of(context).push<LocationResult>(
    MaterialPageRoute(
      builder: (context) => LocationPickerPage(
        initialLatitude: initialLatitude,
        initialLongitude: initialLongitude,
        initialName: initialName,
      ),
    ),
  );
}
