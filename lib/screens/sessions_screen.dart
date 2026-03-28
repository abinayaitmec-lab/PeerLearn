import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'tabs/find_mentors_tab.dart';
import 'tabs/requests_tab.dart';

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final GlobalKey<RequestsTabState> _requestsTabKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _handleRequestSent() {
    // Switch to Requests tab
    _tabController.animateTo(1);

    // Switch to "Sent Requests" sub-tab and refresh data
    // We delay slightly to ensure the tab view is built/visible
    Future.delayed(const Duration(milliseconds: 100), () {
      _requestsTabKey.currentState?.switchToSentTab();
      _requestsTabKey.currentState?.refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Learning Sessions'),
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.background,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          indicator: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppColors.primary.withValues(alpha: 0.12),
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          tabs: const [
            Tab(text: 'Find Mentors'),
            Tab(text: 'Requests'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          FindMentorsTab(onRequestSent: _handleRequestSent),
          RequestsTab(key: _requestsTabKey),
        ],
      ),
    );
  }
}
