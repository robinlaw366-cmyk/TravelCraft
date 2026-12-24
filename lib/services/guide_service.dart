import 'package:flutter/foundation.dart';
import '../models/guide.dart';
import '../utils/constants.dart';
import '../utils/cloudbase_client.dart';
import 'auth_service.dart';
import 'service_exception.dart';

/// 攻略服务
class GuideService {
  static const String _modelName = 'Guide';
  static const String _envType = 'prod';

  /// 获取我的攻略列表
  Future<List<Guide>> getMyGuides({
    int limit = Constants.defaultPageSize,
    int skip = 0,
  }) async {
    final userId = AuthService().userId;
    if (userId == null) throw ServiceException.notLoggedIn();

    try {
      final result = await cloudbase.requestStrict(
        'POST',
        '/v1/model/$_envType/$_modelName/list',
        body: {
          'filter': {
            'where': {
              '_openid': {'\$eq': userId},
            },
          },
          'select': {'\$master': true},
          'pageSize': limit,
          'pageNumber': (skip ~/ limit) + 1,
          'orderBy': [
            {'createdAt': 'desc'}
          ],
          'getCount': true,
        },
      );

      if (result != null && result['data'] != null) {
        final records = result['data']['records'] ?? [];
        final List<Guide> guides = [];
        for (final doc in records) {
          try {
            guides.add(_mapToGuide(doc));
          } catch (e) {
            if (kDebugMode) debugPrint('解析攻略失败: $e');
          }
        }
        return guides;
      }

      return [];
    } catch (e) {
      if (kDebugMode) debugPrint('获取攻略列表失败: $e');
      rethrow;
    }
  }

  /// 根据 ID 获取攻略
  Future<Guide?> getGuideById(String id) async {
    try {
      final result = await cloudbase.requestStrict(
        'GET',
        '/v1/model/$_envType/$_modelName/$id/get',
      );

      if (result != null) {
        // 响应结构是 {data: {record: {...}}}
        if (result['data'] != null && result['data']['record'] != null) {
          return _mapToGuide(result['data']['record']);
        } else if (result['record'] != null) {
          return _mapToGuide(result['record']);
        } else if (result['data'] != null) {
          return _mapToGuide(result['data']);
        }
      }

      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('获取攻略详情失败: $e');
      rethrow;
    }
  }

  /// 创建攻略
  Future<Guide?> createGuide(Guide guide) async {
    final userId = AuthService().userId;
    if (userId == null) throw ServiceException.notLoggedIn();

    try {
      final now = DateTime.now();
      // 中国时区午夜时间戳：中国时间 = UTC + 8
      // 中国时间 2026-05-01 00:00:00 = UTC时间 2026-04-30 16:00:00
      final normalizedStartDate = DateTime.utc(
              guide.startDate.year, guide.startDate.month, guide.startDate.day)
          .subtract(const Duration(hours: 8));
      final normalizedEndDate = DateTime.utc(
              guide.endDate.year, guide.endDate.month, guide.endDate.day)
          .subtract(const Duration(hours: 8));

      if (kDebugMode) {
        debugPrint('========== 创建攻略请求 ==========');
        debugPrint('标题: ${guide.title}');
        debugPrint('目的地: ${guide.destination}');
        debugPrint('原始开始日期: ${guide.startDate}');
        debugPrint('中国时区午夜UTC: $normalizedStartDate');
        debugPrint('开始日期毫秒: ${normalizedStartDate.millisecondsSinceEpoch}');
        debugPrint('原始结束日期: ${guide.endDate}');
        debugPrint('中国时区午夜UTC: $normalizedEndDate');
        debugPrint('结束日期毫秒: ${normalizedEndDate.millisecondsSinceEpoch}');
      }

      final result = await cloudbase.requestStrict(
        'POST',
        '/v1/model/$_envType/$_modelName/create',
        body: {
          'data': {
            'title': guide.title,
            'destination': guide.destination,
            'startDate': normalizedStartDate.millisecondsSinceEpoch,
            'endDate': normalizedEndDate.millisecondsSinceEpoch,
            'coverImageUrl': guide.coverImageUrl,
            'coverPresetId': guide.coverPresetId,
            'totalBudget': guide.totalBudget,
          },
        },
      );

      if (kDebugMode) {
        debugPrint('创建攻略响应: $result');
        debugPrint('=================================');
      }

      if (result != null &&
          result['data'] != null &&
          result['data']['id'] != null) {
        return guide.copyWith(
          objectId: result['data']['id'],
          ownerId: userId,
          createdAt: now,
          updatedAt: now,
        );
      }

      throw ServiceException.server('创建攻略无响应');
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('========== 创建攻略异常 ==========');
        debugPrint('错误: $e');
        debugPrint('堆栈: $stackTrace');
        debugPrint('=================================');
      }
      rethrow;
    }
  }

  /// 更新攻略
  Future<Guide?> updateGuide(Guide guide) async {
    if (guide.objectId == null) return null;

    try {
      final now = DateTime.now();
      // 中国时区午夜时间戳
      final normalizedStartDate = DateTime.utc(
              guide.startDate.year, guide.startDate.month, guide.startDate.day)
          .subtract(const Duration(hours: 8));
      final normalizedEndDate = DateTime.utc(
              guide.endDate.year, guide.endDate.month, guide.endDate.day)
          .subtract(const Duration(hours: 8));

      if (kDebugMode) {
        debugPrint('========== 更新攻略请求 ==========');
        debugPrint('ID: ${guide.objectId}');
        debugPrint(
            '中国时区午夜开始: $normalizedStartDate (${normalizedStartDate.millisecondsSinceEpoch})');
        debugPrint(
            '中国时区午夜结束: $normalizedEndDate (${normalizedEndDate.millisecondsSinceEpoch})');
      }

      final result = await cloudbase.requestStrict(
        'PUT',
        '/v1/model/$_envType/$_modelName/update',
        body: {
          'data': {
            'title': guide.title,
            'destination': guide.destination,
            'startDate': normalizedStartDate.millisecondsSinceEpoch,
            'endDate': normalizedEndDate.millisecondsSinceEpoch,
            'coverImageUrl': guide.coverImageUrl,
            'coverPresetId': guide.coverPresetId,
            'totalBudget': guide.totalBudget,
            'updatedAt': now.millisecondsSinceEpoch,
          },
          'filter': {
            'where': {
              '_id': {'\$eq': guide.objectId},
            },
          },
        },
      );

      if (kDebugMode) {
        debugPrint('更新攻略响应: $result');
        debugPrint('=================================');
      }

      if (result != null) {
        return guide.copyWith(updatedAt: now);
      }

      throw ServiceException.server('更新攻略无响应');
    } catch (e) {
      if (kDebugMode) debugPrint('更新攻略失败: $e');
      rethrow;
    }
  }

  /// 删除攻略
  Future<bool> deleteGuide(String id) async {
    try {
      final result = await cloudbase.requestStrict(
        'POST',
        '/v1/model/$_envType/$_modelName/delete',
        body: {
          'filter': {
            'where': {
              '_id': {'\$eq': id},
            },
          },
        },
      );

      if (result != null) {
        await _deleteCardsByGuideId(id);
        return true;
      }

      return false;
    } catch (e) {
      if (kDebugMode) debugPrint('删除攻略失败: $e');
      rethrow;
    }
  }

  /// 获取攻略数量
  Future<int> getGuideCount(String userId) async {
    try {
      final result = await cloudbase.requestStrict(
        'POST',
        '/v1/model/$_envType/$_modelName/list',
        body: {
          'filter': {
            'where': {
              '_openid': {'\$eq': userId},
            },
          },
          'getCount': true,
          'pageSize': 1,
        },
      );

      return result?['data']?['total'] ?? 0;
    } catch (e) {
      return 0;
    }
  }

  /// 删除攻略关联的卡片
  Future<void> _deleteCardsByGuideId(String guideId) async {
    try {
      await cloudbase.requestStrict(
        'POST',
        '/v1/model/$_envType/CardItem/delete',
        body: {
          'filter': {
            'where': {
              'guideId': {'\$eq': guideId},
            },
          },
        },
      );
    } catch (e) {
      if (kDebugMode) debugPrint('删除关联卡片失败: $e');
    }
  }

  /// 将数据库文档转换为 Guide 对象
  Guide _mapToGuide(Map<String, dynamic> data) {
    if (kDebugMode) {
      debugPrint('========== 解析攻略数据 ==========');
      debugPrint('原始数据: $data');
      debugPrint(
          'startDate原始值: ${data['startDate']} (类型: ${data['startDate'].runtimeType})');
      debugPrint(
          'endDate原始值: ${data['endDate']} (类型: ${data['endDate'].runtimeType})');
    }

    DateTime parseDate(dynamic value) {
      if (value == null) {
        if (kDebugMode) debugPrint('日期值为null，使用当前日期');
        return DateTime.now();
      }
      if (value is DateTime) {
        final normalized = DateTime(value.year, value.month, value.day);
        if (kDebugMode) debugPrint('DateTime类型: $value -> 规范化: $normalized');
        return normalized;
      }
      // 处理 MongoDB Extended JSON 格式: { "$date": "..." } 或 { "$date": 123456 }
      if (value is Map) {
        final dateValue = value['\$date'];
        if (dateValue != null) {
          if (kDebugMode) debugPrint('MongoDB Extended JSON格式: $value');
          return parseDate(dateValue); // 递归处理内部值
        }
      }
      if (value is String) {
        try {
          if (kDebugMode) debugPrint('字符串类型日期: $value');
          // 检查是否是 ISO 8601 UTC 格式 (结尾带 Z)
          if (value.endsWith('Z')) {
            // UTC 时间，需要转换为本地时间
            final utcDate = DateTime.parse(value);
            final localDate = utcDate.toLocal();
            final normalized =
                DateTime(localDate.year, localDate.month, localDate.day);
            if (kDebugMode) {
              debugPrint(
                  'UTC字符串: $value -> UTC: $utcDate -> 本地: $localDate -> 规范化: $normalized');
            }
            return normalized;
          } else {
            final parsed = DateTime.parse(value);
            final normalized = DateTime(parsed.year, parsed.month, parsed.day);
            if (kDebugMode) {
              debugPrint('普通字符串: $value -> 解析: $parsed -> 规范化: $normalized');
            }
            return normalized;
          }
        } catch (e) {
          if (kDebugMode) debugPrint('日期字符串解析失败: $value, 错误: $e');
          return DateTime.now();
        }
      }
      if (value is int) {
        // 从毫秒数解析为 UTC 时间
        final utcDate = DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
        // 转换为中国时区（UTC+8）后提取日期
        final chinaDate = utcDate.add(const Duration(hours: 8));
        final normalized =
            DateTime(chinaDate.year, chinaDate.month, chinaDate.day);
        if (kDebugMode) {
          debugPrint('时间戳: $value');
          debugPrint('  UTC时间: $utcDate');
          debugPrint('  中国时区时间: $chinaDate');
          debugPrint('  规范化: $normalized');
        }
        return normalized;
      }
      if (kDebugMode) debugPrint('未知日期格式: $value (${value.runtimeType})');
      return DateTime.now();
    }

    final parsedStartDate = parseDate(data['startDate']);
    final parsedEndDate = parseDate(data['endDate']);

    final guide = Guide(
      objectId: data['_id'] as String?,
      title: data['title'] as String? ?? '',
      destination: data['destination'] as String? ?? '',
      startDate: parsedStartDate,
      endDate: parsedEndDate,
      ownerId: data['_openid'] as String? ?? '',
      coverImageUrl: data['coverImageUrl'] as String?,
      coverPresetId: data['coverPresetId'] as String?,
      totalBudget: data['totalBudget'] is num
          ? (data['totalBudget'] as num).toDouble()
          : double.tryParse('${data['totalBudget'] ?? ''}'),
      createdAt:
          data['createdAt'] != null ? parseDate(data['createdAt']) : null,
      updatedAt:
          data['updatedAt'] != null ? parseDate(data['updatedAt']) : null,
    );

    if (kDebugMode) {
      debugPrint('最终解析结果: startDate=$parsedStartDate, endDate=$parsedEndDate');
      debugPrint('=================================');
    }

    return guide;
  }
}
