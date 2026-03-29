import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:amap_flutter_map_plus_x/amap_flutter_map.dart';
import 'package:amap_flutter_base_plus/amap_flutter_base_plus.dart';

import '../../services/amap_config.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_toast.dart';

/// 位置选择结果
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
/// 使用高德地图选择位置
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
  AMapController? _mapController;
  LatLng? _selectedPosition;
  String _selectedName = '';
  String _selectedAddress = '';
  final TextEditingController _searchController = TextEditingController();

  // POI搜索相关
  List<PoiItem> _searchResults = [];
  bool _isSearching = false;
  bool _showSearchResults = false;
  Timer? _searchDebounceTimer;

  @override
  void initState() {
    super.initState();
    _selectedName = widget.initialName ?? '';
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      _selectedPosition = LatLng(widget.initialLatitude!, widget.initialLongitude!);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounceTimer?.cancel();
    super.dispose();
  }

  /// 执行POI搜索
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

    try {
      // 如果有当前位置，使用周边搜索；否则使用关键字搜索
      String? location;
      if (_selectedPosition != null) {
        location = '${_selectedPosition!.longitude},${_selectedPosition!.latitude}';
      }

      final results = await PoiService.search(
        keywords: keywords,
        location: location,
      );

      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    } catch (e) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
    }
  }

  /// 选择POI搜索结果
  void _selectPoiItem(PoiItem item) {
    if (!mounted) return;

    final result = LocationResult(
      name: item.name,
      address: item.fullAddress,
      latitude: item.latitude,
      longitude: item.longitude,
    );

    // 直接返回选择结果
    Navigator.of(context).pop(result);
  }

  /// 确认选择
  void _confirmSelection() {
    if (!mounted) return;

    if (_selectedPosition == null) {
      AppToast.error(context, message: '请在地图上选择位置');
      return;
    }

    final result = LocationResult(
      name: _selectedName.isNotEmpty ? _selectedName : '选中位置',
      address: _selectedAddress,
      latitude: _selectedPosition!.latitude,
      longitude: _selectedPosition!.longitude,
    );

    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('选择位置'),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF667eea), Color(0xFF764ba2)],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _selectedPosition != null ? _confirmSelection : null,
            child: Text(
              '确定',
              style: TextStyle(
                fontSize: 16.sp,
                color: _selectedPosition != null ? Colors.white : Colors.white54,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // 搜索框
          _buildSearchBar(),

          // 地图
          Expanded(
            child: Stack(
              children: [
                _buildMap(),
                // 中心标记
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 40.sp,
                        color: AppColors.primary,
                      ),
                      Container(
                        width: 10.w,
                        height: 10.w,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.3),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
                // 底部信息卡
                Positioned(
                  left: 16.w,
                  right: 16.w,
                  bottom: 16.h,
                  child: _buildInfoCard(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建搜索框
  Widget _buildSearchBar() {
    return Container(
      padding: EdgeInsets.all(12.r),
      color: Colors.white,
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: '搜索地点',
              hintStyle: TextStyle(fontSize: 14.sp, color: AppColors.textHint),
              prefixIcon: Icon(Icons.search, color: AppColors.textSecondary, size: 20.sp),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear, color: AppColors.textSecondary, size: 20.sp),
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
              fillColor: Colors.grey[100],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: BorderSide.none,
              ),
              contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            ),
            onSubmitted: _performSearch,
            onChanged: (value) {
              setState(() {});
              // 输入时防抖搜索（500ms延迟）
              _searchDebounceTimer?.cancel();
              if (value.length >= 2) {
                _searchDebounceTimer = Timer(const Duration(milliseconds: 500), () {
                  _performSearch(value);
                });
              } else {
                setState(() {
                  _searchResults = [];
                  _showSearchResults = false;
                });
              }
            },
          ),
          // 搜索结果列表
          if (_showSearchResults && _searchResults.isNotEmpty)
            Container(
              constraints: BoxConstraints(maxHeight: 200.h),
              margin: EdgeInsets.only(top: 8.h),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: _searchResults.length,
                itemBuilder: (context, index) {
                  final item = _searchResults[index];
                  return ListTile(
                    leading: Icon(Icons.place, color: const Color(0xFF667eea), size: 24.sp),
                    title: Text(
                      item.name,
                      style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      item.fullAddress,
                      style: TextStyle(fontSize: 12.sp, color: AppColors.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _selectPoiItem(item),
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
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF667eea)),
                  ),
                ),
              ),
            ),
          if (_showSearchResults && !_isSearching && _searchResults.isEmpty && _searchController.text.isNotEmpty)
            Padding(
              padding: EdgeInsets.all(16.r),
              child: Text(
                '未找到相关地点',
                style: TextStyle(fontSize: 14.sp, color: AppColors.textSecondary),
              ),
            ),
        ],
      ),
    );
  }

  /// 构建地图
  Widget _buildMap() {
    if (!AMapConfig.isConfigured) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.map_outlined, size: 48.sp, color: AppColors.textSecondary),
            SizedBox(height: 8.h),
            Text(
              '请配置高德地图Key',
              style: TextStyle(fontSize: 14.sp, color: AppColors.textSecondary),
            ),
            Text(
              '申请地址: console.amap.com',
              style: TextStyle(fontSize: 12.sp, color: AppColors.textHint),
            ),
          ],
        ),
      );
    }

    return AMapWidget(
      privacyStatement: AMapConfig.privacyStatement,
      initialCameraPosition: CameraPosition(
        target: _selectedPosition ?? const LatLng(AMapConfig.defaultLatitude, AMapConfig.defaultLongitude),
        zoom: 15,
      ),
      onMapCreated: (controller) {
        _mapController = controller;
      },
      onCameraMove: (position) {
        _selectedPosition = position.target;
      },
      onCameraMoveEnd: (position) {
        // 地图停止移动时，更新选中位置
        setState(() {
          // 可以在这里进行逆地理编码获取地址
        });
      },
      myLocationStyleOptions: MyLocationStyleOptions(true),
      markers: _selectedPosition != null
          ? {
              Marker(
                position: _selectedPosition!,
              ),
            }
          : {},
    );
  }

  /// 构建底部信息卡
  Widget _buildInfoCard() {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.location_on, color: const Color(0xFF667eea), size: 20.sp),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  _selectedName.isNotEmpty ? _selectedName : '移动地图选择位置',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (_selectedAddress.isNotEmpty) ...[
            SizedBox(height: 8.h),
            Text(
              _selectedAddress,
              style: TextStyle(
                fontSize: 12.sp,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (_selectedPosition != null) ...[
            SizedBox(height: 8.h),
            Text(
              '经度: ${_selectedPosition!.longitude.toStringAsFixed(6)}, 纬度: ${_selectedPosition!.latitude.toStringAsFixed(6)}',
              style: TextStyle(
                fontSize: 10.sp,
                color: AppColors.textHint,
              ),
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