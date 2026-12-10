import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/screens/home_screen.dart';
import 'package:metis_mobile/services/api_service.dart';
import 'package:metis_mobile/theme/app_theme.dart';

class DashboardFixture extends ApiService {
  String? requestedPeriod;
  Map<String, dynamic> result() => {
    'metrics': {
      'totalOrders': 12,
      'totalRevenue': 2000,
      'totalCustomers': 35,
      'totalProducts': 44,
      'totalDelivered': 7,
      'totalReturned': 1,
    },
    'orderStatusRaw': {'delivered': 7, 'returned': 1},
    'dashboardData': {
      'revenue_daily_90': [
        {'month': 'Dec 1', 'revenue': 100},
        {'month': 'Dec 2', 'revenue': 200},
      ],
      'users': [
        {'day': 1, 'newUsers': 3},
      ],
      'salesByLocation': [
        {'name': 'Surat', 'value': 2000, 'orders': 12},
      ],
      'orderValueReport': {
        'totals': {'orders': 12, 'booked': 2000},
        'states': [],
        'offices': [],
        'statuses': [],
      },
      'recentOrders': [],
      'futureOrders': [],
    },
  };
  @override
  Future<Map<String, dynamic>> getDashboardData() async => result();
  @override
  Future<Map<String, dynamic>> getDashboardForPeriod(
    String period, {
    String? from,
    String? to,
  }) async {
    requestedPeriod = period;
    return result();
  }
}

void main() {
  testWidgets(
    'dashboard has native backend reporting and switches period at phone width',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = DashboardFixture();
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(apiService: api),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: HomeScreen(apiService: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Find customer & create order'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('today')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Last 7 days').last);
      await tester.pumpAndSettle();
      expect(api.requestedPeriod, 'last_7_days');
      expect(find.text('Quick access'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Sales insights & reports'),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Sales insights & reports'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sales insights & reports'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Revenue trend'),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Revenue trend'));
      await tester.pumpAndSettle();
      expect(find.text('₹300.00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
