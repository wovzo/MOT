import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../domain/entities/focus_restriction_state.dart';
import '../../domain/entities/installed_app_info.dart';
import '../providers/focus_mode_providers.dart';

class AppSelectionResult {
  final List<String> blockedAppIds;
  final List<String> allowedAppIds;

  const AppSelectionResult({
    required this.blockedAppIds,
    required this.allowedAppIds,
  });
}

class AppSelectionScreen extends ConsumerStatefulWidget {
  final List<String> initialBlockedAppIds;
  final List<String> initialAllowedAppIds;
  final int initialTabIndex;

  const AppSelectionScreen({
    super.key,
    required this.initialBlockedAppIds,
    required this.initialAllowedAppIds,
    this.initialTabIndex = 0,
  });

  @override
  ConsumerState<AppSelectionScreen> createState() => _AppSelectionScreenState();
}

class _AppSelectionScreenState extends ConsumerState<AppSelectionScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late Set<String> _blockedIds;
  late Set<String> _allowedIds;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    _blockedIds = Set<String>.from(widget.initialBlockedAppIds);
    _allowedIds = Set<String>.from(widget.initialAllowedAppIds);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _toggleBlocked(InstalledAppInfo app) {
    if (app.isEssential) return;
    setState(() {
      if (_blockedIds.contains(app.packageName)) {
        _blockedIds.remove(app.packageName);
      } else {
        _allowedIds.remove(app.packageName);
        _blockedIds.add(app.packageName);
      }
    });
  }

  void _toggleAllowed(InstalledAppInfo app) {
    setState(() {
      if (_allowedIds.contains(app.packageName)) {
        _allowedIds.remove(app.packageName);
      } else {
        _blockedIds.remove(app.packageName);
        _allowedIds.add(app.packageName);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final capsAsync = ref.watch(focusPlatformCapabilitiesProvider);
    final appsAsync = ref.watch(installedAppsProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Select Applications'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(
                context,
                AppSelectionResult(
                  blockedAppIds: _blockedIds.toList()..sort(),
                  allowedAppIds: _allowedIds.toList()..sort(),
                ),
              );
            },
            child: const Text(
              'Done',
              style: TextStyle(
                color: AppTheme.growthTeal,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.focusPurple,
          tabs: [
            Tab(text: 'Blocked (${_blockedIds.length})'),
            Tab(text: 'Allowed (${_allowedIds.length})'),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search installed applications...',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.white54),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppTheme.surfaceCard,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          capsAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (caps) {
              if (caps.canDiscoverApps) {
                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Text(
                    'Essential system, phone, and emergency calling apps are automatically protected and cannot be blocked.',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                );
              }
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppTheme.streakAmber.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline,
                        color: AppTheme.streakAmber, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        caps.status ==
                                PlatformCapabilityStatus.requiresEntitlement
                            ? 'Application discovery on iOS requires Apple FamilyControls entitlement approval.'
                            : caps.explanation,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTabBody(appsAsync, isBlockedTab: true),
                _buildTabBody(appsAsync, isBlockedTab: false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBody(
    AsyncValue<List<InstalledAppInfo>> appsAsync, {
    required bool isBlockedTab,
  }) {
    final selectedSet = isBlockedTab ? _blockedIds : _allowedIds;

    return appsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppTheme.focusPurple),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Unable to inspect installed applications: $err',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white60),
          ),
        ),
      ),
      data: (apps) {
        final filtered = apps.where((app) {
          if (_query.isEmpty) return true;
          return app.appName.toLowerCase().contains(_query) ||
              app.packageName.toLowerCase().contains(_query);
        }).toList();

        if (apps.isEmpty) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.apps_outage_outlined,
                        color: Colors.white38, size: 42),
                    const SizedBox(height: 10),
                    const Text(
                      'App Discovery Unavailable on This Platform',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'MOT never shows fake device apps. Installed applications can only be listed on supported mobile devices with required OS permissions.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (selectedSet.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Saved ${isBlockedTab ? 'Blocked' : 'Allowed'} Selections (${selectedSet.length})',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: selectedSet
                      .map(
                        (pkg) => Chip(
                          label: Text(pkg,
                              style: const TextStyle(color: Colors.white)),
                          backgroundColor: AppTheme.surfaceCard,
                          deleteIconColor: Colors.white54,
                          onDeleted: () {
                            setState(() => selectedSet.remove(pkg));
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          );
        }

        if (filtered.isEmpty) {
          return const Center(
            child: Text(
              'No matching applications found.',
              style: TextStyle(color: Colors.white60),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final app = filtered[index];
            final isSelected = selectedSet.contains(app.packageName);
            final blockedElsewhere = isBlockedTab
                ? _allowedIds.contains(app.packageName)
                : _blockedIds.contains(app.packageName);

            return Material(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(12),
              child: CheckboxListTile(
                value: isSelected,
                activeColor:
                    isBlockedTab ? AppTheme.alertRed : AppTheme.growthTeal,
                onChanged: (isBlockedTab && app.isEssential)
                    ? null
                    : (_) {
                        if (isBlockedTab) {
                          _toggleBlocked(app);
                        } else {
                          _toggleAllowed(app);
                        }
                      },
                secondary: app.iconBytes != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          app.iconBytes!,
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                        ),
                      )
                    : CircleAvatar(
                        backgroundColor: Colors.white10,
                        child: Text(
                          app.appName.isNotEmpty
                              ? app.appName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                title: Text(
                  app.appName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  app.isEssential
                      ? 'Essential system app (protected)'
                      : blockedElsewhere
                          ? '${app.packageName} (currently in ${isBlockedTab ? 'Allowed' : 'Blocked'})'
                          : app.packageName,
                  style: TextStyle(
                    color: app.isEssential
                        ? AppTheme.growthTeal
                        : Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
