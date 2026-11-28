enum UnitFamily { mass, volume, count }

class UnitDef {
  final String label;
  final UnitFamily family;
  final double factor; // ke satuan dasar (g / ml / pcs)
  const UnitDef(this.label, this.family, this.factor);
}

const kUnits = <UnitDef>[
  UnitDef('g', UnitFamily.mass, 1),
  UnitDef('kg', UnitFamily.mass, 1000),
  UnitDef('ml', UnitFamily.volume, 1),
  UnitDef('l', UnitFamily.volume, 1000),
  UnitDef('pcs', UnitFamily.count, 1),
  UnitDef('lusin', UnitFamily.count, 12),
];

UnitDef unitOf(String label) =>
    kUnits.firstWhere((u) => u.label == label, orElse: () => kUnits.first);

/// Satuan yang sejenis (bisa dikonversi) dengan [label].
List<UnitDef> unitsLike(String label) {
  final f = unitOf(label).family;
  return kUnits.where((u) => u.family == f).toList();
}

class Ingredient {
  final int? id;
  final String name;
  final int buyPrice; // harga beli
  final double buyQty; // jumlah yang dibeli
  final String buyUnit;
  final double useQty; // jumlah yang dipakai
  final String useUnit;
  /// false = takaran untuk SELURUH resep (dibagi hasil resep)
  /// true  = takaran untuk 1 porsi/pcs (langsung ditambahkan ke HPP)
  final bool perUnit;

  const Ingredient({
    this.id,
    required this.name,
    required this.buyPrice,
    required this.buyQty,
    required this.buyUnit,
    required this.useQty,
    required this.useUnit,
    this.perUnit = false,
  });

  /// Biaya bahan = harga beli × (dipakai ÷ dibeli)
  static double calc({
    required int price,
    required double buyQty,
    required String buyUnit,
    required double useQty,
    required String useUnit,
  }) {
    final bought = buyQty * unitOf(buyUnit).factor;
    final used = useQty * unitOf(useUnit).factor;
    return bought <= 0 ? 0 : price * used / bought;
  }

  double get cost => calc(
      price: buyPrice, buyQty: buyQty, buyUnit: buyUnit, useQty: useQty, useUnit: useUnit);

  Map<String, Object?> toMap(int recipeId) => {
        'recipe_id': recipeId,
        'name': name,
        'buy_price': buyPrice,
        'buy_qty': buyQty,
        'buy_unit': buyUnit,
        'use_qty': useQty,
        'use_unit': useUnit,
        'per_unit': perUnit ? 1 : 0,
      };

  factory Ingredient.fromMap(Map<String, Object?> m) => Ingredient(
        id: m['id'] as int?,
        name: '${m['name']}',
        buyPrice: (m['buy_price'] as num).toInt(),
        buyQty: (m['buy_qty'] as num).toDouble(),
        buyUnit: m['buy_unit'] as String,
        useQty: (m['use_qty'] as num).toDouble(),
        useUnit: m['use_unit'] as String,
        perUnit: ((m['per_unit'] as int?) ?? 0) == 1,
      );
}

/// HPP per porsi/pcs:
/// bahan "seluruh resep" dibagi hasil resep, bahan "per porsi" langsung ditambahkan.
int hppOf(List<Ingredient> ings, int yieldQty) {
  final y = yieldQty < 1 ? 1 : yieldQty;
  var batch = 0.0;
  var unit = 0.0;
  for (final i in ings) {
    if (i.perUnit) {
      unit += i.cost;
    } else {
      batch += i.cost;
    }
  }
  return (batch / y + unit).round();
}
