import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

const materialCategories = <String>[
  '奶基底',
  '咖啡豆',
  '果酱',
  '水果',
  '包材',
  '烘焙原料',
  '其他',
];

const materialUnits = <String>['g', 'kg', 'ml', 'L', '包', '盒', '个'];

const wasteReasons = <String>['过期', '试做', '赠送', '员工失误', '自然损耗', '其他'];

class AppController extends ChangeNotifier {
  AppController._(
    this._prefs, {
    required List<InventoryMaterial> materials,
    required List<StockEntry> stockEntries,
    required List<WasteEntry> wasteEntries,
    required List<RestockTask> restockTasks,
  }) : _materials = materials,
       _stockEntries = stockEntries,
       _wasteEntries = wasteEntries,
       _restockTasks = restockTasks;

  static const _storageKey = 'prep_ledger_v2';

  final SharedPreferences _prefs;
  List<InventoryMaterial> _materials;
  List<StockEntry> _stockEntries;
  List<WasteEntry> _wasteEntries;
  List<RestockTask> _restockTasks;

  static Future<AppController> create() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      final seed = _seedData();
      final controller = AppController._(
        prefs,
        materials: seed.materials,
        stockEntries: seed.stockEntries,
        wasteEntries: seed.wasteEntries,
        restockTasks: seed.restockTasks,
      );
      await controller._syncAndPersist(notify: false);
      return controller;
    }

    final restored = PersistedData.fromJson(raw);
    final controller = AppController._(
      prefs,
      materials: restored.materials,
      stockEntries: restored.stockEntries,
      wasteEntries: restored.wasteEntries,
      restockTasks: restored.restockTasks,
    );
    await controller._syncAndPersist(notify: false);
    return controller;
  }

  List<InventoryMaterial> get materials {
    final sorted = [..._materials];
    sorted.sort((a, b) => a.name.compareTo(b.name));
    return sorted;
  }

  List<StockEntry> get stockEntries {
    final sorted = [..._stockEntries];
    sorted.sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    return sorted;
  }

  List<WasteEntry> get wasteEntries {
    final sorted = [..._wasteEntries];
    sorted.sort((a, b) => b.happenedAt.compareTo(a.happenedAt));
    return sorted;
  }

  List<RestockTask> get restockTasks {
    final sorted = [..._restockTasks];
    sorted.sort(
      (a, b) => a.done == b.done
          ? a.generatedAt.compareTo(b.generatedAt)
          : a.done
          ? 1
          : -1,
    );
    return sorted;
  }

  InventoryMaterial materialById(String id) {
    return _materials.firstWhere((item) => item.id == id);
  }

  double inventoryFor(String materialId) {
    return _stockEntries
        .where((entry) => entry.materialId == materialId)
        .fold(0.0, (sum, entry) => sum + entry.remainingQuantity);
  }

  List<StockEntry> batchesFor(String materialId, {bool activeOnly = false}) {
    final batches = _stockEntries.where(
      (entry) => entry.materialId == materialId,
    );
    final filtered = activeOnly
        ? batches.where((entry) => entry.remainingQuantity > 0)
        : batches;
    final list = filtered.toList();
    list.sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
    return list;
  }

  List<WasteEntry> wasteFor(String materialId) {
    return wasteEntries
        .where((entry) => entry.materialId == materialId)
        .toList();
  }

  double wasteAmountFor(String materialId, {DateTime? since}) {
    return _wasteEntries
        .where((entry) => entry.materialId == materialId)
        .where((entry) => since == null || !entry.happenedAt.isBefore(since))
        .fold(0.0, (sum, entry) => sum + entry.estimatedCost);
  }

  double recentWasteQuantity(String materialId, Duration window) {
    final cutoff = DateTime.now().subtract(window);
    return _wasteEntries
        .where(
          (entry) =>
              entry.materialId == materialId &&
              !entry.happenedAt.isBefore(cutoff),
        )
        .fold(0.0, (sum, entry) => sum + entry.quantity);
  }

  double averageUnitCost(String materialId) {
    final entries = _stockEntries
        .where((entry) => entry.materialId == materialId)
        .toList();
    if (entries.isEmpty) {
      return 0;
    }

    final totalQty = entries.fold(0.0, (sum, entry) => sum + entry.quantity);
    if (totalQty <= 0) {
      return 0;
    }

    final totalCost = entries.fold(
      0.0,
      (sum, entry) => sum + entry.quantity * entry.unitCost,
    );
    return totalCost / totalQty;
  }

  MaterialHealth healthFor(String materialId) {
    final material = materialById(materialId);
    final current = inventoryFor(materialId);
    final expiringSoon = batchesFor(materialId, activeOnly: true)
        .where((entry) => daysUntil(entry.expiryDate) <= 3)
        .fold(0.0, (sum, entry) => sum + entry.remainingQuantity);
    if (current <= 0) {
      return MaterialHealth.critical;
    }
    if (current < material.safetyStock) {
      return MaterialHealth.lowStock;
    }
    if (expiringSoon > 0) {
      return MaterialHealth.expiringSoon;
    }
    return MaterialHealth.healthy;
  }

  List<UrgentItem> urgentItems() {
    final items = <UrgentItem>[];
    for (final material in materials) {
      final current = inventoryFor(material.id);
      if (current < material.safetyStock) {
        items.add(
          UrgentItem(
            title: material.name,
            detail:
                '当前 ${formatQuantity(current, material.unit)}，低于安全库存 ${formatQuantity(material.safetyStock, material.unit)}',
            tag: '今天先补',
            level: UrgentLevel.alert,
          ),
        );
      }
    }

    for (final batch in _stockEntries.where(
      (entry) => entry.remainingQuantity > 0,
    )) {
      final days = daysUntil(batch.expiryDate);
      if (days >= 0 && days <= 3) {
        final material = materialById(batch.materialId);
        items.add(
          UrgentItem(
            title: material.name,
            detail:
                '${formatQuantity(batch.remainingQuantity, material.unit)} 将在 $days 天内到期',
            tag: '先消耗',
            level: UrgentLevel.warning,
          ),
        );
      }
    }

    items.sort((a, b) => a.level.index.compareTo(b.level.index));
    return items.take(4).toList();
  }

  DashboardSnapshot dashboard() {
    final today = DateTime.now();
    final todayWaste = wasteTotalFor(TimeRange.day, now: today);
    final weekWaste = wasteTotalFor(TimeRange.week, now: today);
    final lowStockCount = materials
        .where((item) => inventoryFor(item.id) < item.safetyStock)
        .length;
    final expiringCount = _stockEntries
        .where(
          (entry) =>
              entry.remainingQuantity > 0 && daysUntil(entry.expiryDate) <= 3,
        )
        .length;
    final suggestions = restockSuggestions();

    return DashboardSnapshot(
      lowStockCount: lowStockCount,
      expiringCount: expiringCount,
      todayWaste: todayWaste,
      weekWaste: weekWaste,
      restockCount: suggestions.length,
      recentActivities: recentActivities(),
    );
  }

  List<ActivityItem> recentActivities() {
    final stockActivities = _stockEntries.map((entry) {
      final material = materialById(entry.materialId);
      return ActivityItem(
        title: '入库 ${material.name}',
        detail:
            '${formatQuantity(entry.quantity, material.unit)} · ${entry.supplier}',
        timestamp: entry.receivedAt,
        kind: ActivityKind.stock,
      );
    });

    final wasteActivities = _wasteEntries.map((entry) {
      final material = materialById(entry.materialId);
      return ActivityItem(
        title: '登记损耗 ${material.name}',
        detail:
            '${formatQuantity(entry.quantity, material.unit)} · ${entry.reason}',
        timestamp: entry.happenedAt,
        kind: ActivityKind.waste,
      );
    });

    final restockActivities = _restockTasks.where((task) => task.done).map((
      task,
    ) {
      final material = materialById(task.materialId);
      return ActivityItem(
        title: '处理补货提醒 ${material.name}',
        detail: '建议补 ${formatQuantity(task.suggestedQuantity, material.unit)}',
        timestamp: task.generatedAt,
        kind: ActivityKind.restock,
      );
    });

    final all = [...stockActivities, ...wasteActivities, ...restockActivities];
    all.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return all.take(8).toList();
  }

  List<RestockSuggestion> restockSuggestions() {
    final results = <RestockSuggestion>[];
    for (final material in materials) {
      final current = inventoryFor(material.id);
      final safetyGap = math.max(0.0, material.safetyStock - current);
      final recentWaste = recentWasteQuantity(
        material.id,
        const Duration(days: 7),
      );
      final expiringSoon = batchesFor(material.id, activeOnly: true)
          .where((entry) => daysUntil(entry.expiryDate) <= 3)
          .fold(0.0, (sum, entry) => sum + entry.remainingQuantity);
      final suggested = _roundQuantity(
        math.max(
          safetyGap + recentWaste * 0.6,
          expiringSoon > 0 ? safetyGap : 0,
        ),
      );
      if (suggested <= 0) {
        continue;
      }

      final priority = current <= 0
          ? '缺货'
          : current < material.safetyStock * 0.6
          ? '高优先'
          : '建议补';
      results.add(
        RestockSuggestion(
          material: material,
          currentStock: current,
          suggestedQuantity: suggested,
          recentWaste: recentWaste,
          priority: priority,
        ),
      );
    }

    results.sort((a, b) {
      final gapA = a.material.safetyStock - a.currentStock;
      final gapB = b.material.safetyStock - b.currentStock;
      return gapB.compareTo(gapA);
    });
    return results;
  }

  AnalyticsSnapshot analyticsFor(TimeRange range, {DateTime? now}) {
    final currentNow = now ?? DateTime.now();
    final currentStart = rangeStart(range, currentNow);
    final previousStart = previousRangeStart(range, currentNow);
    final previousEnd = currentStart.subtract(const Duration(milliseconds: 1));

    final wasteInRange = _wasteEntries
        .where((entry) => !entry.happenedAt.isBefore(currentStart))
        .toList();
    final previousWaste = _wasteEntries
        .where(
          (entry) =>
              !entry.happenedAt.isBefore(previousStart) &&
              !entry.happenedAt.isAfter(previousEnd),
        )
        .toList();

    final totalWaste = wasteInRange.fold(
      0.0,
      (sum, entry) => sum + entry.estimatedCost,
    );
    final previousWasteTotal = previousWaste.fold(
      0.0,
      (sum, entry) => sum + entry.estimatedCost,
    );
    final change = previousWasteTotal == 0
        ? 0.0
        : (totalWaste - previousWasteTotal) / previousWasteTotal;
    final lowStockCount = materials
        .where((item) => inventoryFor(item.id) < item.safetyStock)
        .length;

    final materialTotals = <String, double>{};
    final reasonTotals = <String, double>{};
    for (final entry in wasteInRange) {
      materialTotals.update(
        entry.materialId,
        (value) => value + entry.estimatedCost,
        ifAbsent: () => entry.estimatedCost,
      );
      reasonTotals.update(
        entry.reason,
        (value) => value + entry.estimatedCost,
        ifAbsent: () => entry.estimatedCost,
      );
    }

    final topMaterials = materialTotals.entries.map((entry) {
      final material = materialById(entry.key);
      return RankingEntry(label: material.name, value: entry.value);
    }).toList()..sort((a, b) => b.value.compareTo(a.value));

    final reasons =
        reasonTotals.entries
            .map((entry) => RankingEntry(label: entry.key, value: entry.value))
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    return AnalyticsSnapshot(
      headline: range == TimeRange.day
          ? '今天损耗 ${formatMoney(totalWaste)}'
          : '${range.label}损耗 ${formatMoney(totalWaste)}',
      summary: previousWasteTotal == 0
          ? '当前周期还没有可对比的上一周期数据。'
          : '${change >= 0 ? '较上期上升' : '较上期下降'} ${formatPercent(change.abs())}，重点看高损耗原料和损耗原因。',
      wasteAmount: totalWaste,
      previousWasteAmount: previousWasteTotal,
      lowStockCount: lowStockCount,
      trend: trendPoints(range, now: currentNow),
      topMaterials: topMaterials.take(5).toList(),
      reasons: reasons.take(5).toList(),
    );
  }

  List<double> trendPoints(TimeRange range, {DateTime? now}) {
    final currentNow = now ?? DateTime.now();
    switch (range) {
      case TimeRange.day:
        final points = List<double>.filled(7, 0);
        for (final entry in _wasteEntries) {
          final diff = currentNow.difference(entry.happenedAt).inDays;
          if (diff >= 0 && diff < 7) {
            points[6 - diff] += entry.estimatedCost;
          }
        }
        return points;
      case TimeRange.week:
        final points = List<double>.filled(7, 0);
        final weekStart = startOfDay(
          currentNow.subtract(Duration(days: currentNow.weekday - 1)),
        );
        for (final entry in _wasteEntries) {
          final diff = startOfDay(
            entry.happenedAt,
          ).difference(weekStart).inDays;
          if (diff >= 0 && diff < 7) {
            points[diff] += entry.estimatedCost;
          }
        }
        return points;
      case TimeRange.month:
        final points = List<double>.filled(4, 0);
        final monthStart = DateTime(currentNow.year, currentNow.month);
        for (final entry in _wasteEntries) {
          if (entry.happenedAt.isBefore(monthStart)) {
            continue;
          }
          final slot = math.min(3, (entry.happenedAt.day - 1) ~/ 7);
          points[slot] += entry.estimatedCost;
        }
        return points;
    }
  }

  double wasteTotalFor(TimeRange range, {DateTime? now}) {
    final start = rangeStart(range, now ?? DateTime.now());
    return _wasteEntries
        .where((entry) => !entry.happenedAt.isBefore(start))
        .fold(0.0, (sum, entry) => sum + entry.estimatedCost);
  }

  Future<void> addMaterial({
    required String name,
    required String category,
    required String unit,
    required double safetyStock,
    required int shelfLifeDays,
    required String supplier,
    required String note,
  }) async {
    final now = DateTime.now();
    _materials = [
      ..._materials,
      InventoryMaterial(
        id: _id('mat'),
        name: name,
        category: category,
        unit: unit,
        safetyStock: safetyStock,
        shelfLifeDays: shelfLifeDays,
        defaultSupplier: supplier,
        note: note,
        createdAt: now,
        updatedAt: now,
      ),
    ];
    await _syncAndPersist();
  }

  Future<void> updateMaterial(
    InventoryMaterial material, {
    required String name,
    required String category,
    required String unit,
    required double safetyStock,
    required int shelfLifeDays,
    required String supplier,
    required String note,
  }) async {
    _materials = _materials.map((item) {
      if (item.id != material.id) {
        return item;
      }
      return item.copyWith(
        name: name,
        category: category,
        unit: unit,
        safetyStock: safetyStock,
        shelfLifeDays: shelfLifeDays,
        defaultSupplier: supplier,
        note: note,
        updatedAt: DateTime.now(),
      );
    }).toList();
    await _syncAndPersist();
  }

  Future<void> deleteMaterial(String materialId) async {
    final hasRelatedEntries =
        _stockEntries.any((entry) => entry.materialId == materialId) ||
        _wasteEntries.any((entry) => entry.materialId == materialId);
    if (hasRelatedEntries) {
      throw StateError('已有入库或损耗记录的原料不能删除，请改为继续维护档案。');
    }
    _materials = _materials.where((item) => item.id != materialId).toList();
    _restockTasks = _restockTasks
        .where((task) => task.materialId != materialId)
        .toList();
    await _syncAndPersist();
  }

  Future<void> addStockEntry({
    required String materialId,
    required double quantity,
    required double unitCost,
    required DateTime receivedAt,
    required DateTime expiryDate,
    required String supplier,
    required String note,
  }) async {
    _stockEntries = [
      ..._stockEntries,
      StockEntry(
        id: _id('stock'),
        materialId: materialId,
        quantity: quantity,
        remainingQuantity: quantity,
        unitCost: unitCost,
        receivedAt: receivedAt,
        expiryDate: expiryDate,
        supplier: supplier,
        note: note,
      ),
    ];
    await _syncAndPersist();
  }

  Future<void> addWasteEntry({
    required String materialId,
    required double quantity,
    required String reason,
    required DateTime happenedAt,
    required String note,
  }) async {
    final available = inventoryFor(materialId);
    if (quantity > available + 0.0001) {
      throw StateError('当前库存不足，无法登记这笔损耗。');
    }

    final batches = batchesFor(materialId, activeOnly: true);
    final updatedEntries = <StockEntry>[];
    var remainingToDeduct = quantity;
    var estimatedCost = 0.0;

    for (final entry in _stockEntries) {
      if (entry.materialId != materialId ||
          remainingToDeduct <= 0 ||
          entry.remainingQuantity <= 0) {
        updatedEntries.add(entry);
        continue;
      }

      final matching = batches.firstWhere(
        (item) => item.id == entry.id,
        orElse: () => entry,
      );
      final deducted = math.min(matching.remainingQuantity, remainingToDeduct);
      if (deducted <= 0) {
        updatedEntries.add(entry);
        continue;
      }

      remainingToDeduct -= deducted;
      estimatedCost += deducted * entry.unitCost;
      updatedEntries.add(
        entry.copyWith(remainingQuantity: entry.remainingQuantity - deducted),
      );
    }

    _stockEntries = updatedEntries;
    _wasteEntries = [
      ..._wasteEntries,
      WasteEntry(
        id: _id('waste'),
        materialId: materialId,
        quantity: quantity,
        reason: reason,
        estimatedCost: estimatedCost,
        happenedAt: happenedAt,
        note: note,
      ),
    ];
    await _syncAndPersist();
  }

  Future<void> toggleRestockTask(String materialId, bool done) async {
    final todayKey = _dateKey(DateTime.now());
    _restockTasks = _restockTasks.map((task) {
      if (task.materialId == materialId &&
          _dateKey(task.generatedAt) == todayKey) {
        return task.copyWith(done: done);
      }
      return task;
    }).toList();
    await _syncAndPersist();
  }

  Future<void> resetToDemo() async {
    final seed = _seedData();
    _materials = seed.materials;
    _stockEntries = seed.stockEntries;
    _wasteEntries = seed.wasteEntries;
    _restockTasks = seed.restockTasks;
    await _syncAndPersist();
  }

  Future<void> _syncAndPersist({bool notify = true}) async {
    _syncRestockTasks();
    final payload = PersistedData(
      materials: _materials,
      stockEntries: _stockEntries,
      wasteEntries: _wasteEntries,
      restockTasks: _restockTasks,
    );
    await _prefs.setString(_storageKey, payload.toJson());
    if (notify) {
      notifyListeners();
    }
  }

  void _syncRestockTasks() {
    final suggestions = restockSuggestions();
    final today = DateTime.now();
    final todayKey = _dateKey(today);
    final tasks = [
      ..._restockTasks.where((task) => _dateKey(task.generatedAt) != todayKey),
    ];

    for (final suggestion in suggestions) {
      final existing = _restockTasks
          .where(
            (task) =>
                task.materialId == suggestion.material.id &&
                _dateKey(task.generatedAt) == todayKey,
          )
          .toList();
      if (existing.isNotEmpty) {
        tasks.add(
          existing.first.copyWith(
            suggestedQuantity: suggestion.suggestedQuantity,
            generatedAt: today,
          ),
        );
      } else {
        tasks.add(
          RestockTask(
            id: _id('task'),
            materialId: suggestion.material.id,
            suggestedQuantity: suggestion.suggestedQuantity,
            done: false,
            generatedAt: today,
          ),
        );
      }
    }

    _restockTasks = tasks;
  }
}

enum MaterialHealth { critical, lowStock, expiringSoon, healthy }

enum UrgentLevel { alert, warning }

enum ActivityKind { stock, waste, restock }

enum TimeRange {
  day('本日'),
  week('本周'),
  month('本月');

  const TimeRange(this.label);
  final String label;
}

class UrgentItem {
  const UrgentItem({
    required this.title,
    required this.detail,
    required this.tag,
    required this.level,
  });

  final String title;
  final String detail;
  final String tag;
  final UrgentLevel level;
}

class DashboardSnapshot {
  const DashboardSnapshot({
    required this.lowStockCount,
    required this.expiringCount,
    required this.todayWaste,
    required this.weekWaste,
    required this.restockCount,
    required this.recentActivities,
  });

  final int lowStockCount;
  final int expiringCount;
  final double todayWaste;
  final double weekWaste;
  final int restockCount;
  final List<ActivityItem> recentActivities;
}

class ActivityItem {
  const ActivityItem({
    required this.title,
    required this.detail,
    required this.timestamp,
    required this.kind,
  });

  final String title;
  final String detail;
  final DateTime timestamp;
  final ActivityKind kind;
}

class RestockSuggestion {
  const RestockSuggestion({
    required this.material,
    required this.currentStock,
    required this.suggestedQuantity,
    required this.recentWaste,
    required this.priority,
  });

  final InventoryMaterial material;
  final double currentStock;
  final double suggestedQuantity;
  final double recentWaste;
  final String priority;
}

class RankingEntry {
  const RankingEntry({required this.label, required this.value});

  final String label;
  final double value;
}

class AnalyticsSnapshot {
  const AnalyticsSnapshot({
    required this.headline,
    required this.summary,
    required this.wasteAmount,
    required this.previousWasteAmount,
    required this.lowStockCount,
    required this.trend,
    required this.topMaterials,
    required this.reasons,
  });

  final String headline;
  final String summary;
  final double wasteAmount;
  final double previousWasteAmount;
  final int lowStockCount;
  final List<double> trend;
  final List<RankingEntry> topMaterials;
  final List<RankingEntry> reasons;
}

DateTime startOfDay(DateTime value) =>
    DateTime(value.year, value.month, value.day);

DateTime rangeStart(TimeRange range, DateTime now) {
  switch (range) {
    case TimeRange.day:
      return startOfDay(now);
    case TimeRange.week:
      return startOfDay(now.subtract(Duration(days: now.weekday - 1)));
    case TimeRange.month:
      return DateTime(now.year, now.month);
  }
}

DateTime previousRangeStart(TimeRange range, DateTime now) {
  switch (range) {
    case TimeRange.day:
      return startOfDay(now.subtract(const Duration(days: 1)));
    case TimeRange.week:
      return startOfDay(now.subtract(const Duration(days: 7)));
    case TimeRange.month:
      return DateTime(now.year, now.month - 1);
  }
}

int daysUntil(DateTime date) {
  return startOfDay(date).difference(startOfDay(DateTime.now())).inDays;
}

String formatQuantity(double value, String unit) {
  final rounded = value % 1 == 0
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(value < 10 ? 1 : 0);
  return '$rounded $unit';
}

String formatMoney(double amount) =>
    '¥${amount.toStringAsFixed(amount % 1 == 0 ? 0 : 2)}';

String formatPercent(double ratio) => '${(ratio * 100).toStringAsFixed(0)}%';

String formatMonthDay(DateTime value) {
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '$month/$day';
}

String formatDateTime(DateTime value) {
  final monthDay = formatMonthDay(value);
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$monthDay $hour:$minute';
}

double _roundQuantity(double value) {
  if (value <= 0) {
    return 0;
  }
  return double.parse(value.toStringAsFixed(value < 10 ? 1 : 0));
}

String _id(String prefix) =>
    '$prefix-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(9999)}';

String _dateKey(DateTime value) => '${value.year}-${value.month}-${value.day}';

PersistedData _seedData() {
  final now = DateTime.now();
  final materials = [
    InventoryMaterial(
      id: 'mat-oat',
      name: '燕麦奶',
      category: '奶基底',
      unit: 'L',
      safetyStock: 5,
      shelfLifeDays: 14,
      defaultSupplier: '晨风乳业',
      note: '开封后优先用临期批次',
      createdAt: now.subtract(const Duration(days: 30)),
      updatedAt: now.subtract(const Duration(days: 1)),
    ),
    InventoryMaterial(
      id: 'mat-coldbrew',
      name: '冷萃豆',
      category: '咖啡豆',
      unit: 'kg',
      safetyStock: 3,
      shelfLifeDays: 30,
      defaultSupplier: '北港咖啡供应',
      note: '新品活动周消耗更快',
      createdAt: now.subtract(const Duration(days: 32)),
      updatedAt: now.subtract(const Duration(days: 2)),
    ),
    InventoryMaterial(
      id: 'mat-blueberry',
      name: '蓝莓果酱',
      category: '果酱',
      unit: '盒',
      safetyStock: 6,
      shelfLifeDays: 21,
      defaultSupplier: '青屿果酱仓',
      note: '周末甜品单量高',
      createdAt: now.subtract(const Duration(days: 26)),
      updatedAt: now.subtract(const Duration(days: 1)),
    ),
    InventoryMaterial(
      id: 'mat-cream',
      name: '鲜奶油',
      category: '奶基底',
      unit: 'L',
      safetyStock: 4,
      shelfLifeDays: 7,
      defaultSupplier: '晨风乳业',
      note: '开封后尽量 3 天内用完',
      createdAt: now.subtract(const Duration(days: 26)),
      updatedAt: now.subtract(const Duration(days: 1)),
    ),
    InventoryMaterial(
      id: 'mat-cheese',
      name: '奶油奶酪',
      category: '烘焙原料',
      unit: 'kg',
      safetyStock: 2,
      shelfLifeDays: 20,
      defaultSupplier: '晨风乳业',
      note: '',
      createdAt: now.subtract(const Duration(days: 25)),
      updatedAt: now.subtract(const Duration(days: 4)),
    ),
  ];

  final stockEntries = [
    StockEntry(
      id: 'stock-1',
      materialId: 'mat-oat',
      quantity: 6,
      remainingQuantity: 2.4,
      unitCost: 17,
      receivedAt: now.subtract(const Duration(days: 6, hours: 2)),
      expiryDate: now.add(const Duration(days: 2)),
      supplier: '晨风乳业',
      note: '',
    ),
    StockEntry(
      id: 'stock-2',
      materialId: 'mat-oat',
      quantity: 4,
      remainingQuantity: 1.2,
      unitCost: 18,
      receivedAt: now.subtract(const Duration(days: 2, hours: 1)),
      expiryDate: now.add(const Duration(days: 8)),
      supplier: '晨风乳业',
      note: '',
    ),
    StockEntry(
      id: 'stock-3',
      materialId: 'mat-coldbrew',
      quantity: 4,
      remainingQuantity: 1.8,
      unitCost: 96,
      receivedAt: now.subtract(const Duration(days: 10)),
      expiryDate: now.add(const Duration(days: 20)),
      supplier: '北港咖啡供应',
      note: '',
    ),
    StockEntry(
      id: 'stock-4',
      materialId: 'mat-blueberry',
      quantity: 8,
      remainingQuantity: 4,
      unitCost: 28,
      receivedAt: now.subtract(const Duration(days: 13)),
      expiryDate: now.add(const Duration(days: 3)),
      supplier: '青屿果酱仓',
      note: '',
    ),
    StockEntry(
      id: 'stock-5',
      materialId: 'mat-cream',
      quantity: 8,
      remainingQuantity: 6,
      unitCost: 22,
      receivedAt: now.subtract(const Duration(days: 3)),
      expiryDate: now.add(const Duration(days: 2)),
      supplier: '晨风乳业',
      note: '',
    ),
    StockEntry(
      id: 'stock-6',
      materialId: 'mat-cheese',
      quantity: 3,
      remainingQuantity: 1.2,
      unitCost: 58,
      receivedAt: now.subtract(const Duration(days: 11)),
      expiryDate: now.add(const Duration(days: 6)),
      supplier: '晨风乳业',
      note: '',
    ),
  ];

  final wasteEntries = [
    WasteEntry(
      id: 'waste-1',
      materialId: 'mat-cream',
      quantity: 0.5,
      reason: '试做',
      estimatedCost: 11,
      happenedAt: now.subtract(const Duration(hours: 2)),
      note: '新品试做',
    ),
    WasteEntry(
      id: 'waste-2',
      materialId: 'mat-blueberry',
      quantity: 1,
      reason: '过期',
      estimatedCost: 28,
      happenedAt: now.subtract(const Duration(hours: 4)),
      note: '',
    ),
    WasteEntry(
      id: 'waste-3',
      materialId: 'mat-cheese',
      quantity: 0.3,
      reason: '自然损耗',
      estimatedCost: 17.4,
      happenedAt: now.subtract(const Duration(days: 1, hours: 1)),
      note: '',
    ),
    WasteEntry(
      id: 'waste-4',
      materialId: 'mat-oat',
      quantity: 0.8,
      reason: '试做',
      estimatedCost: 13.6,
      happenedAt: now.subtract(const Duration(days: 2)),
      note: '',
    ),
    WasteEntry(
      id: 'waste-5',
      materialId: 'mat-coldbrew',
      quantity: 0.5,
      reason: '赠送',
      estimatedCost: 48,
      happenedAt: now.subtract(const Duration(days: 4)),
      note: '',
    ),
    WasteEntry(
      id: 'waste-6',
      materialId: 'mat-oat',
      quantity: 0.6,
      reason: '员工失误',
      estimatedCost: 10.2,
      happenedAt: now.subtract(const Duration(days: 6)),
      note: '',
    ),
  ];

  return PersistedData(
    materials: materials,
    stockEntries: stockEntries,
    wasteEntries: wasteEntries,
    restockTasks: const [],
  );
}
