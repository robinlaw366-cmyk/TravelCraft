import 'package:flutter/foundation.dart';
import '../models/guide.dart';
import '../models/card_item.dart';
import '../services/guide_service.dart';
import '../services/card_service.dart';
import '../services/local_guide_store.dart';
import '../services/service_exception.dart';
import '../utils/card_order.dart';

class GuideProvider extends ChangeNotifier {
  final GuideService _guideService = GuideService();
  final CardService _cardService = CardService();
  final LocalGuideStore _localStore = LocalGuideStore();

  /// 本地（游客）模式：攻略 CRUD 走本机存储，与云端数据完全隔离。
  bool _localMode = false;
  bool get isLocalMode => _localMode;

  /// 切换数据通道。切换时清空内存列表，避免本地/云端数据互相污染；
  /// 两边各自的持久化数据都原样保留。
  void setLocalMode(bool value) {
    if (_localMode == value) return;
    _localMode = value;
    _guides = [];
    _currentGuide = null;
    _currentCards = [];
    _currentPage = 0;
    _hasMore = !value;
    _errorMessage = null;
    notifyListeners();
  }

  List<Guide> _guides = [];
  Guide? _currentGuide;
  List<CardItem> _currentCards = [];
  bool _isLoading = false;
  bool _hasMore = true;
  int _currentPage = 0;
  String? _errorMessage;

  List<Guide> get guides => _guides;
  Guide? get currentGuide => _currentGuide;
  List<CardItem> get currentCards => _currentCards;
  bool get isLoading => _isLoading;
  bool get hasMore => _hasMore;
  String? get errorMessage => _errorMessage;

  Future<void> loadGuides({bool refresh = false}) async {
    if (_localMode) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
      try {
        _guides = await _localStore.loadGuides();
        _hasMore = false;
      } catch (e) {
        _errorMessage = '加载本地攻略失败，请重试';
      } finally {
        _isLoading = false;
        notifyListeners();
      }
      return;
    }
    if (_isLoading) return;

    if (refresh) {
      _currentPage = 0;
      _hasMore = true;
      _guides = [];
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final newGuides = await _guideService.getMyGuides(
        skip: _currentPage * 20,
      );

      if (newGuides.length < 20) {
        _hasMore = false;
      }

      // 按 objectId 去重，避免刷新/分页竞态时列表出现重复攻略。
      final knownIds =
          _guides.map((g) => g.objectId).whereType<String>().toSet();
      _guides = [
        ..._guides,
        ...newGuides.where(
          (g) => g.objectId == null || knownIds.add(g.objectId!),
        ),
      ];
      _currentPage++;
    } catch (e) {
      _errorMessage = serviceErrorMessage(e, '加载攻略失败，请下拉重试');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// 加载攻略详情 - 并行加载攻略和卡片
  Future<void> loadGuideDetail(String guideId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (_localMode) {
        _currentGuide = await _localStore.getGuideById(guideId);
        _currentCards = await _localStore.loadCards(guideId);
        if (_currentGuide == null) _errorMessage = '攻略不存在或加载失败';
        return;
      }
      // 并行加载攻略和卡片
      final results = await Future.wait([
        _guideService.getGuideById(guideId),
        _cardService.getCardsByGuideId(guideId),
      ]);

      _currentGuide = results[0] as Guide?;
      _currentCards = results[1] as List<CardItem>;
      if (_currentGuide == null) {
        _errorMessage = '攻略不存在或加载失败';
      }
    } catch (e) {
      _errorMessage = serviceErrorMessage(e, '加载攻略详情失败，请重试');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Guide?> createGuide(Guide guide) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    Guide? newGuide;
    try {
      newGuide = _localMode
          ? await _localStore.createGuide(guide)
          : await _guideService.createGuide(guide);
    } catch (e) {
      _errorMessage = serviceErrorMessage(e, '保存失败，请重试');
      newGuide = null;
    }

    _isLoading = false;

    if (newGuide != null) {
      _guides.insert(0, newGuide);
      _currentGuide = newGuide;
      notifyListeners();
      return newGuide;
    } else {
      _errorMessage ??= '保存失败，请重试';
      notifyListeners();
      return null;
    }
  }

  Future<bool> updateGuide(Guide guide) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    Guide? updatedGuide;
    try {
      updatedGuide = _localMode
          ? await _localStore.updateGuide(guide)
          : await _guideService.updateGuide(guide);
    } catch (e) {
      _errorMessage = serviceErrorMessage(e, '保存失败，请重试');
      updatedGuide = null;
    }

    _isLoading = false;

    if (updatedGuide != null) {
      _currentGuide = updatedGuide;
      final index = _guides.indexWhere((g) => g.objectId == guide.objectId);
      if (index != -1) {
        _guides[index] = updatedGuide;
      }
      notifyListeners();
      return true;
    } else {
      _errorMessage ??= '保存失败，请重试';
      notifyListeners();
      return false;
    }
  }

  /// 统一兜底：服务层抛 ServiceException 时转成 errorMessage 并返回 false，
  /// 避免异常直达 UI 导致无提示失败。
  Future<bool> _guard(Future<bool> Function() op, String fallback) async {
    try {
      return await op();
    } catch (e) {
      _errorMessage = serviceErrorMessage(e, fallback);
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteGuide(String guideId) => _guard(() async {
        if (_localMode) {
          await _localStore.deleteGuide(guideId);
          _guides.removeWhere((g) => g.objectId == guideId);
          notifyListeners();
          return true;
        }
        final success = await _guideService.deleteGuide(guideId);

        if (success) {
          _guides.removeWhere((g) => g.objectId == guideId);
          await _cardService.deleteCardsByGuideId(guideId);
          notifyListeners();
          return true;
        }

        return false;
      }, '删除攻略失败，请重试');

  Future<bool> addCard(CardItem card) => _guard(() async {
        // 新卡片排到最后：sortOrder 取现有最大值 +1，
        // 否则默认 0 会让新卡片在展示顺序里跳到最前。
        final nextOrder = _currentCards.isEmpty
            ? 0
            : _currentCards
                    .map((c) => c.sortOrder)
                    .reduce((a, b) => a > b ? a : b) +
                1;
        final toCreate = card.copyWith(sortOrder: nextOrder);
        final newCard = _localMode
            ? await _localStore.createCard(toCreate)
            : await _cardService.createCard(toCreate);

        if (newCard != null) {
          _currentCards.add(newCard);
          // 新增卡片后清理交通数据（可能需要清空最后一个节点的交通）
          await _cleanupTransportData();
          notifyListeners();
          return true;
        }

        return false;
      }, '添加卡片失败，请重试');

  Future<bool> updateCard(CardItem card) => _guard(() async {
        // 乐观更新：先更新本地数据
        final index =
            _currentCards.indexWhere((c) => c.objectId == card.objectId);
        CardItem? oldCard;
        if (index != -1) {
          oldCard = _currentCards[index];
          _currentCards[index] = card;
          notifyListeners();
        }

        // 同步到服务器
        final updatedCard = _localMode
            ? await _localStore.updateCard(card)
            : await _cardService.updateCard(card);

        if (updatedCard != null) {
          // 服务器更新成功，使用服务器返回的数据
          if (index != -1) {
            _currentCards[index] = updatedCard;
            // 如果日期或时间变化，可能影响排序，需要清理交通数据
            if (oldCard != null &&
                (oldCard.travelDate != card.travelDate ||
                    oldCard.time != card.time)) {
              await _cleanupTransportData();
            }
            notifyListeners();
          }
          return true;
        } else {
          // 服务器更新失败，回滚本地数据
          if (index != -1 && oldCard != null) {
            _currentCards[index] = oldCard;
            notifyListeners();
          }
          return false;
        }
      }, '更新卡片失败，请重试');

  Future<bool> deleteCard(String cardId) => _guard(() async {
        final success = _localMode
            ? await _deleteLocalCard(cardId)
            : await _cardService.deleteCard(cardId);

        if (success) {
          _currentCards.removeWhere((c) => c.objectId == cardId);
          // 删除卡片后清理交通数据
          await _cleanupTransportData();
          notifyListeners();
          return true;
        }

        return false;
      }, '删除卡片失败，请重试');

  /// 撤销删除站点：原样恢复（保留 sortOrder 与交通信息）。
  /// 本地保留原 id；云端重新创建（新 id，内容一致）。
  Future<bool> restoreCard(CardItem card) => _guard(() async {
        final restored = _localMode
            ? await _localStore.createCard(card)
            : await _cardService.createCard(card);
        if (restored == null) return false;
        _currentCards.add(restored);
        notifyListeners();
        return true;
      }, '撤销失败，请重试');

  /// 批量删除卡片
  Future<bool> deleteCards(List<String> cardIds) => _guard(() async {
        if (cardIds.isEmpty) return true;

        final success = _localMode
            ? await _deleteLocalCards(cardIds)
            : await _cardService.deleteCards(cardIds);

        if (success) {
          _currentCards.removeWhere(
              (c) => c.objectId != null && cardIds.contains(c.objectId));
          notifyListeners();
          return true;
        }

        return false;
      }, '删除卡片失败，请重试');

  /// 批量更新卡片
  Future<bool> updateCards(List<CardItem> cards) => _guard(() async {
        if (cards.isEmpty) return true;

        final success = _localMode
            ? await _updateLocalCards(cards)
            : await _cardService.updateCards(cards);

        if (success) {
          for (final updatedCard in cards) {
            final index = _currentCards
                .indexWhere((c) => c.objectId == updatedCard.objectId);
            if (index != -1) {
              _currentCards[index] = updatedCard;
            }
          }
          notifyListeners();
          return true;
        }

        return false;
      }, '更新卡片失败，请重试');

  /// 批量创建卡片
  Future<bool> createCards(List<CardItem> cards) => _guard(() async {
        if (cards.isEmpty) return true;

        final createdCards = _localMode
            ? await _localStore.createCards(cards)
            : await _cardService.createCards(cards);

        if (createdCards.isNotEmpty) {
          _currentCards.addAll(createdCards);
          notifyListeners();
          return true;
        }

        return false;
      }, '创建卡片失败，请重试');

  Future<bool> _deleteLocalCard(String cardId) async {
    final guideId = _currentGuide?.objectId;
    if (guideId == null) return false;
    await _localStore.deleteCard(guideId, cardId);
    return true;
  }

  Future<bool> _deleteLocalCards(List<String> cardIds) async {
    for (final id in cardIds) {
      await _deleteLocalCard(id);
    }
    return true;
  }

  Future<bool> _updateLocalCards(List<CardItem> cards) async {
    await _localStore.updateCards(cards);
    return true;
  }

  /// 足迹统计用：本地模式返回全部本地卡片；云端模式只返回当前攻略卡片
  /// （避免为统计拉全量云端数据）。
  Future<List<CardItem>> cardsForFootprint() async {
    if (_localMode) return _localStore.loadEveryCard();
    return _currentCards;
  }

  void clearCurrentGuide() {
    _currentGuide = null;
    _currentCards = [];
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// 处理节点移动时的交通数据
  /// 当卡片顺序变化时，需要检查并调整交通数据
  ///
  /// 规则：
  /// 1. 最后一个节点的 nextTransport 必须为 null
  /// 2. 当节点位置变化时，前一个节点的交通可能需要更新
  Future<void> _cleanupTransportData() async {
    if (_currentCards.isEmpty) return;

    // 与展示顺序一致
    final sortedCards = sortedForDisplay(_currentCards);

    final cardsToUpdate = <CardItem>[];

    // 检查最后一个节点，如果它有交通数据则清空
    final lastCard = sortedCards.last;
    if (lastCard.nextTransport != null) {
      final updatedCard = lastCard.copyWith(clearNextTransport: true);
      cardsToUpdate.add(updatedCard);
      // 更新本地数据
      final index =
          _currentCards.indexWhere((c) => c.objectId == lastCard.objectId);
      if (index != -1) {
        _currentCards[index] = updatedCard;
      }
    }

    // 批量持久化（本地模式写本机，云端模式写服务器）
    if (cardsToUpdate.isNotEmpty) {
      if (_localMode) {
        await _localStore.updateCards(cardsToUpdate);
      } else {
        await _cardService.updateCards(cardsToUpdate);
      }
      notifyListeners();
    }
  }
}
