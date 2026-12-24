import 'package:flutter/foundation.dart';
import '../models/card_item.dart';
import '../utils/cloudbase_client.dart';
import 'service_exception.dart';

/// 卡片服务
///
/// 使用 CloudBase 数据模型进行卡片的 CRUD 操作
class CardService {
  static const String _modelName = 'CardItem';
  static const String _envType = 'prod';

  /// 将时间字符串 "HH:mm" 转换为毫秒数
  /// CloudBase Time 类型需要毫秒数格式
  int? _timeToMilliseconds(String? timeStr) {
    if (timeStr == null || timeStr.isEmpty) return null;
    try {
      final parts = timeStr.split(':');
      if (parts.length >= 2) {
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        // 转换为毫秒数：小时*3600*1000 + 分钟*60*1000
        return (hour * 3600 + minute * 60) * 1000;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('时间转换失败: $e');
    }
    return null;
  }

  /// 获取指定攻略的所有卡片
  Future<List<CardItem>> getCardsByGuideId(String guideId) async {
    try {
      final result = await cloudbase.requestStrict(
        'POST',
        '/v1/model/$_envType/$_modelName/list',
        body: {
          'filter': {
            'where': {
              'guideId': {'\$eq': guideId},
            },
          },
          'select': {'\$master': true},
          'orderBy': [
            {'sortOrder': 'asc'}
          ],
          'pageSize': 100,
          'getCount': true,
        },
      );

      if (result != null && result['data'] != null) {
        final records = result['data']['records'] ?? [];
        final List<CardItem> cards = [];
        for (final doc in records) {
          try {
            cards.add(_mapToCardItem(doc));
          } catch (e) {
            if (kDebugMode) debugPrint('解析卡片失败: $e');
          }
        }
        return cards;
      }

      return [];
    } catch (e) {
      if (kDebugMode) debugPrint('获取卡片列表失败: $e');
      rethrow;
    }
  }

  /// 创建卡片
  Future<CardItem?> createCard(CardItem card) async {
    try {
      final now = DateTime.now();
      // 中国时区午夜时间戳
      final chinaMidnight = DateTime.utc(
              card.travelDate.year, card.travelDate.month, card.travelDate.day)
          .subtract(const Duration(hours: 8));

      final data = {
        'type': card.type.name,
        'locationName': card.locationName,
        'travelDate': chinaMidnight.millisecondsSinceEpoch,
        'time': _timeToMilliseconds(card.time),
        'latitude': card.latitude,
        'longitude': card.longitude,
        'sortOrder': card.sortOrder,
        'guideId': card.guideId,
        if (card.nextTransport != null)
          'nextTransport': card.nextTransport!.name,
        if (card.nextTransport != null)
          'nextTransportNotes': card.nextTransportNotes ?? '',
        if (card.transportDistance != null)
          'transportDistance': card.transportDistance,
        if (card.transportDuration != null)
          'transportDuration': card.transportDuration,
        if (card.estimatedCost != null) 'estimatedCost': card.estimatedCost,
      };

      if (kDebugMode) {
        debugPrint('========== 创建卡片请求 ==========');
        debugPrint('URL: /v1/model/$_envType/$_modelName/create');
        debugPrint('请求数据: $data');
        debugPrint(
            'travelDate: ${card.travelDate.year}-${card.travelDate.month}-${card.travelDate.day}');
        debugPrint('中国时区午夜UTC: $chinaMidnight');
        debugPrint('时间戳: ${chinaMidnight.millisecondsSinceEpoch}');
      }

      final result = await cloudbase.requestStrict(
        'POST',
        '/v1/model/$_envType/$_modelName/create',
        body: {'data': data},
      );

      if (kDebugMode) {
        debugPrint('响应结果: $result');
        debugPrint('=================================');
      }

      if (result != null &&
          result['data'] != null &&
          result['data']['id'] != null) {
        return card.copyWith(
          objectId: result['data']['id'],
          createdAt: now,
        );
      }

      throw ServiceException.server('创建卡片无响应');
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('========== 创建卡片失败 ==========');
        debugPrint('错误: $e');
        debugPrint('堆栈: $stackTrace');
        debugPrint('=================================');
      }
      // 以前超时会假设创建成功并返回无 objectId 的卡片，后续更新/删除
      // 都会静默失败；现在如实抛错，让 UI 提示用户重试。
      rethrow;
    }
  }

  /// 批量创建卡片
  Future<List<CardItem>> createCards(List<CardItem> cards) async {
    if (cards.isEmpty) return [];

    try {
      final now = DateTime.now();
      final dataList = cards.map((card) {
        final chinaMidnight = DateTime.utc(card.travelDate.year,
                card.travelDate.month, card.travelDate.day)
            .subtract(const Duration(hours: 8));
        return {
          'type': card.type.name,
          'locationName': card.locationName,
          'travelDate': chinaMidnight.millisecondsSinceEpoch,
          'time': _timeToMilliseconds(card.time),
          'latitude': card.latitude,
          'longitude': card.longitude,
          'sortOrder': card.sortOrder,
          'guideId': card.guideId,
          if (card.nextTransport != null)
            'nextTransport': card.nextTransport!.name,
          if (card.nextTransport != null)
            'nextTransportNotes': card.nextTransportNotes ?? '',
          if (card.transportDistance != null)
            'transportDistance': card.transportDistance,
          if (card.transportDuration != null)
            'transportDuration': card.transportDuration,
          if (card.estimatedCost != null) 'estimatedCost': card.estimatedCost,
        };
      }).toList();

      final result = await cloudbase.requestStrict(
        'POST',
        '/v1/model/$_envType/$_modelName/createMany',
        body: {'data': dataList},
      );

      if (result != null &&
          result['data'] != null &&
          result['data']['idList'] != null) {
        final idList = List<String>.from(result['data']['idList']);
        final createdCards = <CardItem>[];
        for (int i = 0; i < cards.length && i < idList.length; i++) {
          createdCards.add(cards[i].copyWith(
            objectId: idList[i],
            createdAt: now,
          ));
        }
        return createdCards;
      }

      throw ServiceException.server('批量创建卡片无响应');
    } catch (e) {
      if (kDebugMode) debugPrint('批量创建卡片失败: $e');
      rethrow;
    }
  }

  /// 更新卡片
  Future<CardItem?> updateCard(CardItem card) async {
    if (card.objectId == null) return null;

    try {
      final chinaMidnight = DateTime.utc(
              card.travelDate.year, card.travelDate.month, card.travelDate.day)
          .subtract(const Duration(hours: 8));

      final result = await cloudbase.requestStrict(
        'PUT',
        '/v1/model/$_envType/$_modelName/update',
        body: {
          'data': {
            'type': card.type.name,
            'locationName': card.locationName,
            'travelDate': chinaMidnight.millisecondsSinceEpoch,
            'time': _timeToMilliseconds(card.time),
            'latitude': card.latitude,
            'longitude': card.longitude,
            'sortOrder': card.sortOrder,
            // 显式写 null 才能清除（删交通、优化后清旧指标、清空花费）；
            // 省略字段在云端等于不修改，旧值会一直留着。
            'nextTransport': card.nextTransport?.name,
            'nextTransportNotes': card.nextTransportNotes ?? '',
            'transportDistance': card.transportDistance,
            'transportDuration': card.transportDuration,
            'estimatedCost': card.estimatedCost,
          },
          'filter': {
            'where': {
              '_id': {'\$eq': card.objectId},
            },
          },
        },
      );

      if (result != null) {
        return card;
      }

      throw ServiceException.server('更新卡片无响应');
    } catch (e) {
      if (kDebugMode) debugPrint('更新卡片失败: $e');
      rethrow;
    }
  }

  /// 删除卡片
  Future<bool> deleteCard(String id) async {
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

      return result != null;
    } catch (e) {
      if (kDebugMode) debugPrint('删除卡片失败: $e');
      rethrow;
    }
  }

  /// 删除指定攻略的所有卡片
  Future<bool> deleteCardsByGuideId(String guideId) async {
    try {
      final result = await cloudbase.requestStrict(
        'POST',
        '/v1/model/$_envType/$_modelName/delete',
        body: {
          'filter': {
            'where': {
              'guideId': {'\$eq': guideId},
            },
          },
        },
      );

      return result != null;
    } catch (e) {
      if (kDebugMode) debugPrint('删除攻略卡片失败: $e');
      rethrow;
    }
  }

  /// 批量删除卡片
  Future<bool> deleteCards(List<String> cardIds) async {
    if (cardIds.isEmpty) return true;

    try {
      final result = await cloudbase.requestStrict(
        'POST',
        '/v1/model/$_envType/$_modelName/deleteMany',
        body: {
          'filter': {
            'where': {
              '_id': {'\$in': cardIds},
            },
          },
        },
      );

      return result != null;
    } catch (e) {
      if (kDebugMode) debugPrint('批量删除卡片失败: $e');
      rethrow;
    }
  }

  /// 批量更新卡片
  Future<bool> updateCards(List<CardItem> cards) async {
    if (cards.isEmpty) return true;

    try {
      for (final card in cards) {
        if (card.objectId == null) continue;

        final chinaMidnight = DateTime.utc(card.travelDate.year,
                card.travelDate.month, card.travelDate.day)
            .subtract(const Duration(hours: 8));
        await cloudbase.requestStrict(
          'PUT',
          '/v1/model/$_envType/$_modelName/update',
          body: {
            'data': {
              'type': card.type.name,
              'locationName': card.locationName,
              'travelDate': chinaMidnight.millisecondsSinceEpoch,
              'time': _timeToMilliseconds(card.time),
              'latitude': card.latitude,
              'longitude': card.longitude,
              'sortOrder': card.sortOrder,
              'nextTransport': card.nextTransport?.name,
              'nextTransportNotes': card.nextTransportNotes ?? '',
              'transportDistance': card.transportDistance,
              'transportDuration': card.transportDuration,
              'estimatedCost': card.estimatedCost,
            },
            'filter': {
              'where': {
                '_id': {'\$eq': card.objectId},
              },
            },
          },
        );
      }

      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('批量更新卡片失败: $e');
      rethrow;
    }
  }

  /// 将数据库文档转换为 CardItem 对象
  CardItem _mapToCardItem(Map<String, dynamic> data) {
    // 解析日期字段，支持多种格式，规范化为只保留年月日
    DateTime parseDate(dynamic value) {
      if (value == null) return DateTime.now();
      if (value is DateTime) {
        return DateTime(value.year, value.month, value.day);
      }
      // 处理 MongoDB Extended JSON 格式
      if (value is Map) {
        final dateValue = value['\$date'];
        if (dateValue != null) {
          return parseDate(dateValue);
        }
      }
      if (value is String) {
        try {
          final parsed = DateTime.parse(value);
          // 如果是 UTC 时间字符串，提取 UTC 日期
          if (value.endsWith('Z')) {
            return DateTime(parsed.year, parsed.month, parsed.day);
          }
          return DateTime(parsed.year, parsed.month, parsed.day);
        } catch (_) {
          return DateTime.now();
        }
      }
      // 如果是 Timestamp (毫秒数)，转换为中国时区后提取日期
      if (value is int) {
        final utcDate = DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
        // 转换为中国时区（UTC+8）
        final chinaDate = utcDate.add(const Duration(hours: 8));
        return DateTime(chinaDate.year, chinaDate.month, chinaDate.day);
      }
      return DateTime.now();
    }

    // 安全转换数值类型
    int? parseInt(dynamic value) {
      if (value == null) return null;
      if (value is int) return value;
      if (value is double) return value.toInt();
      if (value is String) return int.tryParse(value);
      return null;
    }

    double? parseDouble(dynamic value) {
      if (value == null) return null;
      if (value is double) return value;
      if (value is int) return value.toDouble();
      if (value is String) return double.tryParse(value);
      return null;
    }

    // 安全解析可选字符串，空字符串转为 null
    String? parseNullableString(dynamic value) {
      if (value == null) return null;
      if (value is String) {
        return value.isEmpty ? null : value;
      }
      return null;
    }

    // 将时间转换为字符串 "HH:mm"
    String? parseTime(dynamic value) {
      if (value == null) return null;
      if (value is String) {
        // 数据库返回 "HH:mm:ss" 格式，转换为 "HH:mm"
        if (value.length >= 5) {
          return value.substring(0, 5);
        }
        return value;
      }
      // CloudBase Time 类型返回毫秒数（从午夜开始的毫秒数）
      // 例如：64800000 = 18:00:00.000
      if (value is int || value is double) {
        final numValue = value is int ? value : (value as double).toInt();
        // 毫秒数转换为时分
        final totalSeconds = numValue ~/ 1000;
        final hour = totalSeconds ~/ 3600;
        final minute = (totalSeconds % 3600) ~/ 60;
        return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
      }
      return null;
    }

    return CardItem(
      objectId: data['_id'] as String?,
      type: CardType.fromString(data['type'] as String? ?? 'spot'),
      locationName: data['locationName'] as String? ?? '',
      travelDate: parseDate(data['travelDate'] ?? data['date']),
      time: parseTime(data['time']),
      latitude: parseDouble(data['latitude']),
      longitude: parseDouble(data['longitude']),
      sortOrder: parseInt(data['sortOrder']) ?? 0,
      guideId: data['guideId'] as String? ?? '',
      // 从系统字段读取创建时间
      createdAt:
          data['createdAt'] != null ? parseDate(data['createdAt']) : null,
      // 解析交通字段
      nextTransport: data['nextTransport'] != null
          ? TransportType.fromString(data['nextTransport'] as String)
          : null,
      nextTransportNotes: parseNullableString(data['nextTransportNotes']),
      transportDistance: parseInt(data['transportDistance']),
      transportDuration: parseInt(data['transportDuration']),
      estimatedCost: parseDouble(data['estimatedCost']),
    );
  }
}
