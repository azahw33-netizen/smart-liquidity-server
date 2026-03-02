import 'dart:convert';
import 'dart:math';
import 'dart:io'; // 👈 مكتبة جديدة لإنشاء السيرفر الوهمي
import 'package:firedart/firedart.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

const projectId = 'smart-liquidity-engine';

void main() async {
  print("==================================================");
  print("🧠⚡ محرك السيولة الشامل (The Master Node) يعمل الآن");
  print("==================================================");

  // --- 🌐 الخدعة الهندسية (Dummy HTTP Server) لمنصة Render ---
  // نفتح منفذ (Port) لكي تظن السحابة أننا موقع إلكتروني ولا تغلق السيرفر
  var port = int.parse(Platform.environment['PORT'] ?? '8080');
  var server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  print("🌐 [Health Check]: تم فتح الباب الوهمي للسحابة على بورت $port");

  // إذا حاول أي شخص الدخول للرابط، نعطيه هذه الرسالة فقط
  server.listen((HttpRequest request) {
    request.response
      ..write('Smart Liquidity Master Node is Running 24/7! 🚀')
      ..close();
  });
  // -------------------------------------------------------------

  Firestore.initialize(projectId);
  print("☁️ تم الربط السحابي بنجاح.");

  final marketChannel = WebSocketChannel.connect(
    Uri.parse('wss://stream.binance.com:9443/ws/!ticker@arr'),
  );
  final tradeChannel = WebSocketChannel.connect(
    Uri.parse('wss://stream.binance.com:9443/ws/btcusdt@trade/paxgusdt@trade'),
  );
  final depthChannel = WebSocketChannel.connect(
    Uri.parse('wss://stream.binance.com:9443/ws/btcusdt@depth20@100ms'),
  );

  print("📡 جميع الرادارات الـ 3 متصلة وتعمل بالتوازي...\n");

  List<double> btcMemory = [];
  List<double> paxgMemory = [];
  DateTime? lastCorrelationSignal;
  DateTime? lastWhaleSignal;
  Map<String, double> lastPrices = {};
  Map<String, DateTime> lastSpiderSignals = {};

  List<String> targetAssets = [
    'BTCUSDT',
    'ETHUSDT',
    'BNBUSDT',
    'SOLUSDT',
    'XRPUSDT',
    'ADAUSDT',
    'AVAXUSDT',
    'LINKUSDT',
  ];

  marketChannel.stream.listen((message) {
    final List<dynamic> data = jsonDecode(message);
    for (var ticker in data) {
      String symbol = ticker['s'];
      if (targetAssets.contains(symbol)) {
        double currentPrice = double.parse(ticker['c']);
        if (lastPrices.containsKey(symbol)) {
          double percentChange =
              ((currentPrice - lastPrices[symbol]!) / lastPrices[symbol]!) *
              100;
          if (percentChange.abs() >= 0.25) {
            DateTime now = DateTime.now();
            if (!lastSpiderSignals.containsKey(symbol) ||
                now.difference(lastSpiderSignals[symbol]!).inSeconds > 45) {
              lastSpiderSignals[symbol] = now;
              String type = percentChange > 0 ? 'PUMP 🚀' : 'DUMP 🩸';
              String assetName = symbol.replaceAll('USDT', '');
              print("🕸️ [العنكبوت]: انفجار في $assetName ($type)");
              _sendSignalToCloud(
                assetName,
                type,
                currentPrice.toStringAsFixed(4),
                "تغير مفاجئ بنسبة ${percentChange.toStringAsFixed(3)}% في ثانية",
              );
            }
          }
        }
        lastPrices[symbol] = currentPrice;
      }
    }
  });

  tradeChannel.stream.listen((message) {
    final data = jsonDecode(message);
    double currentPrice = double.parse(data['p']);
    if (data['s'] == 'BTCUSDT') {
      btcMemory.add(currentPrice);
      if (btcMemory.length > 10) btcMemory.removeAt(0);
    } else if (data['s'] == 'PAXGUSDT') {
      paxgMemory.add(currentPrice);
      if (paxgMemory.length > 10) paxgMemory.removeAt(0);
    }

    if (btcMemory.length == 10 && paxgMemory.length == 10) {
      double correlation = calculatePearsonCorrelation(btcMemory, paxgMemory);
      if (correlation <= -0.8) {
        DateTime now = DateTime.now();
        if (lastCorrelationSignal == null ||
            now.difference(lastCorrelationSignal!).inSeconds > 45) {
          lastCorrelationSignal = now;
          String direction = btcMemory.last < btcMemory.first
              ? "سحب سيولة من BTC"
              : "ضخ سيولة في BTC";
          print("⚖️ [الارتباط]: انتقال سيولة! ($direction)");
          _sendSignalToCloud(
            'BTC/PAXG',
            'LIQUIDITY SHIFT 🌊',
            'BTC: ${btcMemory.last}',
            'ارتباط عكسي (${correlation.toStringAsFixed(2)}) - $direction',
          );
        }
      }
    }
  });

  depthChannel.stream.listen((message) {
    final data = jsonDecode(message);
    double totalBids = 0.0, totalAsks = 0.0;
    for (var bid in data['bids']) totalBids += double.parse(bid[1]);
    for (var ask in data['asks']) totalAsks += double.parse(ask[1]);

    if (totalAsks > 0 && totalBids > 0) {
      double buySellRatio = totalBids / totalAsks;
      DateTime now = DateTime.now();
      if (lastWhaleSignal == null ||
          now.difference(lastWhaleSignal!).inSeconds > 45) {
        if (buySellRatio > 4.0) {
          lastWhaleSignal = now;
          print(
            "🐋 [الحيتان]: جدار شراء مخفي! (${buySellRatio.toStringAsFixed(1)}x)",
          );
          _sendSignalToCloud(
            'BTC OrderBook',
            'WHALE BUY WALL 🟢',
            '${totalBids.toStringAsFixed(2)} BTC',
            'السيولة الشرائية المعلقة تفوق البيع بـ ${buySellRatio.toStringAsFixed(1)} أضعاف',
          );
        } else if (buySellRatio < 0.25) {
          lastWhaleSignal = now;
          print(
            "🐋 [الحيتان]: جدار بيع مخفي! (${(1 / buySellRatio).toStringAsFixed(1)}x)",
          );
          _sendSignalToCloud(
            'BTC OrderBook',
            'WHALE SELL WALL 🩸',
            '${totalAsks.toStringAsFixed(2)} BTC',
            'السيولة البيعية المعلقة تفوق الشراء بـ ${(1 / buySellRatio).toStringAsFixed(1)} أضعاف',
          );
        }
      }
    }
  });
}

void _sendSignalToCloud(
  String asset,
  String type,
  String priceInfo,
  String reason,
) async {
  try {
    await Firestore.instance.collection('signals').add({
      'asset': asset,
      'signal_type': type,
      'entry_price': priceInfo,
      'ai_reason': reason,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    });
  } catch (e) {
    print("❌ خطأ سحابي: $e");
  }
}

double calculatePearsonCorrelation(List<double> x, List<double> y) {
  if (x.length != y.length || x.isEmpty) return 0.0;
  double sumX = 0, sumY = 0, sumXY = 0, sumX2 = 0, sumY2 = 0;
  int n = x.length;
  for (int i = 0; i < n; i++) {
    sumX += x[i];
    sumY += y[i];
    sumXY += x[i] * y[i];
    sumX2 += x[i] * x[i];
    sumY2 += y[i] * y[i];
  }
  double numerator = (n * sumXY) - (sumX * sumY);
  double denominator = sqrt(
    (n * sumX2 - sumX * sumX) * (n * sumY2 - sumY * sumY),
  );
  return denominator == 0 ? 0.0 : numerator / denominator;
}
