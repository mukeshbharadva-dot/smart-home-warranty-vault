import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/appliance.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/appliance_card.dart';
import '../widgets/summary_metric_card.dart';
import 'add_edit_appliance_screen.dart';
import 'appliance_detail_screen.dart';

class VaultHomeScreen extends StatefulWidget {
  const VaultHomeScreen({super.key});

  @override
  State<VaultHomeScreen> createState() => _VaultHomeScreenState();
}

class _VaultHomeScreenState extends State<VaultHomeScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vault = context.watch<VaultProvider>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColors =
        theme.extension<WarrantyStatusColors>() ?? WarrantyStatusColors.light;

    final filtered = vault.filteredBundles;
    final roomTags = vault.distinctRoomTags;
    final hasActiveFilters =
        vault.searchQuery.isNotEmpty ||
        vault.selectedCategory != null ||
        vault.selectedRoomTag != null;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Warranty Vault Pro'),
            Text(
              'Offline Smart Home Protection',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          if (vault.settings.biometricLockEnabled)
            IconButton(
              tooltip: 'Lock vault now',
              icon: const Icon(Icons.lock_outline_rounded),
              onPressed: vault.lockIfEnabled,
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: vault.isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: vault.initialize,
              child: CustomScrollView(
                slivers: [
                  // Summary KPI cards
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        children: [
                          SummaryMetricCard(
                            label: 'Total Protected Asset Value',
                            value: AppFormatters.formatCurrency(
                              vault.totalProtectedAssetValue,
                              currencyCode: vault.settings.currencyCode,
                              currencySymbol: vault.settings.currencySymbol,
                            ),
                            subtitle:
                                '${vault.activeCoverageCount} of ${vault.allBundles.length} appliances actively covered',
                            icon: Icons.account_balance_wallet_outlined,
                            accentColor: scheme.primary,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: SummaryMetricCard(
                                  label: 'Expiring Soon',
                                  value: '${vault.expiringSoonCount}',
                                  subtitle:
                                      'Next ${vault.settings.alertLeadDays} days',
                                  icon: Icons.schedule_rounded,
                                  accentColor: statusColors.expiringFg,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SummaryMetricCard(
                                  label: 'Active / AMC',
                                  value: '${vault.activeCoverageCount}',
                                  subtitle: 'Protected items',
                                  icon: Icons.verified_user_outlined,
                                  accentColor: statusColors.activeFg,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Search bar & dual filter chip rows (Category + Room/Owner)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _searchController,
                            onChanged: vault.setSearchQuery,
                            decoration: InputDecoration(
                              hintText: 'Search appliance, brand, serial/IMEI, store...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: vault.searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded),
                                      onPressed: () {
                                        _searchController.clear();
                                        vault.setSearchQuery('');
                                      },
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Category',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: const Text('All'),
                                    selected: vault.selectedCategory == null,
                                    onSelected: (_) =>
                                        vault.setSelectedCategory(null),
                                  ),
                                ),
                                ...ApplianceCategory.values.map(
                                  (cat) => Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      avatar: Icon(cat.icon, size: 16),
                                      label: Text(cat.label),
                                      selected: vault.selectedCategory == cat,
                                      onSelected: (_) =>
                                          vault.setSelectedCategory(
                                            vault.selectedCategory == cat
                                                ? null
                                                : cat,
                                          ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (roomTags.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Room / Owner',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: FilterChip(
                                      label: const Text('All Rooms'),
                                      selected: vault.selectedRoomTag == null,
                                      onSelected: (_) =>
                                          vault.setSelectedRoomTag(null),
                                    ),
                                  ),
                                  ...roomTags.map(
                                    (room) => Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: FilterChip(
                                        label: Text(room),
                                        selected: vault.selectedRoomTag == room,
                                        onSelected: (_) =>
                                            vault.setSelectedRoomTag(
                                              vault.selectedRoomTag == room
                                                  ? null
                                                  : room,
                                            ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Stored Appliances (${filtered.length})',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (hasActiveFilters)
                                TextButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    vault.clearFilters();
                                  },
                                  child: const Text('Reset filters'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Appliance cards or empty state
                  if (filtered.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              hasActiveFilters
                                  ? Icons.filter_alt_off_rounded
                                  : Icons.inventory_2_outlined,
                              size: 52,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              hasActiveFilters
                                  ? 'No appliances match your filters'
                                  : 'Your Warranty Vault is empty',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              hasActiveFilters
                                  ? 'Try clearing your search or category/room filters.'
                                  : 'Tap "Add Appliance" below to scan a bill with offline OCR.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (hasActiveFilters)
                              OutlinedButton(
                                onPressed: () {
                                  _searchController.clear();
                                  vault.clearFilters();
                                },
                                child: const Text('Clear Filters'),
                              )
                            else
                              FilledButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        const AddEditApplianceScreen(),
                                  ),
                                ),
                                icon: const Icon(Icons.add_rounded),
                                label: const Text('Add First Appliance'),
                              ),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                      sliver: SliverList.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final bundle = filtered[index];
                          return ApplianceCard(
                            bundle: bundle,
                            settings: vault.settings,
                            fileStorage: vault.fileStorageService,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ApplianceDetailScreen(
                                  applianceId: bundle.appliance.id,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
