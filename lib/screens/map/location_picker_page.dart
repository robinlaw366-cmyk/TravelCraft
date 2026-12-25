import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/map_service.dart';
import '../../widgets/common/app_toast.dart';
import '../../widgets/ui/glass_surface.dart';
import '../../theme/app_tokens.dart';
import '../../utils/experience_rules.dart';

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

  final TextEditingController _nameController = TextEditingController();
  bool _locating = false;
  static const _purposeKey = 'location_purpose_explained_v1';

  List<PlaceResult> _searchResults = [];
  bool _isSearching = false;
  bool _showSearchResults = false;

  @override
  void initState() {
    super.initState();
    _selectedName = widget.initialName ?? '';
    _nameController.text = _selectedName;
    // 打开地图不预请求定位（规格第八节）：只有点「定位到我」才走权限流程。
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      final (lat, lng) = CoordinateConverter.gcj02ToWgs84(
          widget.initialLatitude!, widget.initialLongitude!);
      _selectedPosition = LatLng(lat, lng);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _nameController.dispose();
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

  /// 定位到我：用到才请求。先说明用途（记住已说明），
  /// 拒绝/服务关闭给去设置与手动替代，不反复弹系统请求。
  Future<void> _locateMe() async {
    if (_locating) return;
    final prefs = await SharedPreferences.getInstance();
    var explained = prefs.getBool(_purposeKey) ?? false;
    if (!explained) {
      if (!mounted) return;
      final go = await _explainPurpose();
      if (go != true) return; // 用户选手动选点，不请求权限
      explained = true;
      await prefs.setBool(_purposeKey, true);
    }
    setState(() => _locating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      var permission = await Geolocator.checkPermission();
      var action = locationNextAction(
        purposeExplained: explained,
        serviceEnabled: serviceEnabled,
        permission: permission.name,
      );
      if (action == LocationNextAction.openLocationSettings) {
        if (mounted) {
          await _fallbackDialog(
            title: '定位服务未开启',
            content: '开启后可以把地图移到你附近选点；也可以直接搜索或拖动地图手动选点。',
            settingsLabel: '去开启定位',
            onSettings: Geolocator.openLocationSettings,
          );
        }
        return;
      }
      if (action == LocationNextAction.requestPermission) {
        permission = await Geolocator.requestPermission();
        action = locationNextAction(
          purposeExplained: true,
          serviceEnabled: true,
          permission: permission.name,
        );
        // 请求后仍 denied 视为拒绝，走替代路径不再重复请求。
        if (action == LocationNextAction.requestPermission) {
          action = LocationNextAction.deniedFallback;
        }
      }
      if (action == LocationNextAction.deniedFallback) {
        if (mounted) {
          await _fallbackDialog(
            title: '没有定位权限',
            content: '可以在系统设置里允许「旅记」使用定位；'
                '也可以搜索地点、拖动地图，或在下方手填名称手动选点。',
            settingsLabel: '去设置开启',
            onSettings: Geolocator.openAppSettings,
          );
        }
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (!mounted) return;
      final here = LatLng(position.latitude, position.longitude);
      setState(() => _selectedPosition = here);
      _mapController.move(here, 16);
    } catch (_) {
      if (mounted) {
        AppToast.error(context, message: '定位失败，可以搜索或拖动地图手动选点');
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// 请求前先说明用途；返回 true 才继续请求系统权限。
  Future<bool?> _explainPurpose() {
    final t = context.tokens;
    return showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: t.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20.w, 4.h, 20.w, 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('用一下你的位置？',
                  style: TextStyle(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w600,
                      color: t.ink)),
              SizedBox(height: 8.h),
              Text(
                '只用来把地图移到你附近，方便选点。位置不会保存，也不会上传。'
                '不授权也能搜索地点或拖动地图手动选点。',
                style: TextStyle(
                    fontSize: 14.sp, height: 1.5, color: t.inkSecondary),
              ),
              SizedBox(height: 16.h),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext, true),
                style: FilledButton.styleFrom(
                  backgroundColor: t.buttonTintStrong,
                  foregroundColor: t.buttonForeground,
                  minimumSize: Size(double.infinity, 48.h),
                ),
                child: const Text('继续定位'),
              ),
              SizedBox(height: 8.h),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext, false),
                style: TextButton.styleFrom(
                    minimumSize: Size(double.infinity, 44.h)),
                child: const Text('不用了，手动选点'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 拒绝/服务关闭后的替代路径：去设置或手动选点。
  Future<void> _fallbackDialog({
    required String title,
    required String content,
    required String settingsLabel,
    required Future<bool> Function() onSettings,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('手动选点'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await onSettings();
            },
            child: Text(settingsLabel),
          ),
        ],
      ),
    );
  }

  void _confirmSelection() {
    if (!mounted) return;
    if (_selectedPosition == null) {
      AppToast.error(context, message: '请在地图上选择位置');
      return;
    }
    final (lat, lng) = CoordinateConverter.wgs84ToGcj02(
        _selectedPosition!.latitude, _selectedPosition!.longitude);
    final manualName = _nameController.text.trim();
    Navigator.of(context).pop(LocationResult(
      name: manualName.isNotEmpty
          ? manualName
          : (_selectedName.isNotEmpty ? _selectedName : '选中位置'),
      address: '',
      latitude: lat,
      longitude: lng,
    ));
  }

  @override
  Widget build(BuildContext context) {
    // 顶栏/搜索框玻璃材质由 adaptive_liquid_glass 绘制。
    return Scaffold(
      appBar: AppBar(
        title: const Text('选择位置'),
        elevation: 0,
        backgroundColor: Colors.transparent,
        flexibleSpace: const GlassSurface(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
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
            right: 16.w,
            bottom: 150.h,
            child: Semantics(
              button: true,
              label: '定位到我',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _locateMe,
                child: GlassSurface(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: _locating
                        ? Padding(
                            padding: const EdgeInsets.all(14),
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: context.tokens.primary),
                          )
                        : Icon(CupertinoIcons.location,
                            color: context.tokens.primary, size: 22),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16.w,
            right: 16.w,
            bottom: 16.h,
            child: _buildInfoCard(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return GlassSurface(
      borderRadius: BorderRadius.circular(999),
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
                      constraints:
                          const BoxConstraints(minWidth: 44, minHeight: 44),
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
          SizedBox(height: 10.h),
          TextField(
            controller: _nameController,
            style: TextStyle(fontSize: 14.sp, color: context.tokens.ink),
            decoration: InputDecoration(
              hintText: '地点名称（可手填，搜不到时用这个）',
              hintStyle:
                  TextStyle(fontSize: 13.sp, color: context.tokens.inkHint),
              filled: true,
              fillColor: context.tokens.cardAlt,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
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
