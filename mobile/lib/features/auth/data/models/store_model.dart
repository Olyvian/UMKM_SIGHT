import 'package:equatable/equatable.dart';

class StoreModel extends Equatable {
  const StoreModel({
    required this.id,
    required this.storeName,
    this.category,
    this.address,
    this.phone,
    this.createdAt,
    this.notifyLowStock = true,
    this.notifyOutOfStock = true,
    this.notifyWeeklyReport = false,
    this.alertThresholdDays = 3,
  });

  final String id;
  final String storeName;
  final String? category;
  final String? address;
  final String? phone;
  final DateTime? createdAt;
  final bool notifyLowStock;
  final bool notifyOutOfStock;
  final bool notifyWeeklyReport;
  final int alertThresholdDays;

  factory StoreModel.fromJson(Map<String, dynamic> json) => StoreModel(
        id: json['id'].toString(),
        storeName: json['store_name'] as String,
        category: json['category'] as String?,
        address: json['address'] as String?,
        phone: json['phone'] as String?,
        createdAt: json['created_at'] != null
            ? DateTime.tryParse(json['created_at'] as String)?.toLocal()
            : null,
        notifyLowStock: (json['notify_low_stock'] as bool?) ?? true,
        notifyOutOfStock: (json['notify_out_of_stock'] as bool?) ?? true,
        notifyWeeklyReport: (json['notify_weekly_report'] as bool?) ?? false,
        alertThresholdDays:
            (json['alert_threshold_days'] as num?)?.toInt() ?? 3,
      );

  StoreModel copyWith({
    String? storeName,
    String? category,
    String? address,
    String? phone,
  }) =>
      StoreModel(
        id: id,
        storeName: storeName ?? this.storeName,
        category: category ?? this.category,
        address: address ?? this.address,
        phone: phone ?? this.phone,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'store_name': storeName,
        'category': category,
        'address': address,
        'phone': phone,
        if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
        'notify_low_stock': notifyLowStock,
        'notify_out_of_stock': notifyOutOfStock,
        'notify_weekly_report': notifyWeeklyReport,
        'alert_threshold_days': alertThresholdDays,
      };

  @override
  List<Object?> get props => [
        id,
        storeName,
        category,
        address,
        phone,
        createdAt,
        notifyLowStock,
        notifyOutOfStock,
        notifyWeeklyReport,
        alertThresholdDays,
      ];
}
