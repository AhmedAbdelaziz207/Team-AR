import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/services/verified_arabic_food_db.dart';

/// Extended catalog of 75+ authentic Egyptian & Arab dishes (bringing total
/// offline Zero-AI catalog to 110+ items) plus 1-tap hidden-calorie chips.
class VerifiedEgyptianDishesCatalog {
  VerifiedEgyptianDishesCatalog._();

  static const List<VerifiedFoodEntry> entries = [
    // Egyptian Breakfast & Legumes
    VerifiedFoodEntry(id: 'eg_foul_eggs', nameAr: 'فول بالبيض المسلوق', nameEn: 'Foul with Boiled Eggs', categoryAr: 'أكلات مصرية', defaultServingG: 210, servingHintAr: 'طبق متوسط (210 جم)', kcalPer100: 148, proteinPer100: 10.2, carbsPer100: 14.0, fatsPer100: 5.8, fiberPer100: 4.5),
    VerifiedFoodEntry(id: 'eg_foul_flax', nameAr: 'فول بالزيت الحار والليمون', nameEn: 'Foul with Flaxseed Oil', categoryAr: 'أكلات مصرية', defaultServingG: 185, servingHintAr: 'طبق متوسط', kcalPer100: 158, proteinPer100: 7.5, carbsPer100: 18.6, fatsPer100: 5.9, fiberPer100: 5.1),
    VerifiedFoodEntry(id: 'eg_taameya_air', nameAr: 'طعمية فرن / قلاية هوائية', nameEn: 'Air-Fried Taameya', categoryAr: 'أكلات مصرية', defaultServingG: 105, servingHintAr: '3 أقراص متوسطة', kcalPer100: 215, proteinPer100: 13.8, carbsPer100: 32.0, fatsPer100: 4.2, fiberPer100: 5.2),
    VerifiedFoodEntry(id: 'eg_taameya_stuffed', nameAr: 'طعمية محشية مقلية', nameEn: 'Stuffed Fried Taameya', categoryAr: 'أكلات مصرية', defaultServingG: 90, servingHintAr: 'قرصان محشيان', kcalPer100: 352, proteinPer100: 13.0, carbsPer100: 31.0, fatsPer100: 19.8, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'eg_shakshuka', nameAr: 'شكشوكة مصرية بالبيض', nameEn: 'Egyptian Shakshuka', categoryAr: 'أكلات مصرية', defaultServingG: 200, servingHintAr: 'طبق متوسط', kcalPer100: 132, proteinPer100: 8.5, carbsPer100: 5.8, fatsPer100: 8.4),
    VerifiedFoodEntry(id: 'eg_eggs_pastrami', nameAr: 'بيض بالبسطرمة', nameEn: 'Eggs with Pastrami', categoryAr: 'أكلات مصرية', defaultServingG: 150, servingHintAr: 'طبق صغير', kcalPer100: 225, proteinPer100: 15.8, carbsPer100: 1.8, fatsPer100: 17.0),
    VerifiedFoodEntry(id: 'eg_omelette_ghee', nameAr: 'بيض أومليت بالسمن البلدي', nameEn: 'Eggs Omelette in Ghee', categoryAr: 'بروتين', defaultServingG: 120, servingHintAr: 'بيضتان', kcalPer100: 212, proteinPer100: 12.2, carbsPer100: 1.1, fatsPer100: 17.4),
    VerifiedFoodEntry(id: 'eg_bessara', nameAr: 'بصارة مصرية', nameEn: 'Egyptian Bessara', categoryAr: 'أكلات مصرية', defaultServingG: 200, servingHintAr: 'طبق متوسط', kcalPer100: 118, proteinPer100: 7.4, carbsPer100: 17.5, fatsPer100: 2.2, fiberPer100: 4.8),
    VerifiedFoodEntry(id: 'eg_hummus_sham', nameAr: 'حمص الشام مسلوق', nameEn: 'Boiled Chickpeas', categoryAr: 'أكلات مصرية', defaultServingG: 160, servingHintAr: 'كوب متوسط', kcalPer100: 164, proteinPer100: 8.9, carbsPer100: 27.4, fatsPer100: 2.6, fiberPer100: 7.6),
    VerifiedFoodEntry(id: 'ar_hummus_tahini', nameAr: 'حمص بالطحينة', nameEn: 'Hummus with Tahini', categoryAr: 'أكلات مصرية', defaultServingG: 90, servingHintAr: '3 ملاعق كبيرة', kcalPer100: 210, proteinPer100: 7.9, carbsPer100: 16.5, fatsPer100: 13.2, fiberPer100: 5.5),
    VerifiedFoodEntry(id: 'eg_termes', nameAr: 'ترمس مملح', nameEn: 'Egyptian Lupini Beans', categoryAr: 'فواكه وسناك', defaultServingG: 150, servingHintAr: 'كوب متوسط', kcalPer100: 119, proteinPer100: 15.6, carbsPer100: 9.9, fatsPer100: 2.9, fiberPer100: 2.8),
    VerifiedFoodEntry(id: 'eg_belila', nameAr: 'بليلة قمح بالحليب خفيف الدسم', nameEn: 'Egyptian Wheat Belila', categoryAr: 'كارب', defaultServingG: 250, servingHintAr: 'سلطانية متوسطة', kcalPer100: 108, proteinPer100: 4.5, carbsPer100: 18.8, fatsPer100: 1.6, fiberPer100: 2.9),

    // Egyptian Breads, Rice & Pasta
    VerifiedFoodEntry(id: 'eg_sinn_bread', nameAr: 'عيش سن بالردة', nameEn: 'Egyptian Bran Bread', categoryAr: 'كارب', defaultServingG: 65, servingHintAr: 'رغيف سن (65 جم)', kcalPer100: 232, proteinPer100: 9.8, carbsPer100: 44.5, fatsPer100: 2.1, fiberPer100: 8.5),
    VerifiedFoodEntry(id: 'eg_shami_bread', nameAr: 'عيش شامي أبيض', nameEn: 'White Shami Pita', categoryAr: 'كارب', defaultServingG: 75, servingHintAr: 'رغيف متوسط', kcalPer100: 275, proteinPer100: 8.2, carbsPer100: 55.8, fatsPer100: 1.4, glycemicLoad: GlycemicLoadLevel.high),
    VerifiedFoodEntry(id: 'ar_saj_bread', nameAr: 'خبز صاج / تورتيلا', nameEn: 'Saj / Tortilla Bread', categoryAr: 'كارب', defaultServingG: 65, servingHintAr: 'رغيف صاج', kcalPer100: 285, proteinPer100: 8.0, carbsPer100: 52.0, fatsPer100: 4.8, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'eg_rice_vermicelli', nameAr: 'أرز مصري بالشعرية', nameEn: 'Egyptian Rice with Vermicelli', categoryAr: 'كارب', defaultServingG: 160, servingHintAr: '6 ملاعق كبيرة', kcalPer100: 162, proteinPer100: 3.2, carbsPer100: 30.5, fatsPer100: 3.1, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'eg_sayadia_rice', nameAr: 'أرز صيادية بالبصل', nameEn: 'Egyptian Sayadia Rice', categoryAr: 'كارب', defaultServingG: 180, servingHintAr: 'طبق متوسط', kcalPer100: 168, proteinPer100: 3.1, carbsPer100: 31.0, fatsPer100: 3.6, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'ar_kabsa_rice', nameAr: 'أرز بسمتي مبهر (كبسة / مندي)', nameEn: 'Spiced Kabsa Basmati Rice', categoryAr: 'كارب', defaultServingG: 180, servingHintAr: 'طبق متوسط', kcalPer100: 158, proteinPer100: 3.3, carbsPer100: 29.8, fatsPer100: 2.9, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'eg_freekeh', nameAr: 'فريك صعيدي مطبوخ', nameEn: 'Cooked Green Freekeh', categoryAr: 'كارب', defaultServingG: 160, servingHintAr: 'طبق صغير', kcalPer100: 142, proteinPer100: 5.2, carbsPer100: 26.5, fatsPer100: 1.8, fiberPer100: 4.5),
    VerifiedFoodEntry(id: 'eg_pasta_red', nameAr: 'مكرونة بالصلصة الحمراء', nameEn: 'Pasta with Tomato Sauce', categoryAr: 'كارب', defaultServingG: 220, servingHintAr: 'طبق متوسط', kcalPer100: 148, proteinPer100: 4.8, carbsPer100: 27.5, fatsPer100: 2.2, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'eg_bechamel', nameAr: 'مكرونة بالبشاميل واللحم المفروم', nameEn: 'Egyptian Macaroni Bechamel', categoryAr: 'أكلات مصرية', defaultServingG: 240, servingHintAr: 'قطعة متوسطة', kcalPer100: 215, proteinPer100: 9.2, carbsPer100: 21.5, fatsPer100: 10.2, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'eg_french_fries', nameAr: 'بطاطس محمرة بالزيت', nameEn: 'French Fries', categoryAr: 'كارب', defaultServingG: 120, servingHintAr: 'طبق صغير', kcalPer100: 312, proteinPer100: 3.4, carbsPer100: 41.4, fatsPer100: 14.7, glycemicLoad: GlycemicLoadLevel.high),
    VerifiedFoodEntry(id: 'eg_fries_air', nameAr: 'بطاطس في القلاية الهوائية', nameEn: 'Air-Fried Potatoes', categoryAr: 'كارب', defaultServingG: 150, servingHintAr: 'طبق متوسط', kcalPer100: 152, proteinPer100: 2.8, carbsPer100: 31.0, fatsPer100: 2.1, glycemicLoad: GlycemicLoadLevel.medium),

    // Egyptian Dairy & Cheeses
    VerifiedFoodEntry(id: 'eg_feta_light', nameAr: 'جبنة بيضاء لايت خفيفة الدسم', nameEn: 'Light White Feta', categoryAr: 'بروتين', defaultServingG: 60, servingHintAr: 'ملعقتان كبيرتان', kcalPer100: 165, proteinPer100: 13.5, carbsPer100: 4.2, fatsPer100: 10.5),
    VerifiedFoodEntry(id: 'eg_feta_domiati', nameAr: 'جبنة بيضاء دمياطي كاملة الدسم', nameEn: 'Full-Fat Domiati Cheese', categoryAr: 'بروتين', defaultServingG: 60, servingHintAr: 'ملعقتان كبيرتان', kcalPer100: 264, proteinPer100: 14.2, carbsPer100: 4.1, fatsPer100: 21.3),
    VerifiedFoodEntry(id: 'eg_roumi_cheese', nameAr: 'جبنة رومي قديمة', nameEn: 'Egyptian Aged Roumi Cheese', categoryAr: 'بروتين', defaultServingG: 45, servingHintAr: 'شريحتان (45 جم)', kcalPer100: 385, proteinPer100: 24.5, carbsPer100: 2.2, fatsPer100: 31.0),
    VerifiedFoodEntry(id: 'eg_mozzarella', nameAr: 'جبنة موتزاريلا', nameEn: 'Mozzarella Cheese', categoryAr: 'بروتين', defaultServingG: 45, servingHintAr: '45 جم مبشورة', kcalPer100: 280, proteinPer100: 22.0, carbsPer100: 2.2, fatsPer100: 20.5),
    VerifiedFoodEntry(id: 'ar_labneh', nameAr: 'لبنة عربية', nameEn: 'Strained Arabic Labneh', categoryAr: 'بروتين', defaultServingG: 60, servingHintAr: 'ملعقتان كبيرتان', kcalPer100: 175, proteinPer100: 8.5, carbsPer100: 5.0, fatsPer100: 13.5),
    VerifiedFoodEntry(id: 'eg_baladi_yogurt', nameAr: 'زبادي بلدي / عادي سادة', nameEn: 'Plain Yogurt', categoryAr: 'بروتين', defaultServingG: 110, servingHintAr: 'علبة 110 جم', kcalPer100: 63, proteinPer100: 3.8, carbsPer100: 4.9, fatsPer100: 3.3),
    VerifiedFoodEntry(id: 'eg_laban_rayeb', nameAr: 'لبن رايب سادة', nameEn: 'Cultured Buttermilk (Rayeb)', categoryAr: 'مياه ومشروبات', defaultServingG: 250, servingHintAr: 'كوب 250 مل', kcalPer100: 62, proteinPer100: 3.4, carbsPer100: 4.8, fatsPer100: 3.2, isDrink: true, drinkType: DrinkType.milk),

    // Poultry, Meats & Grills
    VerifiedFoodEntry(id: 'eg_chicken_thigh', nameAr: 'وراك فراخ مشوية بدون جلد', nameEn: 'Grilled Skinless Chicken Thigh', categoryAr: 'بروتين', defaultServingG: 150, servingHintAr: 'ورك مخلي', kcalPer100: 209, proteinPer100: 26.0, carbsPer100: 0, fatsPer100: 10.9),
    VerifiedFoodEntry(id: 'eg_shish_tawook', nameAr: 'شيش طاووق مشوي', nameEn: 'Grilled Shish Tawook', categoryAr: 'بروتين', defaultServingG: 180, servingHintAr: 'سيخان متوسطان', kcalPer100: 185, proteinPer100: 25.5, carbsPer100: 2.5, fatsPer100: 7.8),
    VerifiedFoodEntry(id: 'eg_pane_air', nameAr: 'فراخ بانيه قلاية هوائية / فرن', nameEn: 'Air-Fried Chicken Pane', categoryAr: 'بروتين', defaultServingG: 150, servingHintAr: 'قطعتان متوسطتان', kcalPer100: 205, proteinPer100: 25.0, carbsPer100: 13.5, fatsPer100: 5.4),
    VerifiedFoodEntry(id: 'eg_shawarma_ch_meat', nameAr: 'شاورما فراخ صافي (بدون عيش)', nameEn: 'Chicken Shawarma Meat Only', categoryAr: 'بروتين', defaultServingG: 160, servingHintAr: 'طبق شاورما صافي', kcalPer100: 198, proteinPer100: 24.8, carbsPer100: 3.2, fatsPer100: 9.4),
    VerifiedFoodEntry(id: 'eg_chicken_fajita', nameAr: 'فاهيتا فراخ بالفلفل والبصل', nameEn: 'Chicken Fajita Strips', categoryAr: 'بروتين', defaultServingG: 200, servingHintAr: 'طبق متوسط', kcalPer100: 148, proteinPer100: 21.0, carbsPer100: 5.2, fatsPer100: 4.8),
    VerifiedFoodEntry(id: 'eg_chicken_liver', nameAr: 'كبدة وقوانص فراخ مطبوخة', nameEn: 'Cooked Chicken Liver', categoryAr: 'بروتين', defaultServingG: 160, servingHintAr: 'طبق متوسط', kcalPer100: 172, proteinPer100: 24.5, carbsPer100: 1.2, fatsPer100: 7.2),
    VerifiedFoodEntry(id: 'eg_hamam_mahshi', nameAr: 'حمام محشي أرز أو فريك', nameEn: 'Egyptian Stuffed Pigeon', categoryAr: 'أكلات مصرية', defaultServingG: 240, servingHintAr: 'حمامة كاملة', kcalPer100: 235, proteinPer100: 17.5, carbsPer100: 18.0, fatsPer100: 10.2),
    VerifiedFoodEntry(id: 'eg_duck_roasted', nameAr: 'بط محمر (صافي)', nameEn: 'Roasted Duck Meat', categoryAr: 'بروتين', defaultServingG: 140, servingHintAr: 'قطعة متوسطة', kcalPer100: 285, proteinPer100: 23.5, carbsPer100: 0, fatsPer100: 20.5),
    VerifiedFoodEntry(id: 'eg_kebab_grilled', nameAr: 'كباب لحم مشوي على الفحم', nameEn: 'Charcoal Grilled Kebab', categoryAr: 'بروتين', defaultServingG: 150, servingHintAr: 'سيخ كباب', kcalPer100: 242, proteinPer100: 25.5, carbsPer100: 0.5, fatsPer100: 15.0),
    VerifiedFoodEntry(id: 'eg_minced_lean', nameAr: 'لحم مفروم معصج قليل الدهن', nameEn: 'Cooked Lean Minced Beef', categoryAr: 'بروتين', defaultServingG: 120, servingHintAr: '5 ملاعق كبيرة', kcalPer100: 214, proteinPer100: 26.2, carbsPer100: 1.5, fatsPer100: 11.2),
    VerifiedFoodEntry(id: 'eg_alex_liver', nameAr: 'كبدة إسكندراني بالفلفل', nameEn: 'Alexandrian Beef Liver', categoryAr: 'أكلات مصرية', defaultServingG: 160, servingHintAr: 'طبق متوسط', kcalPer100: 195, proteinPer100: 23.8, carbsPer100: 4.5, fatsPer100: 8.8),
    VerifiedFoodEntry(id: 'eg_grilled_liver', nameAr: 'كبدة مشوية بالردة', nameEn: 'Grilled Beef Liver', categoryAr: 'بروتين', defaultServingG: 150, servingHintAr: '3 شرائح', kcalPer100: 165, proteinPer100: 25.2, carbsPer100: 2.0, fatsPer100: 5.8),
    VerifiedFoodEntry(id: 'eg_hawawshi', nameAr: 'حواوشي مصري بالعيش البلدي', nameEn: 'Egyptian Beef Hawawshi', categoryAr: 'أكلات مصرية', defaultServingG: 220, servingHintAr: 'رغيف حواوشي كامل', kcalPer100: 272, proteinPer100: 13.8, carbsPer100: 27.5, fatsPer100: 12.0, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'eg_shawarma_beef', nameAr: 'شاورما لحم صافي (بدون عيش)', nameEn: 'Beef Shawarma Meat Only', categoryAr: 'بروتين', defaultServingG: 150, servingHintAr: 'طبق متوسط', kcalPer100: 235, proteinPer100: 24.0, carbsPer100: 2.8, fatsPer100: 14.0),
    VerifiedFoodEntry(id: 'eg_burger_home', nameAr: 'قرص برجر لحم بيتي مشوي', nameEn: 'Homemade Grilled Beef Patty', categoryAr: 'بروتين', defaultServingG: 120, servingHintAr: 'قطعة 120 جم', kcalPer100: 245, proteinPer100: 23.5, carbsPer100: 2.0, fatsPer100: 15.6),
    VerifiedFoodEntry(id: 'eg_sogoq', nameAr: 'سجق بلدي مطبوخ', nameEn: 'Egyptian Beef Sausage', categoryAr: 'أكلات مصرية', defaultServingG: 130, servingHintAr: 'طبق صغير', kcalPer100: 295, proteinPer100: 16.5, carbsPer100: 3.8, fatsPer100: 23.8),

    // Seafood
    VerifiedFoodEntry(id: 'eg_tilapia_fried', nameAr: 'سمك بلطي مقلي', nameEn: 'Fried Nile Tilapia', categoryAr: 'بروتين', defaultServingG: 180, servingHintAr: 'سمكة متوسطة صافي', kcalPer100: 218, proteinPer100: 23.5, carbsPer100: 7.5, fatsPer100: 10.4),
    VerifiedFoodEntry(id: 'eg_bouri_grilled', nameAr: 'سمك بوري مشوي', nameEn: 'Grilled Mullet Fish', categoryAr: 'بروتين', defaultServingG: 180, servingHintAr: 'سمكة متوسطة صافي', kcalPer100: 150, proteinPer100: 24.8, carbsPer100: 0, fatsPer100: 5.2),
    VerifiedFoodEntry(id: 'eg_shrimp_grilled', nameAr: 'جمبري مشوي أو مسلوق', nameEn: 'Grilled / Boiled Shrimp', categoryAr: 'بروتين', defaultServingG: 160, servingHintAr: 'طبق متوسط', kcalPer100: 106, proteinPer100: 22.8, carbsPer100: 0.9, fatsPer100: 1.2),
    VerifiedFoodEntry(id: 'eg_tuna_oil', nameAr: 'تونة بالزيت (غير مصفاة)', nameEn: 'Canned Tuna in Oil', categoryAr: 'بروتين', defaultServingG: 140, servingHintAr: 'علبة كاملة', kcalPer100: 198, proteinPer100: 25.5, carbsPer100: 0, fatsPer100: 10.5),
    VerifiedFoodEntry(id: 'eg_herring', nameAr: 'رنجة مدخنة صافي', nameEn: 'Smoked Herring (Renga)', categoryAr: 'بروتين', defaultServingG: 120, servingHintAr: 'قطعة متوسطة', kcalPer100: 203, proteinPer100: 23.0, carbsPer100: 0, fatsPer100: 12.2, sodiumMgPer100: 980),

    // Egyptian Vegetable Stews (طبيخ مصري)
    VerifiedFoodEntry(id: 'eg_molokhia', nameAr: 'ملوخية خضراء مصرية', nameEn: 'Egyptian Molokhia Soup', categoryAr: 'أكلات مصرية', defaultServingG: 220, servingHintAr: 'طبق متوسط', kcalPer100: 58, proteinPer100: 3.1, carbsPer100: 5.6, fatsPer100: 2.6, fiberPer100: 2.8),
    VerifiedFoodEntry(id: 'eg_okra_bamia', nameAr: 'طاجن بامية بالصلصة', nameEn: 'Egyptian Okra Stew (Bamia)', categoryAr: 'أكلات مصرية', defaultServingG: 200, servingHintAr: 'طبق متوسط', kcalPer100: 68, proteinPer100: 2.2, carbsPer100: 10.4, fatsPer100: 2.1, fiberPer100: 3.2),
    VerifiedFoodEntry(id: 'eg_peas_carrots', nameAr: 'بسلة بالجزر مطبوخة', nameEn: 'Cooked Peas and Carrots', categoryAr: 'أكلات مصرية', defaultServingG: 180, servingHintAr: 'طبق متوسط', kcalPer100: 84, proteinPer100: 4.5, carbsPer100: 13.2, fatsPer100: 1.6, fiberPer100: 4.2),
    VerifiedFoodEntry(id: 'eg_fasolia_green', nameAr: 'فاصوليا خضراء مطبوخة', nameEn: 'Cooked Green Beans', categoryAr: 'أكلات مصرية', defaultServingG: 180, servingHintAr: 'طبق متوسط', kcalPer100: 56, proteinPer100: 2.1, carbsPer100: 8.5, fatsPer100: 1.5, fiberPer100: 3.0),
    VerifiedFoodEntry(id: 'eg_fasolia_white', nameAr: 'فاصوليا بيضاء بالصلصة', nameEn: 'Cooked White Beans', categoryAr: 'أكلات مصرية', defaultServingG: 180, servingHintAr: 'طبق متوسط', kcalPer100: 135, proteinPer100: 7.2, carbsPer100: 21.0, fatsPer100: 2.8, fiberPer100: 5.8),
    VerifiedFoodEntry(id: 'eg_lubia', nameAr: 'لوبيا مطبوخة بالصلصة', nameEn: 'Cooked Black-Eyed Peas', categoryAr: 'أكلات مصرية', defaultServingG: 180, servingHintAr: 'طبق متوسط', kcalPer100: 132, proteinPer100: 7.5, carbsPer100: 20.4, fatsPer100: 2.5, fiberPer100: 5.2),
    VerifiedFoodEntry(id: 'eg_moussaka', nameAr: 'مسقعة باذنجان بالفرن (خفيفة)', nameEn: 'Baked Eggplant Moussaka', categoryAr: 'أكلات مصرية', defaultServingG: 200, servingHintAr: 'طبق متوسط', kcalPer100: 112, proteinPer100: 2.4, carbsPer100: 11.5, fatsPer100: 6.4, fiberPer100: 3.4),
    VerifiedFoodEntry(id: 'eg_baba_ghanoush', nameAr: 'بابا غنوج مشوي بالطحينة', nameEn: 'Baba Ghanoush', categoryAr: 'أكلات مصرية', defaultServingG: 120, servingHintAr: '4 ملاعق كبيرة', kcalPer100: 135, proteinPer100: 3.5, carbsPer100: 10.2, fatsPer100: 9.2, fiberPer100: 3.8),
    VerifiedFoodEntry(id: 'eg_mahshi_zucchini', nameAr: 'محشي كوسة وفلفل وباذنجان', nameEn: 'Stuffed Zucchini & Peppers', categoryAr: 'أكلات مصرية', defaultServingG: 220, servingHintAr: '4–5 وحدات', kcalPer100: 118, proteinPer100: 2.8, carbsPer100: 19.2, fatsPer100: 3.2, fiberPer100: 2.5),
    VerifiedFoodEntry(id: 'eg_spinach_stew', nameAr: 'سبانخ مطبوخة بالصلصة', nameEn: 'Egyptian Spinach Stew', categoryAr: 'أكلات مصرية', defaultServingG: 200, servingHintAr: 'طبق متوسط', kcalPer100: 54, proteinPer100: 3.0, carbsPer100: 6.2, fatsPer100: 1.9, fiberPer100: 2.8),
    VerifiedFoodEntry(id: 'eg_torly', nameAr: 'طاجن تورلي خضار مشكل', nameEn: 'Egyptian Mixed Veggie Torly', categoryAr: 'أكلات مصرية', defaultServingG: 220, servingHintAr: 'طبق متوسط', kcalPer100: 72, proteinPer100: 2.4, carbsPer100: 11.8, fatsPer100: 1.8, fiberPer100: 3.1),
    VerifiedFoodEntry(id: 'ar_kabsa_chicken', nameAr: 'كبسة دجاج كاملة بالأرز', nameEn: 'Chicken Kabsa Meal', categoryAr: 'أكلات مصرية', defaultServingG: 320, servingHintAr: 'وجبة متوسطة', kcalPer100: 170, proteinPer100: 11.2, carbsPer100: 19.4, fatsPer100: 5.0, glycemicLoad: GlycemicLoadLevel.medium),

    // Fruits, Nuts & Egyptian Snacks/Drinks
    VerifiedFoodEntry(id: 'eg_orange', nameAr: 'برتقال طازج', nameEn: 'Fresh Orange', categoryAr: 'فواكه وسناك', defaultServingG: 160, servingHintAr: 'ثمرة متوسطة', kcalPer100: 47, proteinPer100: 0.9, carbsPer100: 11.8, fatsPer100: 0.1, fiberPer100: 2.4, sugarPer100: 9.4),
    VerifiedFoodEntry(id: 'eg_guava', nameAr: 'جوافة طازجة', nameEn: 'Fresh Guava', categoryAr: 'فواكه وسناك', defaultServingG: 150, servingHintAr: 'ثمرتان صغيرتان', kcalPer100: 68, proteinPer100: 2.6, carbsPer100: 14.3, fatsPer100: 1.0, fiberPer100: 5.4, sugarPer100: 8.9),
    VerifiedFoodEntry(id: 'eg_mango', nameAr: 'مانجو طازجة', nameEn: 'Fresh Mango', categoryAr: 'فواكه وسناك', defaultServingG: 180, servingHintAr: 'كوب مكعبات', kcalPer100: 60, proteinPer100: 0.8, carbsPer100: 15.0, fatsPer100: 0.4, fiberPer100: 1.6, sugarPer100: 13.7, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'eg_watermelon', nameAr: 'بطيخ أحمر', nameEn: 'Watermelon', categoryAr: 'فواكه وسناك', defaultServingG: 250, servingHintAr: 'شريحتان', kcalPer100: 30, proteinPer100: 0.6, carbsPer100: 7.6, fatsPer100: 0.2, sugarPer100: 6.2),
    VerifiedFoodEntry(id: 'eg_strawberries', nameAr: 'فراولة طازجة', nameEn: 'Fresh Strawberries', categoryAr: 'فواكه وسناك', defaultServingG: 150, servingHintAr: 'كوب كامل', kcalPer100: 32, proteinPer100: 0.7, carbsPer100: 7.7, fatsPer100: 0.3, fiberPer100: 2.0, sugarPer100: 4.9),
    VerifiedFoodEntry(id: 'eg_grapes', nameAr: 'عنب طازج', nameEn: 'Fresh Grapes', categoryAr: 'فواكه وسناك', defaultServingG: 140, servingHintAr: 'كوب متوسط', kcalPer100: 69, proteinPer100: 0.7, carbsPer100: 18.1, fatsPer100: 0.2, sugarPer100: 15.5, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'eg_walnuts', nameAr: 'عين جمل (جوز)', nameEn: 'Raw Walnuts', categoryAr: 'دهون وإضافات', defaultServingG: 20, servingHintAr: '5 أنصاف (20 جم)', kcalPer100: 654, proteinPer100: 15.2, carbsPer100: 13.7, fatsPer100: 65.2, fiberPer100: 6.7),
    VerifiedFoodEntry(id: 'eg_peanuts', nameAr: 'فول سوداني محمص بدون ملح', nameEn: 'Roasted Peanuts', categoryAr: 'دهون وإضافات', defaultServingG: 25, servingHintAr: 'حفنة صغيرة', kcalPer100: 585, proteinPer100: 23.7, carbsPer100: 21.5, fatsPer100: 49.7, fiberPer100: 8.0),
    VerifiedFoodEntry(id: 'eg_popcorn_air', nameAr: 'فشار بدون زيت (سناك دايت)', nameEn: 'Air-Popped Popcorn', categoryAr: 'فواكه وسناك', defaultServingG: 30, servingHintAr: '3 أكواب منفوشة', kcalPer100: 387, proteinPer100: 12.9, carbsPer100: 77.8, fatsPer100: 4.5, fiberPer100: 14.5),
    VerifiedFoodEntry(id: 'eg_rice_cake', nameAr: 'رايس كيك سادة', nameEn: 'Plain Rice Cakes', categoryAr: 'فواكه وسناك', defaultServingG: 18, servingHintAr: 'قطعتان', kcalPer100: 387, proteinPer100: 8.2, carbsPer100: 81.5, fatsPer100: 2.8, glycemicLoad: GlycemicLoadLevel.high),
    VerifiedFoodEntry(id: 'eg_dark_choc', nameAr: 'شوكولاتة داكنة 70%+', nameEn: 'Dark Chocolate 70%', categoryAr: 'فواكه وسناك', defaultServingG: 20, servingHintAr: 'مربعان (20 جم)', kcalPer100: 598, proteinPer100: 7.8, carbsPer100: 45.9, fatsPer100: 42.6, fiberPer100: 10.9, sugarPer100: 24.0),
    VerifiedFoodEntry(id: 'eg_ghee_tsp', nameAr: 'ملعقة صغيرة سمن بلدي / زبدة', nameEn: 'Ghee / Butter Teaspoon', categoryAr: 'دهون وإضافات', defaultServingG: 5, servingHintAr: 'ملعقة صغيرة (5 جم)', kcalPer100: 876, proteinPer100: 0.3, carbsPer100: 0, fatsPer100: 99.5),
    VerifiedFoodEntry(id: 'eg_honey_tbsp', nameAr: 'ملعقة عسل نحل أبيض', nameEn: 'Natural Bee Honey', categoryAr: 'دهون وإضافات', defaultServingG: 21, servingHintAr: 'ملعقة كبيرة', kcalPer100: 304, proteinPer100: 0.3, carbsPer100: 82.4, fatsPer100: 0, sugarPer100: 82.1, glycemicLoad: GlycemicLoadLevel.high),
    VerifiedFoodEntry(id: 'eg_hibiscus_unsweet', nameAr: 'كركديه / ينسون / شاي أخضر بدون سكر', nameEn: 'Unsweetened Hibiscus / Green Tea', categoryAr: 'مياه ومشروبات', defaultServingG: 250, servingHintAr: 'كوب 250 مل', kcalPer100: 1, proteinPer100: 0, carbsPer100: 0.2, fatsPer100: 0, isDrink: true, drinkType: DrinkType.coffeeTea),
  ];

  /// Generates 1-tap hidden-calorie clarifying chips tailored to Egyptian dishes.
  static List<QuickCalibrationAdjustment> buildHiddenCalorieChips(
    String mealNameAr, {
    bool isDrink = false,
  }) {
    if (isDrink) return const [];
    final name = mealNameAr;
    final chips = <QuickCalibrationAdjustment>[];

    if (name.contains('فول') || name.contains('جبن') || name.contains('سلط')) {
      chips.add(const QuickCalibrationAdjustment(
        id: 'chip_oil_1tsp',
        labelAr: '+ ملعقة زيت صغيرة (+45 سعرة)',
        deltaWeightG: 5,
        deltaCalories: 45,
        deltaProteinG: 0,
        deltaCarbsG: 0,
        deltaFatsG: 5,
      ));
    }
    if (name.contains('مقلي') || name.contains('بانيه') || name.contains('طعمية') || name.contains('محمر')) {
      chips.add(const QuickCalibrationAdjustment(
        id: 'chip_airfried',
        labelAr: 'قلاية هوائية بدل الزيت (-85 سعرة)',
        deltaWeightG: -10,
        deltaCalories: -85,
        deltaProteinG: 0,
        deltaCarbsG: 0,
        deltaFatsG: -9.5,
      ));
    }
    if (name.contains('عيش') || name.contains('رغيف')) {
      chips.add(const QuickCalibrationAdjustment(
        id: 'chip_half_loaf',
        labelAr: 'نصف رغيف فقط (-115 سعرة)',
        deltaWeightG: -45,
        deltaCalories: -115,
        deltaProteinG: -4,
        deltaCarbsG: -23,
        deltaFatsG: -0.8,
      ));
    }
    if (name.contains('شاورما') || name.contains('كفتة') || name.contains('مشوي')) {
      chips.add(const QuickCalibrationAdjustment(
        id: 'chip_tahini_toum',
        labelAr: '+ طحينة / تومية (+90 سعرة)',
        deltaWeightG: 15,
        deltaCalories: 90,
        deltaProteinG: 2,
        deltaCarbsG: 3,
        deltaFatsG: 8,
      ));
    }
    if (chips.isEmpty) {
      chips.add(const QuickCalibrationAdjustment(
        id: 'chip_hidden_oil',
        labelAr: '+ دهون طهي خفيفة (+45 سعرة)',
        deltaWeightG: 5,
        deltaCalories: 45,
        deltaProteinG: 0,
        deltaCarbsG: 0,
        deltaFatsG: 5,
      ));
    }
    return chips;
  }
}
