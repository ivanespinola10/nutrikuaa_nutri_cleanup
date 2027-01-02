import 'package:flutter_test/flutter_test.dart';
import 'package:nutrikuaa_app/nutri/application/patient_document_text.dart';
import 'package:nutrikuaa_app/nutri/config/app_build_info.dart';
import 'package:nutrikuaa_app/nutri/domain/food.dart';

void main() {
  test('official USDA food gets a patient-friendly Spanish name', () {
    final food = Food(
      name: 'Chicken, breast, boneless, skinless, raw',
      sourceType: FoodSourceType.officialDatabase,
      sourceName: 'USDA FoodData Central',
    );

    expect(
      PatientDocumentText.foodDisplayName(food, 'es'),
      'Pechuga de pollo sin piel ni hueso, cruda',
    );
  });

  test('Spanish milk label preserves fat and added vitamins', () {
    final milk = Food(
      name: 'Milk, lowfat, fluid, 1% milkfat, with added vitamin A and vitamin D',
      sourceType: FoodSourceType.officialDatabase,
      sourceName: 'USDA FoodData Central',
    );
    expect(PatientDocumentText.foodDisplayName(milk, 'es'),
        'Leche parcialmente descremada (1 % de grasa) con vitaminas A y D');
    expect(PatientDocumentText.foodDisplayName(milk, 'en'), milk.name);
  });

  test('professional custom food keeps its original name', () {
    final food = Food(
      name: 'Chipa guasu de la casa',
      sourceType: FoodSourceType.professionalCustom,
    );
    expect(
      PatientDocumentText.foodDisplayName(food, 'es'),
      'Chipa guasu de la casa',
    );
  });

  test('internal Nutri IA note is hidden from patient-facing text', () {
    expect(
      PatientDocumentText.patientFacingPortionNote(
        'Borrador Nutri IA offline · revisar profesionalmente',
      ),
      isNull,
    );
  });

  test('real portion note is preserved', () {
    expect(PatientDocumentText.patientFacingPortionNote('1 taza'), '1 taza');
  });

  test('visible version is centralized', () {
    expect(NutriBuildInfo.version, '1.0.1');
    expect(NutriBuildInfo.displayLabel, 'RC · 1.0.1');
  });

  test('curated FNDDS name does not mix Spanish and English', () {
    final food = Food(
      name: 'Beans and brown rice',
      sourceType: FoodSourceType.officialDatabase,
      sourceName: 'USDA FoodData Central',
    );

    expect(
      PatientDocumentText.foodDisplayName(food, 'es'),
      'Frijoles con arroz integral',
    );
  });
}
