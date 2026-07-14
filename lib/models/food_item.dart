class Nutrition {
  final double calories;
  final double protein;
  final double carbs;
  final double fat;

  Nutrition({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });
}

class Ingredient {
  final String name;
  final double quantityInGrams;
  final Nutrition nutrition;

  Ingredient({
    required this.name,
    required this.quantityInGrams,
    required this.nutrition,
  });
}

class FoodItem {
  final String name;
  final int healthScore;
  final double totalQuantityGrams;
  final Nutrition totalNutrition;
  final List<Ingredient> ingredients;
  final String imagePath; // Local path or network URL

  FoodItem({
    required this.name,
    required this.healthScore,
    required this.totalQuantityGrams,
    required this.totalNutrition,
    required this.ingredients,
    required this.imagePath,
  });
}

// Bounding box mapping for YOLOv5
class DetectionResult {
  final String className;
  final double confidence;
  final double xMin;
  final double yMin;
  final double xMax;
  final double yMax;

  DetectionResult({
    required this.className,
    required this.confidence,
    required this.xMin,
    required this.yMin,
    required this.xMax,
    required this.yMax,
  });
}
