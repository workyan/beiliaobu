import 'dart:convert';

class InventoryMaterial {
  const InventoryMaterial({
    required this.id,
    required this.name,
    required this.category,
    required this.unit,
    required this.safetyStock,
    required this.shelfLifeDays,
    required this.defaultSupplier,
    required this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String category;
  final String unit;
  final double safetyStock;
  final int shelfLifeDays;
  final String defaultSupplier;
  final String note;
  final DateTime createdAt;
  final DateTime updatedAt;

  InventoryMaterial copyWith({
    String? name,
    String? category,
    String? unit,
    double? safetyStock,
    int? shelfLifeDays,
    String? defaultSupplier,
    String? note,
    DateTime? updatedAt,
  }) {
    return InventoryMaterial(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      unit: unit ?? this.unit,
      safetyStock: safetyStock ?? this.safetyStock,
      shelfLifeDays: shelfLifeDays ?? this.shelfLifeDays,
      defaultSupplier: defaultSupplier ?? this.defaultSupplier,
      note: note ?? this.note,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'unit': unit,
      'safetyStock': safetyStock,
      'shelfLifeDays': shelfLifeDays,
      'defaultSupplier': defaultSupplier,
      'note': note,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory InventoryMaterial.fromMap(Map<String, dynamic> map) {
    return InventoryMaterial(
      id: map['id'] as String,
      name: map['name'] as String,
      category: map['category'] as String,
      unit: map['unit'] as String,
      safetyStock: (map['safetyStock'] as num).toDouble(),
      shelfLifeDays: map['shelfLifeDays'] as int,
      defaultSupplier: map['defaultSupplier'] as String? ?? '',
      note: map['note'] as String? ?? '',
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
    );
  }
}

class StockEntry {
  const StockEntry({
    required this.id,
    required this.materialId,
    required this.quantity,
    required this.remainingQuantity,
    required this.unitCost,
    required this.receivedAt,
    required this.expiryDate,
    required this.supplier,
    required this.note,
  });

  final String id;
  final String materialId;
  final double quantity;
  final double remainingQuantity;
  final double unitCost;
  final DateTime receivedAt;
  final DateTime expiryDate;
  final String supplier;
  final String note;

  StockEntry copyWith({double? remainingQuantity}) {
    return StockEntry(
      id: id,
      materialId: materialId,
      quantity: quantity,
      remainingQuantity: remainingQuantity ?? this.remainingQuantity,
      unitCost: unitCost,
      receivedAt: receivedAt,
      expiryDate: expiryDate,
      supplier: supplier,
      note: note,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'materialId': materialId,
      'quantity': quantity,
      'remainingQuantity': remainingQuantity,
      'unitCost': unitCost,
      'receivedAt': receivedAt.toIso8601String(),
      'expiryDate': expiryDate.toIso8601String(),
      'supplier': supplier,
      'note': note,
    };
  }

  factory StockEntry.fromMap(Map<String, dynamic> map) {
    return StockEntry(
      id: map['id'] as String,
      materialId: map['materialId'] as String,
      quantity: (map['quantity'] as num).toDouble(),
      remainingQuantity: (map['remainingQuantity'] as num).toDouble(),
      unitCost: (map['unitCost'] as num).toDouble(),
      receivedAt: DateTime.parse(map['receivedAt'] as String),
      expiryDate: DateTime.parse(map['expiryDate'] as String),
      supplier: map['supplier'] as String? ?? '',
      note: map['note'] as String? ?? '',
    );
  }
}

class WasteEntry {
  const WasteEntry({
    required this.id,
    required this.materialId,
    required this.quantity,
    required this.reason,
    required this.estimatedCost,
    required this.happenedAt,
    required this.note,
  });

  final String id;
  final String materialId;
  final double quantity;
  final String reason;
  final double estimatedCost;
  final DateTime happenedAt;
  final String note;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'materialId': materialId,
      'quantity': quantity,
      'reason': reason,
      'estimatedCost': estimatedCost,
      'happenedAt': happenedAt.toIso8601String(),
      'note': note,
    };
  }

  factory WasteEntry.fromMap(Map<String, dynamic> map) {
    return WasteEntry(
      id: map['id'] as String,
      materialId: map['materialId'] as String,
      quantity: (map['quantity'] as num).toDouble(),
      reason: map['reason'] as String,
      estimatedCost: (map['estimatedCost'] as num).toDouble(),
      happenedAt: DateTime.parse(map['happenedAt'] as String),
      note: map['note'] as String? ?? '',
    );
  }
}

class RestockTask {
  const RestockTask({
    required this.id,
    required this.materialId,
    required this.suggestedQuantity,
    required this.done,
    required this.generatedAt,
  });

  final String id;
  final String materialId;
  final double suggestedQuantity;
  final bool done;
  final DateTime generatedAt;

  RestockTask copyWith({
    double? suggestedQuantity,
    bool? done,
    DateTime? generatedAt,
  }) {
    return RestockTask(
      id: id,
      materialId: materialId,
      suggestedQuantity: suggestedQuantity ?? this.suggestedQuantity,
      done: done ?? this.done,
      generatedAt: generatedAt ?? this.generatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'materialId': materialId,
      'suggestedQuantity': suggestedQuantity,
      'done': done,
      'generatedAt': generatedAt.toIso8601String(),
    };
  }

  factory RestockTask.fromMap(Map<String, dynamic> map) {
    return RestockTask(
      id: map['id'] as String,
      materialId: map['materialId'] as String,
      suggestedQuantity: (map['suggestedQuantity'] as num).toDouble(),
      done: map['done'] as bool? ?? false,
      generatedAt: DateTime.parse(map['generatedAt'] as String),
    );
  }
}

class PersistedData {
  const PersistedData({
    required this.materials,
    required this.stockEntries,
    required this.wasteEntries,
    required this.restockTasks,
  });

  final List<InventoryMaterial> materials;
  final List<StockEntry> stockEntries;
  final List<WasteEntry> wasteEntries;
  final List<RestockTask> restockTasks;

  String toJson() {
    return jsonEncode({
      'materials': materials.map((item) => item.toMap()).toList(),
      'stockEntries': stockEntries.map((item) => item.toMap()).toList(),
      'wasteEntries': wasteEntries.map((item) => item.toMap()).toList(),
      'restockTasks': restockTasks.map((item) => item.toMap()).toList(),
    });
  }

  factory PersistedData.fromJson(String raw) {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return PersistedData(
      materials: (data['materials'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(InventoryMaterial.fromMap)
          .toList(),
      stockEntries: (data['stockEntries'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(StockEntry.fromMap)
          .toList(),
      wasteEntries: (data['wasteEntries'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(WasteEntry.fromMap)
          .toList(),
      restockTasks: (data['restockTasks'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(RestockTask.fromMap)
          .toList(),
    );
  }
}
