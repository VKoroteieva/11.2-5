import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

void main() {
  runApp(const MaterialApp(
    home: DashboardScreen(),
    debugShowCheckedModeBanner: false,
  ));
}

// ---------------- 1. МОДЕЛІ ДАНИХ (Data Models) ----------------
class DashboardData {
  final Map<String, dynamic>? weather;
  final List<dynamic>? news;
  final Map<String, dynamic>? stocks;

  DashboardData({this.weather, this.news, this.stocks});
}

// ---------------- 2. FACTORY: СТВОРЕННЯ КЛІЄНТІВ DIO ----------------
class ApiClientFactory {
  static const String weatherApiKey = 'fake_weather_key';
  static const String newsApiKey = 'fake_news_key';
  static const String stocksApiKey = 'fake_stocks_key';

  static Dio createWeatherClient() {
    final dio = Dio(BaseOptions(
      baseUrl: 'https://api.openweathermap.org/data/2.5',
      connectTimeout: const Duration(seconds: 5),
    ));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        options.queryParameters['appid'] = weatherApiKey;
        return handler.next(options);
      },
    ));
    return dio;
  }

  static Dio createNewsClient() {
    final dio = Dio(BaseOptions(
      baseUrl: 'https://newsapi.org/v2',
      connectTimeout: const Duration(seconds: 5),
      headers: {'X-Api-Key': newsApiKey},
    ));
    return dio;
  }

  static Dio createStocksClient() {
    final dio = Dio(BaseOptions(
      baseUrl: 'https://www.alphavantage.co',
      connectTimeout: const Duration(seconds: 5),
    ));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        options.queryParameters['apikey'] = stocksApiKey;
        return handler.next(options);
      },
    ));
    return dio;
  }
}

// ---------------- 3. СЕРВІС: АГРЕГАЦІЯ ТА PARALLEL REQUESTS ----------------
class AggregatorService {
  // Імітація роботи серверів (щоб працювало без куплених API-ключів)
  Future<Map<String, dynamic>> fetchWeather() async {
    await Future.delayed(const Duration(seconds: 1));
    return {'temp': 22, 'condition': 'Сонячно', 'city': 'Київ'};
  }

  Future<List<dynamic>> fetchNews() async {
    await Future.delayed(const Duration(seconds: 1));
    return [
      {'title': 'Реліз Flutter 2026', 'source': 'TechNews'},
      {'title': 'Новини ШІ: Прорив у Dart', 'source': 'IT Weekly'},
    ];
  }

  Future<Map<String, dynamic>> fetchStocks() async {
    await Future.delayed(const Duration(seconds: 1));
    // Штучно робимо помилку для демонстрації Partial Failure Handling
    throw Exception('Сервер акцій недоступний');
  }

  // Паралельний запуск через Future.wait з виправленим catchError
  Future<DashboardData> getAggregatedData() async {
    Map<String, dynamic>? weatherData;
    List<dynamic>? newsData;
    Map<String, dynamic>? stocksData;

    try {
      await Future.wait([
        fetchWeather().then((v) => weatherData = v).catchError((e) {
          print('Weather fail: $e');
          return <String, dynamic>{}; // Dart 3 вимагає повертати пусту мапу
        }),
        fetchNews().then((v) => newsData = v).catchError((e) {
          print('News fail: $e');
          return <dynamic>[]; // Dart 3 вимагає повертати пустий список
        }),
        fetchStocks().then((v) => stocksData = v).catchError((e) {
          print('Stocks fail: $e');
          return <String, dynamic>{}; // Dart 3 вимагає повертати пусту мапу
        }),
      ]);
    } catch (e) {
      print('Загальна помилка агрегації: $e');
    }

    return DashboardData(
      weather: weatherData?.isEmpty == true ? null : weatherData,
      news: newsData?.isEmpty == true ? null : newsData,
      stocks: stocksData?.isEmpty == true ? null : stocksData,
    );
  }
}

// ---------------- 4. UI: ГОЛОВНИЙ ЕКРАН ДАШБОРДУ ----------------
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final AggregatorService _service = AggregatorService();
  DashboardData? _data;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    final aggregated = await _service.getAggregatedData();
    setState(() {
      _data = aggregated;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Multi-API Агрегатор'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: "Оновити все",
            onPressed: _isLoading ? null : _loadAllData,
          )
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Погода
                  _buildSectionTitle('🌤️ Погода'),
                  _data?.weather != null
                      ? _buildWeatherCard(_data!.weather!)
                      : _buildErrorCard('Помилка завантаження погоди'),

                  const SizedBox(height: 20),

                  // Новини
                  _buildSectionTitle('📰 Новини'),
                  _data?.news != null && _data!.news!.isNotEmpty
                      ? _buildNewsList(_data!.news!)
                      : _buildErrorCard('Помилка завантаження новин'),

                  const SizedBox(height: 20),

                  // Акції
                  _buildSectionTitle('📈 Курси Акцій'),
                  _data?.stocks != null
                      ? _buildStocksCard(_data!.stocks!)
                      : _buildErrorCard(
                          'Сервер акцій недоступний (Partial failure demonstration)'),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildWeatherCard(Map<String, dynamic> weather) {
    return Card(
      color: Colors.lightBlue.shade50,
      child: ListTile(
        leading: const Icon(Icons.wb_sunny, color: Colors.orange, size: 40),
        title: Text('${weather['city']}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('Стан: ${weather['condition']}'),
        trailing: Text(
          '${weather['temp']}°C',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildNewsList(List<dynamic> news) {
    return Column(
      children: news.map((item) {
        return Card(
          child: ListTile(
            leading: const Icon(Icons.article, color: Colors.deepPurple),
            title: Text(item['title'] ?? ''),
            subtitle: Text('Джерело: ${item['source']}'),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildStocksCard(Map<String, dynamic> stocks) {
    return const Card(
      child: ListTile(
        leading: Icon(Icons.trending_up, color: Colors.green),
        title: Text('AAPL (Apple Inc.)'),
        trailing: Text('\$185.20'),
      ),
    );
  }

  Widget _buildErrorCard(String message) {
    return Card(
      color: Colors.red.shade50,
      child: ListTile(
        leading: const Icon(Icons.error_outline, color: Colors.red),
        title: const Text('Дані відсутні'),
        subtitle: Text(message),
      ),
    );
  }
}
