import 'package:json_annotation/json_annotation.dart';

part 'trainee_model.g.dart';

@JsonSerializable()
class TraineeModel {
  final String? id;
  final String? userName;
  final String? email;
  final int? long;
  final int? weight;
  final int? age;
  final DateTime? startPackage;
  final DateTime? endPackage;
  final String? name;
  final int? duration;
  final int? oldPrice;
  final int? newPrice;
  final String? role;
  final int? exerciseId;
  final String? gender;
  @JsonKey(name: 'imageURL')
  final String? image;
  @JsonKey(name: 'phoneNumber')
  final String? phone;
  @JsonKey(name: 'PhoneNumber')
  final String? phoneNumber;
  @JsonKey(name: 'reminderOfPackage')
  final int? remindDays;
  @JsonKey(includeToJson: false)
  final String? password;
  final String? address;
  final String? status;
  final int? packageId;
  final String? dailyWork;
  @JsonKey(name: 'areYouSomker')
  final String? areYouSmoker;
  final String? aimOfJoin;
  final String? anyPains;
  final String? allergyOfFood;
  final String? foodSystem;
  final int? numberOfMeals;
  final String? lastExercise;
  final String? anyInfection;
  final String? abilityOfSystemMoney;
  @JsonKey(name: 'numberOfDayes')
  final int? numberOfDays;

  TraineeModel({
    this.phoneNumber,
    this.status,
    this.role,
    this.exerciseId,
    this.password,
    this.packageId,
    this.address,
    this.remindDays,
    this.image,
    this.phone,
    this.dailyWork,
    this.areYouSmoker,
    this.aimOfJoin,
    this.anyPains,
    this.allergyOfFood,
    this.foodSystem,
    this.numberOfMeals,
    this.lastExercise,
    this.anyInfection,
    this.abilityOfSystemMoney,
    this.numberOfDays,
    required this.id,
    required this.userName,
    required this.email,
    required this.long,
    required this.weight,
    required this.age,
    required this.startPackage,
    required this.endPackage,
    required this.name,
    required this.duration,
    required this.oldPrice,
    required this.newPrice,
    required this.gender,
  });

  factory TraineeModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'] ?? json['Id'] ?? json['userId'] ?? json['UserId'];
    final Map<String, dynamic> normalized = Map<String, dynamic>.from(json);
    if (rawId != null) {
      normalized['id'] = rawId.toString();
    }
    _sanitizeDateField(normalized, 'startPackage');
    _sanitizeDateField(normalized, 'endPackage');
    return _$TraineeModelFromJson(normalized);
  }

  static void _sanitizeDateField(Map<String, dynamic> map, String key) {
    final raw = map[key];
    if (raw == null) return;
    final str = raw.toString().trim();
    if (str.isEmpty || DateTime.tryParse(str) == null) {
      map[key] = null;
    }
  }

  Map<String, dynamic> toJson() => _$TraineeModelToJson(this);

  double getPackageProgress() {
    if (startPackage == null || endPackage == null || remindDays == null) {
      return 0.0;
    }

    int? totalDays = endPackage?.difference(startPackage!).inDays;
    if (totalDays == null || totalDays <= 0) {
      return 0.0;
    }

    double remainingRatio = remindDays! / totalDays;
    // For a progress bar that shows how much time has passed vs remaining:
    // 1.0 means full (started), 0.0 means empty (expired)
    return remainingRatio.clamp(0.0, 1.0);
  }
}
