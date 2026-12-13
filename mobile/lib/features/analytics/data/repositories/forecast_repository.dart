import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/ml_api_config.dart';
import '../models/forecast_model.dart';

/// Kegagalan yang pesannya sudah siap ditampilkan ke pengguna.
class ForecastFailure implements Exception {
  const ForecastFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Sumber data fitur Analitik & Prediksi.
///
/// Semua query mengandalkan Row Level Security (RLS): data otomatis
/// tersaring ke toko milik pengguna yang login — tidak perlu filter
/// `store_id` manual.
///
/// Konvensi yang sama dengan [ProductRepository]:
///   - Lempar [ForecastFailure] untuk semua kegagalan yang bisa ditampilkan.
///   - Kode Supabase yang penting diterjemahkan ke pesan Indonesia.
class ForecastRepository {
  ForecastRepository({
    required SupabaseClient client,
    http.Client? httpClient,
  })  : _client = client,
        _httpClient = httpClient ?? http.Client();

  final SupabaseClient _client;
  final http.Client _httpClient;
  final Map<String, Forecast> _liveCache = {};

  void clearLiveCache() => _liveCache.clear();

  // -------------------------------------------------------------------------
  // Query utama
  // -------------------------------------------------------------------------

  /// Prediksi terbaru untuk satu produk, lengkap dengan detail harian
  /// dan metadata model.
  ///
  /// Bila [horizonDays] diberikan, diprioritaskan mencari forecast terbaru
  /// dengan horizon tersebut (atau lebih panjang), lalu fallback ke forecast
  /// terbaru produk bila horizon khusus belum tersedia.
  ///
  /// Mengembalikan `null` bila belum ada prediksi untuk produk ini.
  Future<Forecast?> fetchLatestForecast(
    String productId, {
    int? horizonDays,
  }) async {
    if (horizonDays != null) {
      final cached = _liveCache['$productId-$horizonDays'];
      if (cached != null) return cached;
    }

    const columns =
        'id, product_id, horizon_days, days_until_stockout, '
        'avg_daily_demand, generated_at, '
        'ml_models ( id, name, version, algorithm, mape, rmse, mae, trained_at ), '
        'forecast_details ( forecast_date, predicted_qty, lower_bound, upper_bound )';
    try {
      Map<String, dynamic>? row;
      if (horizonDays != null) {
        row = await _client
            .from('forecasts')
            .select(columns)
            .eq('product_id', productId)
            .eq('horizon_days', horizonDays)
            .order('generated_at', ascending: false)
            .limit(1)
            .maybeSingle();
      }

      row ??= await _client
          .from('forecasts')
          .select(columns)
          .eq('product_id', productId)
          .order('generated_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (row == null) return null;
      return Forecast.fromJson(row);
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memuat prediksi.');
    } on FormatException catch (error) {
      throw ForecastFailure('Data prediksi tidak sesuai: ${error.message}');
    }
  }

  /// Prediksi terbaru untuk **semua produk aktif** milik toko.
  ///
  /// Berguna untuk halaman ringkasan / daftar status stok semua produk.
  /// Detail harian (`forecast_details`) tidak dimuat agar query ringan.
  Future<List<Forecast>> fetchAllLatestForecasts() async {
    try {
      // Ambil forecast_id terbaru per produk via subquery lateral di
      // sisi Supabase: kita filter generated_at = MAX per product_id.
      // Cara paling mudah dengan PostgREST: ambil semua, lalu deduplikasi
      // di Dart — volume kecil (≤ ratusan produk) sehingga aman.
      final rows = await _client
          .from('forecasts')
          .select(
            'id, product_id, horizon_days, days_until_stockout, '
            'avg_daily_demand, generated_at, '
            'ml_models ( id, name, version, algorithm, mape, rmse, mae, trained_at )',
          )
          .order('generated_at', ascending: false);

      final forecasts = rows
          .map((e) => Forecast.fromJson(e))
          .toList();

      // Deduplikasi: ambil hanya yang terbaru per product_id.
      final Map<String, Forecast> latest = {};
      for (final f in forecasts) {
        final existing = latest[f.productId];
        if (existing == null ||
            f.generatedAt.isAfter(existing.generatedAt)) {
          latest[f.productId] = f;
        }
      }

      return latest.values.toList();
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memuat daftar prediksi.');
    } on FormatException catch (error) {
      throw ForecastFailure('Data prediksi tidak sesuai: ${error.message}');
    }
  }

  /// Mengambil data penjualan aktual harian untuk N hari ke belakang (default 7 hari).
  /// Mengembalikan list double panjang `days`, urut dari H-(days-1) sampai H-0 (hari ini).
  Future<List<double>> fetchRecentDailySales(
    String productId, {
    int days = 7,
  }) async {
    try {
      final now = DateTime.now();
      final startDate = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: days - 1));

      final rows = await _client
          .from('stock_movements')
          .select('quantity, created_at')
          .eq('product_id', productId)
          .eq('movement_type', 'OUT')
          .gte('created_at', startDate.toUtc().toIso8601String());

      final Map<String, double> dailyMap = {};
      for (final r in (rows as List)) {
        final dt = DateTime.parse(r['created_at'] as String).toLocal();
        final key =
            '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
        final qty = (r['quantity'] as num).toDouble();
        dailyMap[key] = (dailyMap[key] ?? 0.0) + qty;
      }

      final result = <double>[];
      for (var i = days - 1; i >= 0; i--) {
        final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
        final key =
            '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        result.add(dailyMap[key] ?? 0.0);
      }
      return result;
    } catch (_) {
      return List.filled(days, 0.0);
    }
  }

  /// Riwayat prediksi untuk satu produk (tanpa detail harian), terbaru lebih
  /// dulu. Berguna untuk menunjukkan seberapa sering pipeline ML dijalankan.
  Future<List<Forecast>> fetchForecastHistory(
    String productId, {
    int limit = 10,
  }) async {
    try {
      final rows = await _client
          .from('forecasts')
          .select(
            'id, product_id, horizon_days, days_until_stockout, '
            'avg_daily_demand, generated_at, '
            'ml_models ( id, name, version, algorithm, mape, rmse, mae, trained_at )',
          )
          .eq('product_id', productId)
          .order('generated_at', ascending: false)
          .limit(limit);

      return rows
          .map((e) => Forecast.fromJson(e))
          .toList();
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memuat riwayat prediksi.');
    } on FormatException catch (error) {
      throw ForecastFailure('Data prediksi tidak sesuai: ${error.message}');
    }
  }

  // -------------------------------------------------------------------------
  // Prediksi real-time (FastAPI POST /predict)
  // -------------------------------------------------------------------------

  /// Memanggil endpoint `POST /predict` pada FastAPI ML Service secara
  /// langsung (on-demand) untuk [horizonDays] (7, 14, atau 30 hari).
  ///
  /// Bila riwayat penjualan di Supabase sudah >= 28 hari, data riwayat dikirim
  /// langsung agar memakai transaksi terbaru; jika kurang, `history` tidak
  /// dikirim agar layanan ML dapat memakai model registry SKU bila tersedia.
  Future<Forecast> predictOnDemand({
    required String productId,
    required String stockCode,
    required int currentStock,
    int horizonDays = 7,
    int leadTimeDays = 3,
    String? baseUrlOverride,
  }) async {
    final rawBase = (baseUrlOverride ?? MlApiConfig.normalizedBaseUrl).trim();
    final baseUrl = rawBase.endsWith('/')
        ? rawBase.substring(0, rawBase.length - 1)
        : rawBase;

    if (baseUrl.isEmpty) {
      throw const ForecastFailure(
        'URL server ML belum diatur. Tambahkan ML_API_URL di env.json.',
      );
    }

    final history = await _fetchHistoryPoints(productId, days: 90);
    final payload = <String, dynamic>{
      'product_id': stockCode,
      'horizon_days': horizonDays,
      'current_stock': currentStock.toDouble(),
      'lead_time_days': leadTimeDays,
      if (history.length >= 28) 'history': history,
    };

    try {
      final response = await _httpClient
          .post(
            Uri.parse('$baseUrl/predict'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw ForecastFailure(
          'Server ML mengembalikan status ${response.statusCode}.',
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final status = data['status'] as String? ?? 'ok';
      if (status != 'ok') {
        final serverMsg = (data['message'] as String? ?? '').trim();
        if (status == 'insufficient_data' && history.length < 35) {
          if (history.isEmpty) {
            throw const ForecastFailure(
              'Belum ada riwayat penjualan untuk produk ini. '
              'Catat transaksi minimal 35 hari agar prediksi ML dapat dihitung.',
            );
          }
          throw ForecastFailure(
            'Riwayat penjualan produk ini baru ${history.length} hari. '
            'Minimal 35 hari transaksi dibutuhkan agar prediksi ML dapat dihitung.',
          );
        }
        throw ForecastFailure(
          serverMsg.isNotEmpty
              ? serverMsg
              : 'Data penjualan belum mencukupi (minimal 35 hari) untuk produk ini.',
        );
      }

      final forecast = _mapPredictResponse(productId: productId, data: data);
      _liveCache['$productId-$horizonDays'] = forecast;
      return forecast;
    } on ForecastFailure {
      rethrow;
    } on TimeoutException {
      throw const ForecastFailure(
        'Waktu tunggu ke server ML habis. Pastikan ml-service sedang berjalan.',
      );
    } on http.ClientException {
      throw ForecastFailure(
        'Tidak dapat terhubung ke server ML ($baseUrl). Pastikan ml-service aktif.',
      );
    } on FormatException catch (error) {
      throw ForecastFailure('Respons server ML tidak valid: ${error.message}');
    } catch (error) {
      throw ForecastFailure('Gagal menjalankan prediksi: $error');
    }
  }

  Future<List<Map<String, dynamic>>> _fetchHistoryPoints(
    String productId, {
    int days = 90,
  }) async {
    try {
      final now = DateTime.now();
      final startDate = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: days - 1));

      final rows = await _client
          .from('stock_movements')
          .select('quantity, created_at')
          .eq('product_id', productId)
          .eq('movement_type', 'OUT')
          .gte('created_at', startDate.toUtc().toIso8601String());

      final dailyMap = <String, double>{};
      for (final r in (rows as List)) {
        final dt = DateTime.parse(r['created_at'] as String).toLocal();
        final key =
            '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
        final qty = (r['quantity'] as num).toDouble();
        dailyMap[key] = (dailyMap[key] ?? 0.0) + qty;
      }

      final keys = dailyMap.keys.toList()..sort();
      return keys
          .map((date) => {'date': date, 'quantity': dailyMap[date]!})
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Forecast _mapPredictResponse({
    required String productId,
    required Map<String, dynamic> data,
  }) {
    final predictions = (data['predictions'] as List<dynamic>? ?? const [])
        .map((item) {
          final p = item as Map<String, dynamic>;
          return ForecastDetail(
            forecastDate: DateTime.parse(p['date'] as String),
            predictedQty: (p['predicted_qty'] as num).toDouble(),
            lowerBound: (p['lower_bound'] as num?)?.toDouble(),
            upperBound: (p['upper_bound'] as num?)?.toDouble(),
          );
        })
        .toList();

    final stockout = data['stockout'] as Map<String, dynamic>? ?? const {};
    final metrics = data['metrics'] as Map<String, dynamic>? ?? const {};
    final rawMape = (metrics['mape'] as num?)?.toDouble();
    final mapePercent = rawMape == null
        ? null
        : (rawMape <= 1.0 ? rawMape * 100.0 : rawMape);
    final modelName = data['model'] as String?;
    final trainedAtRaw = data['trained_at'] as String?;
    final pipelineVersion = data['pipeline_version'] as String? ?? 'live';

    return Forecast(
      id: 'live-${DateTime.now().millisecondsSinceEpoch}',
      productId: productId,
      horizonDays: (data['horizon_days'] as num?)?.toInt() ?? predictions.length,
      generatedAt: DateTime.now(),
      daysUntilStockout: (stockout['days_until_stockout'] as num?)?.toInt(),
      avgDailyDemand: (data['avg_daily_demand'] as num?)?.toDouble(),
      mlModel: modelName == null
          ? null
          : MlModel(
              id: 'live-model',
              name: modelName,
              version: pipelineVersion,
              algorithm: modelName,
              mape: mapePercent,
              rmse: (metrics['rmse'] as num?)?.toDouble(),
              mae: (metrics['mae'] as num?)?.toDouble(),
              trainedAt: trainedAtRaw == null
                  ? null
                  : DateTime.tryParse(trainedAtRaw)?.toLocal(),
            ),
      details: predictions,
    );
  }

  // -------------------------------------------------------------------------
  // Kandidat restock (wrapper RPC restock_alert_candidates)
  // -------------------------------------------------------------------------

  /// Memanggil RPC `restock_alert_candidates` yang sudah ada di schema.sql.
  ///
  /// Mengembalikan daftar produk yang perlu restock segera beserta alasannya.
  /// [alertDays]  : berapa hari ke depan sebagai ambang peringatan (default 7).
  /// [maxAgeHours]: berapa jam prediksi dianggap masih segar (default 24).
  Future<List<Map<String, dynamic>>> fetchRestockCandidates({
    int alertDays = 7,
    int maxAgeHours = 24,
  }) async {
    try {
      final rows = await _client.rpc(
        'restock_alert_candidates',
        params: {
          'p_alert_days': alertDays,
          'p_max_age': '$maxAgeHours hours',
        },
      );
      return List<Map<String, dynamic>>.from(rows as List);
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memuat kandidat restock.');
    }
  }

  // -------------------------------------------------------------------------
  // Error helper (pola sama persis dengan ProductRepository)
  // -------------------------------------------------------------------------

  ForecastFailure _failure(PostgrestException error, String fallback) {
    // Skema belum dijalankan / fungsi tidak ditemukan.
    if (const {'42P01', '42883', 'PGRST202', 'PGRST205'}
        .contains(error.code)) {
      return const ForecastFailure(
        'Tabel prediksi belum tersedia. Jalankan schema.sql di Supabase '
        'SQL Editor.',
      );
    }
    // Akses ditolak RLS.
    if (error.code == '42501') {
      return const ForecastFailure(
        'Akses ditolak. Pastikan akun memiliki toko dan policy RLS sudah aktif.',
      );
    }
    return ForecastFailure('$fallback ${error.message}');
  }
}
