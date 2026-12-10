import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/services/api_service.dart';
import 'package:metis_mobile/features/enterprise/enterprise_screen.dart';

class WorkspaceAuth extends AuthProvider {
  WorkspaceAuth(this.granted);
  final bool granted;
  @override
  bool can(String permission) => granted;
}

class WorkspaceApi extends ApiService {
  int requests = 0;
  @override
  Future<Map<String, dynamic>> getStockWorkspace({
    int page = 1,
    String search = '',
    String level = '',
  }) async {
    requests++;
    return {
      'data': [
        {
          'product': {'name': 'Field product'},
          'warehouse': {'name': 'Central warehouse'},
          'quantity': 20,
          'available': 18,
        },
      ],
      'meta': {'last_page': 2},
      'stats': {'total_products': 1},
    };
  }

  @override
  Future<Map<String, dynamic>> getAnalyticsWorkspace({
    String period = 'last30',
  }) async {
    requests++;
    return {
      'kpis': {'totalSales': 1250},
      'charts': {},
      'tables': {},
    };
  }
}

void main() {
  testWidgets('inventory uses backend records and pagination', (tester) async {
    final api = WorkspaceApi();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => WorkspaceAuth(true),
        child: MaterialApp(
          home: EnterpriseScreen(
            module: EnterpriseModule.inventory,
            apiService: api,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Field product'), findsOneWidget);
    expect(find.text('Page 1 of 2'), findsOneWidget);
    expect(api.requests, 1);
  });
  testWidgets('unauthorized workspace makes no data request', (tester) async {
    final api = WorkspaceApi();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => WorkspaceAuth(false),
        child: MaterialApp(
          home: EnterpriseScreen(
            module: EnterpriseModule.inventory,
            apiService: api,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('You do not have access to this workspace.'),
      findsOneWidget,
    );
    expect(api.requests, 0);
  });
  testWidgets('analytics shows server KPI and period selector', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => WorkspaceAuth(true),
        child: MaterialApp(
          home: EnterpriseScreen(
            module: EnterpriseModule.analytics,
            apiService: WorkspaceApi(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Total Sales'), findsOneWidget);
    expect(find.text('₹1250'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
  });
}
