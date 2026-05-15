import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show LinearProgressIndicator;
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'app_state.dart';
import 'models.dart';

int _initialTabIndexFromEnvironment() {
  switch (const String.fromEnvironment('SCREENSHOT_TAB')) {
    case 'materials':
      return 1;
    case 'stock':
      return 2;
    case 'waste':
      return 3;
    case 'restock':
      return 4;
    case 'analytics':
      return 5;
    default:
      return 0;
  }
}

class PrepLedgerApp extends StatefulWidget {
  const PrepLedgerApp({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  State<PrepLedgerApp> createState() => _PrepLedgerAppState();
}

class _PrepLedgerAppState extends State<PrepLedgerApp> {
  late final Future<AppController> _controllerFuture = AppController.create();

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      title: '备料簿',
      theme: const CupertinoThemeData(
        brightness: Brightness.light,
        primaryColor: AppColors.matcha,
        scaffoldBackgroundColor: AppColors.canvas,
        barBackgroundColor: Color(0xF2F7F1E3),
      ),
      home: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: FutureBuilder<AppController>(
          future: _controllerFuture,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const _LoadingScreen();
            }
            return AppScope(
              controller: snapshot.data!,
              child: PrepLedgerShell(initialTabIndex: widget.initialTabIndex),
            );
          },
        ),
      ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const CupertinoPageScaffold(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoActivityIndicator(radius: 14),
            SizedBox(height: 16),
            Text(
              '正在载入门店数据',
              style: TextStyle(color: AppColors.subtleText, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

class PrepLedgerShell extends StatelessWidget {
  const PrepLedgerShell({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  Widget build(BuildContext context) {
    return CupertinoTabScaffold(
      controller: CupertinoTabController(
        initialIndex: initialTabIndex == 0
            ? _initialTabIndexFromEnvironment()
            : initialTabIndex,
      ),
      tabBar: CupertinoTabBar(
        activeColor: AppColors.matcha,
        inactiveColor: AppColors.subtleText,
        backgroundColor: AppColors.surface.withValues(alpha: 0.92),
        border: const Border(
          top: BorderSide(color: AppColors.hairline, width: 0.8),
        ),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.house),
            activeIcon: Icon(CupertinoIcons.house_fill),
            label: '首页',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.cube_box),
            activeIcon: Icon(CupertinoIcons.cube_box_fill),
            label: '原料',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.tray_arrow_down),
            activeIcon: Icon(CupertinoIcons.tray_arrow_down_fill),
            label: '入库',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.exclamationmark_triangle),
            activeIcon: Icon(CupertinoIcons.exclamationmark_triangle_fill),
            label: '损耗',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.doc_text),
            activeIcon: Icon(CupertinoIcons.doc_text_fill),
            label: '补货',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.chart_bar),
            activeIcon: Icon(CupertinoIcons.chart_bar_fill),
            label: '统计',
          ),
        ],
      ),
      tabBuilder: (context, index) {
        final pages = <Widget>[
          const DashboardPage(),
          const MaterialsPage(),
          const StockEntryPage(),
          const WastePage(),
          const RestockPage(),
          const AnalyticsPage(),
        ];
        return CupertinoTabView(builder: (_) => pages[index]);
      },
    );
  }
}

class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    if (scope == null || scope.notifier == null) {
      throw StateError('AppScope not found in widget tree.');
    }
    return scope.notifier!;
  }
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final snapshot = controller.dashboard();
    final urgent = controller.urgentItems();
    return CupertinoPageScaffold(
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('首页'),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(28, 28),
              onPressed: () => _confirmResetDemo(context),
              child: const Icon(CupertinoIcons.refresh_thick),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            sliver: SliverList.list(
              children: [
                DashboardHero(snapshot: snapshot),
                const SizedBox(height: 28),
                const SectionTitle(title: '今天优先处理', subtitle: '先补缺货，再消耗临期批次'),
                const SizedBox(height: 12),
                if (urgent.isEmpty)
                  const EmptyPanel(message: '当前没有需要优先处理的原料。')
                else
                  ...urgent.map((item) => PriorityStrip(item: item)),
                const SizedBox(height: 28),
                const SectionTitle(title: '经营摘要', subtitle: '把要紧的数据压缩到一屏里'),
                const SizedBox(height: 12),
                SummaryPanel(snapshot: snapshot),
                const SizedBox(height: 28),
                const SectionTitle(title: '最近记录', subtitle: '关店前看一眼，确认今天都记全了'),
                const SizedBox(height: 12),
                ActivityFeed(items: snapshot.recentActivities),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MaterialsPage extends StatefulWidget {
  const MaterialsPage({super.key});

  @override
  State<MaterialsPage> createState() => _MaterialsPageState();
}

class _MaterialsPageState extends State<MaterialsPage> {
  String selectedCategory = '全部';
  String query = '';

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final items = controller.materials.where((item) {
      final matchesCategory =
          selectedCategory == '全部' || item.category == selectedCategory;
      final haystack = '${item.name} ${item.defaultSupplier} ${item.note}';
      final matchesQuery = query.isEmpty || haystack.contains(query);
      return matchesCategory && matchesQuery;
    }).toList();

    return CupertinoPageScaffold(
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('原料'),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(28, 28),
              onPressed: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => const MaterialEditorPage(),
                ),
              ),
              child: const Icon(CupertinoIcons.add_circled_solid),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            sliver: SliverList.list(
              children: [
                CupertinoSearchTextField(
                  placeholder: '搜索原料、供应商或备注',
                  backgroundColor: AppColors.surface,
                  onChanged: (value) => setState(() => query = value.trim()),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: materialCategories.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final category = index == 0
                          ? '全部'
                          : materialCategories[index - 1];
                      return GestureDetector(
                        onTap: () =>
                            setState(() => selectedCategory = category),
                        child: FilterChipPill(
                          label: category,
                          active: selectedCategory == category,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),
                SectionTitle(
                  title: '库存列表',
                  subtitle: '当前共 ${controller.materials.length} 个原料档案',
                ),
                const SizedBox(height: 12),
                MaterialGroupList(items: items),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MaterialGroupList extends StatelessWidget {
  const MaterialGroupList({super.key, required this.items});

  final List<InventoryMaterial> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const EmptyPanel(message: '当前筛选下没有原料。');
    }

    final controller = AppScope.of(context);
    return Panel(
      child: Column(
        children: List.generate(items.length * 2 - 1, (index) {
          if (index.isOdd) {
            return const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: DividerLine(),
            );
          }
          final material = items[index ~/ 2];
          final currentStock = controller.inventoryFor(material.id);
          final health = controller.healthFor(material.id);
          final activeBatches = controller.batchesFor(
            material.id,
            activeOnly: true,
          );
          final nextBatch = activeBatches.isEmpty ? null : activeBatches.first;
          return GestureDetector(
            onTap: () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => MaterialDetailPage(materialId: material.id),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                material.name,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            StatusPill(
                              label: health.label,
                              color: health.color,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${material.category} · 当前 ${formatQuantity(currentStock, material.unit)} · 安全库存 ${formatQuantity(material.safetyStock, material.unit)}',
                          style: const TextStyle(
                            color: AppColors.subtleText,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          nextBatch == null
                              ? '${material.defaultSupplier} · 暂无可用批次'
                              : '${material.defaultSupplier} · 最近到期 ${formatMonthDay(nextBatch.expiryDate)}',
                          style: const TextStyle(
                            color: AppColors.subtleText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    CupertinoIcons.chevron_forward,
                    color: AppColors.subtleText,
                    size: 18,
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class MaterialDetailPage extends StatelessWidget {
  const MaterialDetailPage({super.key, required this.materialId});

  final String materialId;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final material = controller.materialById(materialId);
    final currentStock = controller.inventoryFor(material.id);
    final activeBatches = controller.batchesFor(material.id, activeOnly: true);
    final recentWaste = controller.wasteFor(material.id).take(5).toList();
    final suggestion = controller
        .restockSuggestions()
        .where((item) => item.material.id == material.id)
        .firstOrNull;

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(material.name),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(28, 28),
          onPressed: () => _showMaterialActions(context, material),
          child: const Icon(CupertinoIcons.ellipsis_circle),
        ),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            DetailHero(material: material, currentStock: currentStock),
            const SizedBox(height: 24),
            const SectionTitle(title: '库存批次', subtitle: '按到期日排序，先处理最紧张的批次'),
            const SizedBox(height: 12),
            if (activeBatches.isEmpty)
              const EmptyPanel(message: '当前没有可用库存批次。')
            else
              Panel(
                child: Column(
                  children: List.generate(activeBatches.length * 2 - 1, (
                    index,
                  ) {
                    if (index.isOdd) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 18),
                        child: DividerLine(),
                      );
                    }
                    final batch = activeBatches[index ~/ 2];
                    return BatchRow(
                      title: '批次 ${index ~/ 2 + 1}',
                      detail:
                          '到货 ${formatMonthDay(batch.receivedAt)} · 剩余 ${formatQuantity(batch.remainingQuantity, material.unit)}',
                      trailing: '${daysUntil(batch.expiryDate)} 天后到期',
                    );
                  }),
                ),
              ),
            const SizedBox(height: 24),
            const SectionTitle(title: '损耗画像', subtitle: '看清最近一周主要浪费在哪里'),
            const SizedBox(height: 12),
            HeaderStrip(
              title:
                  '近 7 天损耗 ${formatMoney(controller.wasteAmountFor(material.id, since: DateTime.now().subtract(const Duration(days: 7))))}',
              subtitle: recentWaste.isEmpty
                  ? '最近一周还没有损耗记录。'
                  : recentWaste
                        .map(
                          (item) =>
                              '${formatMonthDay(item.happenedAt)} ${item.reason} ${formatQuantity(item.quantity, material.unit)}',
                        )
                        .join(' · '),
              accent: AppColors.alertSoft,
              textColor: AppColors.ink,
            ),
            const SizedBox(height: 24),
            const SectionTitle(title: '补货建议', subtitle: '按安全库存和近 7 天损耗自动计算'),
            const SizedBox(height: 12),
            HeaderStrip(
              title: suggestion == null
                  ? '当前不需要补货'
                  : '建议补货 ${formatQuantity(suggestion.suggestedQuantity, material.unit)}',
              subtitle: suggestion == null
                  ? '当前库存高于安全库存，可以继续观察消耗节奏。'
                  : '当前 ${formatQuantity(suggestion.currentStock, material.unit)}，安全库存 ${formatQuantity(material.safetyStock, material.unit)}，近 7 天损耗 ${formatQuantity(suggestion.recentWaste, material.unit)}。',
              accent: suggestion == null
                  ? AppColors.matchaSoft
                  : AppColors.matchaSoft,
              textColor: suggestion == null
                  ? AppColors.matchaDeep
                  : AppColors.matchaDeep,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: CupertinoButton(
                    color: AppColors.surface,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    onPressed: () => Navigator.of(context).push(
                      CupertinoPageRoute<void>(
                        builder: (_) => StockEntryFormPage(
                          preselectedMaterialId: material.id,
                        ),
                      ),
                    ),
                    child: const Text(
                      '登记入库',
                      style: TextStyle(color: AppColors.ink),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CupertinoButton.filled(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    onPressed: () => Navigator.of(context).push(
                      CupertinoPageRoute<void>(
                        builder: (_) =>
                            WasteFormPage(preselectedMaterialId: material.id),
                      ),
                    ),
                    child: const Text('登记损耗'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMaterialActions(
    BuildContext context,
    InventoryMaterial material,
  ) async {
    final controller = AppScope.of(context);
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (popupContext) {
        return CupertinoActionSheet(
          title: Text(material.name),
          actions: [
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(popupContext).pop();
                Navigator.of(context).push(
                  CupertinoPageRoute<void>(
                    builder: (_) => MaterialEditorPage(initial: material),
                  ),
                );
              },
              child: const Text('编辑原料'),
            ),
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () async {
                Navigator.of(popupContext).pop();
                try {
                  await controller.deleteMaterial(material.id);
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                } on StateError catch (error) {
                  if (context.mounted) {
                    await showAppDialog(
                      context,
                      title: '无法删除',
                      message: error.message,
                    );
                  }
                }
              },
              child: const Text('删除原料'),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.of(popupContext).pop(),
            child: const Text('取消'),
          ),
        );
      },
    );
  }
}

class StockEntryPage extends StatelessWidget {
  const StockEntryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text('入库'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(28, 28),
          onPressed: () => Navigator.of(context).push(
            CupertinoPageRoute<void>(
              builder: (_) => const StockEntryFormPage(),
            ),
          ),
          child: const Icon(CupertinoIcons.add_circled),
        ),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const SectionTitle(title: '快速入库', subtitle: '每次采购后记一笔，库存会自动更新'),
            const SizedBox(height: 12),
            const HeaderStrip(
              title: '采购后 20 秒内记完',
              subtitle: '填数量、单价、到货时间和到期日即可，批次会自动生成。',
              accent: AppColors.matchaSoft,
              textColor: AppColors.matchaDeep,
            ),
            const SizedBox(height: 20),
            const SectionTitle(title: '最近入库', subtitle: '按时间倒序查看最近批次'),
            const SizedBox(height: 12),
            if (controller.stockEntries.isEmpty)
              const EmptyPanel(message: '还没有入库记录。')
            else
              Panel(
                child: Column(
                  children: List.generate(
                    controller.stockEntries.take(8).length * 2 - 1,
                    (index) {
                      if (index.isOdd) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 18),
                          child: DividerLine(),
                        );
                      }
                      final entry = controller.stockEntries
                          .take(8)
                          .toList()[index ~/ 2];
                      final material = controller.materialById(
                        entry.materialId,
                      );
                      return RecordRow(
                        title: material.name,
                        detail:
                            '${formatQuantity(entry.quantity, material.unit)} · ${entry.supplier}',
                        trailing: formatDateTime(entry.receivedAt),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class WastePage extends StatelessWidget {
  const WastePage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final todayWaste = controller.wasteTotalFor(TimeRange.day);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text('损耗'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(28, 28),
          onPressed: () => Navigator.of(context).push(
            CupertinoPageRoute<void>(builder: (_) => const WasteFormPage()),
          ),
          child: const Icon(CupertinoIcons.add_circled),
        ),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            HeaderStrip(
              title: '今日损耗 ${formatMoney(todayWaste)}',
              subtitle: '记录后会自动扣减库存，并进入统计页的损耗分析。',
              accent: AppColors.alertSoft,
              textColor: AppColors.alert,
            ),
            const SizedBox(height: 20),
            const SectionTitle(title: '最近记录', subtitle: '按关店核对顺序展示今日与近期损耗'),
            const SizedBox(height: 12),
            if (controller.wasteEntries.isEmpty)
              const EmptyPanel(message: '还没有损耗记录。')
            else
              WasteRecordList(
                entries: controller.wasteEntries.take(10).toList(),
              ),
          ],
        ),
      ),
    );
  }
}

class RestockPage extends StatelessWidget {
  const RestockPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final todayTasks = controller.restockTasks;
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('补货')),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            HeaderStrip(
              title:
                  '今日建议补货 ${todayTasks.where((item) => !item.done).length} 项',
              subtitle: '清单按安全库存和最近 7 天损耗生成，勾选表示已处理采购提醒。',
              accent: AppColors.matchaSoft,
              textColor: AppColors.matchaDeep,
            ),
            const SizedBox(height: 20),
            const SectionTitle(title: '系统建议', subtitle: '采购动作完成后，再去入库页登记真实到货'),
            const SizedBox(height: 12),
            if (todayTasks.isEmpty)
              const EmptyPanel(message: '当前没有需要补货的原料。')
            else
              Panel(
                child: Column(
                  children: List.generate(todayTasks.length * 2 - 1, (index) {
                    if (index.isOdd) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 18),
                        child: DividerLine(),
                      );
                    }
                    final task = todayTasks[index ~/ 2];
                    final material = controller.materialById(task.materialId);
                    final current = controller.inventoryFor(material.id);
                    return RestockRow(
                      title: material.name,
                      detail:
                          '当前 ${formatQuantity(current, material.unit)} · 建议补 ${formatQuantity(task.suggestedQuantity, material.unit)}',
                      supplier: material.defaultSupplier,
                      checked: task.done,
                      onChanged: (value) =>
                          controller.toggleRestockTask(material.id, value),
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key});

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  TimeRange selectedRange = TimeRange.week;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final snapshot = controller.analyticsFor(selectedRange);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('统计')),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            CupertinoSlidingSegmentedControl<TimeRange>(
              backgroundColor: AppColors.surface,
              thumbColor: AppColors.canvas,
              groupValue: selectedRange,
              children: const {
                TimeRange.day: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text('今日'),
                ),
                TimeRange.week: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text('本周'),
                ),
                TimeRange.month: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text('本月'),
                ),
              },
              onValueChanged: (value) {
                if (value != null) {
                  setState(() => selectedRange = value);
                }
              },
            ),
            const SizedBox(height: 20),
            SummaryHero(snapshot: snapshot),
            const SizedBox(height: 24),
            const SectionTitle(title: '损耗趋势', subtitle: '把时间变化先看清，再决定该补还是该控'),
            const SizedBox(height: 12),
            TrendPanel(points: snapshot.trend),
            const SizedBox(height: 24),
            const SectionTitle(title: '浪费最多的原料', subtitle: '先找出最该处理的少数原料'),
            const SizedBox(height: 12),
            RankingPanel(entries: snapshot.topMaterials),
            const SizedBox(height: 24),
            const SectionTitle(title: '损耗原因', subtitle: '损耗原因标准化后，复盘才有意义'),
            const SizedBox(height: 12),
            ReasonPanel(entries: snapshot.reasons),
          ],
        ),
      ),
    );
  }
}

class MaterialEditorPage extends StatefulWidget {
  const MaterialEditorPage({super.key, this.initial});

  final InventoryMaterial? initial;

  @override
  State<MaterialEditorPage> createState() => _MaterialEditorPageState();
}

class _MaterialEditorPageState extends State<MaterialEditorPage> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.initial?.name ?? '',
  );
  late final TextEditingController _safetyController = TextEditingController(
    text:
        widget.initial?.safetyStock.toStringAsFixed(
          widget.initial!.safetyStock % 1 == 0 ? 0 : 1,
        ) ??
        '0',
  );
  late final TextEditingController _shelfLifeController = TextEditingController(
    text: widget.initial?.shelfLifeDays.toString() ?? '7',
  );
  late final TextEditingController _supplierController = TextEditingController(
    text: widget.initial?.defaultSupplier ?? '',
  );
  late final TextEditingController _noteController = TextEditingController(
    text: widget.initial?.note ?? '',
  );
  late String _category = widget.initial?.category ?? materialCategories.first;
  late String _unit = widget.initial?.unit ?? materialUnits[3];
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _safetyController.dispose();
    _shelfLifeController.dispose();
    _supplierController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.initial != null;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(isEdit ? '编辑原料' : '新增原料'),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const SectionTitle(
              title: '原料档案',
              subtitle: '首版保留最关键字段，保证录入速度和计算准确度',
            ),
            const SizedBox(height: 12),
            Panel(
              child: Column(
                children: [
                  TextInputRow(
                    label: '名称',
                    controller: _nameController,
                    placeholder: '例如 燕麦奶',
                  ),
                  const DividerLine(),
                  ChoiceRow(
                    label: '分类',
                    value: _category,
                    onTap: () async {
                      final result = await showChoicePicker<String>(
                        context,
                        title: '选择分类',
                        values: materialCategories,
                        currentValue: _category,
                      );
                      if (result != null) {
                        setState(() => _category = result);
                      }
                    },
                  ),
                  const DividerLine(),
                  ChoiceRow(
                    label: '单位',
                    value: _unit,
                    onTap: () async {
                      final result = await showChoicePicker<String>(
                        context,
                        title: '选择单位',
                        values: materialUnits,
                        currentValue: _unit,
                      );
                      if (result != null) {
                        setState(() => _unit = result);
                      }
                    },
                  ),
                  const DividerLine(),
                  TextInputRow(
                    label: '安全库存',
                    controller: _safetyController,
                    placeholder: '例如 5',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  const DividerLine(),
                  TextInputRow(
                    label: '保质期天数',
                    controller: _shelfLifeController,
                    placeholder: '例如 14',
                    keyboardType: TextInputType.number,
                  ),
                  const DividerLine(),
                  TextInputRow(
                    label: '常用供应商',
                    controller: _supplierController,
                    placeholder: '例如 晨风乳业',
                  ),
                  const DividerLine(),
                  TextInputRow(
                    label: '备注',
                    controller: _noteController,
                    placeholder: '可选',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            CupertinoButton.filled(
              borderRadius: BorderRadius.circular(18),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '保存中...' : (isEdit ? '保存修改' : '创建原料')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final controller = AppScope.of(context);
    final name = _nameController.text.trim();
    final safety = double.tryParse(_safetyController.text.trim());
    final shelfLife = int.tryParse(_shelfLifeController.text.trim());
    if (name.isEmpty ||
        safety == null ||
        safety < 0 ||
        shelfLife == null ||
        shelfLife <= 0) {
      await showAppDialog(
        context,
        title: '信息不完整',
        message: '请填写正确的名称、安全库存和保质期天数。',
      );
      return;
    }

    setState(() => _saving = true);
    if (widget.initial == null) {
      await controller.addMaterial(
        name: name,
        category: _category,
        unit: _unit,
        safetyStock: safety,
        shelfLifeDays: shelfLife,
        supplier: _supplierController.text.trim(),
        note: _noteController.text.trim(),
      );
    } else {
      await controller.updateMaterial(
        widget.initial!,
        name: name,
        category: _category,
        unit: _unit,
        safetyStock: safety,
        shelfLifeDays: shelfLife,
        supplier: _supplierController.text.trim(),
        note: _noteController.text.trim(),
      );
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}

class StockEntryFormPage extends StatefulWidget {
  const StockEntryFormPage({super.key, this.preselectedMaterialId});

  final String? preselectedMaterialId;

  @override
  State<StockEntryFormPage> createState() => _StockEntryFormPageState();
}

class _StockEntryFormPageState extends State<StockEntryFormPage> {
  String? _materialId;
  final _quantityController = TextEditingController();
  final _costController = TextEditingController();
  final _supplierController = TextEditingController();
  final _noteController = TextEditingController();
  late DateTime _receivedAt = DateTime.now();
  late DateTime _expiryDate = DateTime.now().add(const Duration(days: 7));
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppScope.of(context);
    final initialId =
        widget.preselectedMaterialId ?? controller.materials.firstOrNull?.id;
    if (_materialId == null && initialId != null) {
      _materialId = initialId;
      final material = controller.materialById(initialId);
      _supplierController.text = material.defaultSupplier;
      _expiryDate = _receivedAt.add(Duration(days: material.shelfLifeDays));
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _costController.dispose();
    _supplierController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final material = _materialId == null
        ? null
        : controller.materialById(_materialId!);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('登记入库')),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const SectionTitle(title: '入库信息', subtitle: '保存后会自动生成新批次并增加当前库存'),
            const SizedBox(height: 12),
            Panel(
              child: Column(
                children: [
                  ChoiceRow(
                    label: '原料',
                    value: material?.name ?? '请选择',
                    onTap: () async {
                      final values = controller.materials;
                      if (values.isEmpty) {
                        await showAppDialog(
                          context,
                          title: '没有原料',
                          message: '请先去原料页创建档案。',
                        );
                        return;
                      }
                      final result = await showChoicePicker<InventoryMaterial>(
                        context,
                        title: '选择原料',
                        values: values,
                        currentValue: material,
                        labelBuilder: (item) => item.name,
                      );
                      if (result != null) {
                        setState(() {
                          _materialId = result.id;
                          _supplierController.text = result.defaultSupplier;
                          _expiryDate = _receivedAt.add(
                            Duration(days: result.shelfLifeDays),
                          );
                        });
                      }
                    },
                  ),
                  const DividerLine(),
                  TextInputRow(
                    label: '数量',
                    controller: _quantityController,
                    placeholder: material == null ? '' : '例如 6',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  const DividerLine(),
                  TextInputRow(
                    label: '单价',
                    controller: _costController,
                    placeholder: '例如 18',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  const DividerLine(),
                  ChoiceRow(
                    label: '到货时间',
                    value: formatDateTime(_receivedAt),
                    onTap: () => _pickDate(isExpiry: false),
                  ),
                  const DividerLine(),
                  ChoiceRow(
                    label: '预计到期',
                    value: formatMonthDay(_expiryDate),
                    onTap: () => _pickDate(isExpiry: true),
                  ),
                  const DividerLine(),
                  TextInputRow(
                    label: '供应商',
                    controller: _supplierController,
                    placeholder: '例如 晨风乳业',
                  ),
                  const DividerLine(),
                  TextInputRow(
                    label: '备注',
                    controller: _noteController,
                    placeholder: '可选',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            CupertinoButton.filled(
              borderRadius: BorderRadius.circular(18),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '保存中...' : '保存入库记录'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate({required bool isExpiry}) async {
    final picked = await showDatePickerSheet(
      context,
      initial: isExpiry ? _expiryDate : _receivedAt,
      mode: isExpiry
          ? CupertinoDatePickerMode.date
          : CupertinoDatePickerMode.dateAndTime,
      minimumDate: isExpiry
          ? _receivedAt
          : DateTime.now().subtract(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        if (isExpiry) {
          _expiryDate = picked;
        } else {
          _receivedAt = picked;
        }
      });
    }
  }

  Future<void> _save() async {
    final controller = AppScope.of(context);
    final materialId = _materialId;
    final quantity = double.tryParse(_quantityController.text.trim());
    final unitCost = double.tryParse(_costController.text.trim());
    if (materialId == null ||
        quantity == null ||
        quantity <= 0 ||
        unitCost == null ||
        unitCost < 0) {
      await showAppDialog(context, title: '信息不完整', message: '请完成原料、数量和单价填写。');
      return;
    }

    setState(() => _saving = true);
    await controller.addStockEntry(
      materialId: materialId,
      quantity: quantity,
      unitCost: unitCost,
      receivedAt: _receivedAt,
      expiryDate: _expiryDate,
      supplier: _supplierController.text.trim(),
      note: _noteController.text.trim(),
    );
    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}

class WasteFormPage extends StatefulWidget {
  const WasteFormPage({super.key, this.preselectedMaterialId});

  final String? preselectedMaterialId;

  @override
  State<WasteFormPage> createState() => _WasteFormPageState();
}

class _WasteFormPageState extends State<WasteFormPage> {
  String? _materialId;
  String _reason = wasteReasons.first;
  final _quantityController = TextEditingController();
  final _noteController = TextEditingController();
  late DateTime _happenedAt = DateTime.now();
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppScope.of(context);
    _materialId ??=
        widget.preselectedMaterialId ?? controller.materials.firstOrNull?.id;
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final material = _materialId == null
        ? null
        : controller.materialById(_materialId!);
    final currentStock = material == null
        ? 0.0
        : controller.inventoryFor(material.id);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('登记损耗')),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            HeaderStrip(
              title: material == null
                  ? '先选择原料'
                  : '当前库存 ${formatQuantity(currentStock, material.unit)}',
              subtitle: '保存后会自动扣减库存，并按批次成本估算损耗金额。',
              accent: AppColors.alertSoft,
              textColor: AppColors.alert,
            ),
            const SizedBox(height: 20),
            Panel(
              child: Column(
                children: [
                  ChoiceRow(
                    label: '原料',
                    value: material?.name ?? '请选择',
                    onTap: () async {
                      final result = await showChoicePicker<InventoryMaterial>(
                        context,
                        title: '选择原料',
                        values: controller.materials,
                        currentValue: material,
                        labelBuilder: (item) => item.name,
                      );
                      if (result != null) {
                        setState(() => _materialId = result.id);
                      }
                    },
                  ),
                  const DividerLine(),
                  TextInputRow(
                    label: '数量',
                    controller: _quantityController,
                    placeholder: material == null ? '' : '例如 0.5',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  const DividerLine(),
                  ChoiceRow(
                    label: '原因',
                    value: _reason,
                    onTap: () async {
                      final result = await showChoicePicker<String>(
                        context,
                        title: '选择原因',
                        values: wasteReasons,
                        currentValue: _reason,
                      );
                      if (result != null) {
                        setState(() => _reason = result);
                      }
                    },
                  ),
                  const DividerLine(),
                  ChoiceRow(
                    label: '发生时间',
                    value: formatDateTime(_happenedAt),
                    onTap: _pickDate,
                  ),
                  const DividerLine(),
                  TextInputRow(
                    label: '备注',
                    controller: _noteController,
                    placeholder: '可选',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            CupertinoButton.filled(
              borderRadius: BorderRadius.circular(18),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '保存中...' : '登记本次损耗'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePickerSheet(
      context,
      initial: _happenedAt,
      mode: CupertinoDatePickerMode.dateAndTime,
      minimumDate: DateTime.now().subtract(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _happenedAt = picked);
    }
  }

  Future<void> _save() async {
    final controller = AppScope.of(context);
    final materialId = _materialId;
    final quantity = double.tryParse(_quantityController.text.trim());
    if (materialId == null || quantity == null || quantity <= 0) {
      await showAppDialog(context, title: '信息不完整', message: '请完成原料和数量填写。');
      return;
    }

    setState(() => _saving = true);
    try {
      await controller.addWasteEntry(
        materialId: materialId,
        quantity: quantity,
        reason: _reason,
        happenedAt: _happenedAt,
        note: _noteController.text.trim(),
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on StateError catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        await showAppDialog(context, title: '保存失败', message: error.message);
      }
    }
  }
}

class DashboardHero extends StatelessWidget {
  const DashboardHero({super.key, required this.snapshot});

  final DashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.espresso, Color(0xFF5B4336)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  padding: const EdgeInsets.all(10),
                  child: SvgPicture.asset('assets/icon.svg'),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '备料簿',
                        style: TextStyle(
                          color: CupertinoColors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '今天是 ${formatMonthDay(DateTime.now())} · 门店离线账本',
                        style: const TextStyle(
                          color: Color(0xCCFFFFFF),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const Text(
              '今天缺什么，一眼看清。',
              style: TextStyle(
                color: CupertinoColors.white,
                fontSize: 28,
                height: 1.15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              '首页聚焦低库存、临期和损耗，把门店老板最需要的结论放在第一屏。',
              style: TextStyle(
                color: Color(0xD9FFFFFF),
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: HeroMetric(
                    value: '${snapshot.restockCount}',
                    label: '待补货',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: HeroMetric(
                    value: '${snapshot.expiringCount}',
                    label: '临期',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: HeroMetric(
                    value: formatMoney(snapshot.todayWaste),
                    label: '今日损耗',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class DetailHero extends StatelessWidget {
  const DetailHero({
    super.key,
    required this.material,
    required this.currentStock,
  });

  final InventoryMaterial material;
  final double currentStock;

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        material.name,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${material.category} · ${material.defaultSupplier.isEmpty ? '未设置供应商' : material.defaultSupplier}',
                        style: const TextStyle(
                          color: AppColors.subtleText,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: AppScope.of(context).healthFor(material.id).label,
                  color: AppScope.of(context).healthFor(material.id).color,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TinyMetric(
                    title: '当前库存',
                    value: formatQuantity(currentStock, material.unit),
                    detail:
                        '安全库存 ${formatQuantity(material.safetyStock, material.unit)}',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TinyMetric(
                    title: '保质期',
                    value: '${material.shelfLifeDays} 天',
                    detail: material.note.isEmpty ? '暂无备注' : material.note,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SummaryPanel extends StatelessWidget {
  const SummaryPanel({super.key, required this.snapshot});

  final DashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            TwoColumnMetric(
              leftTitle: '低库存原料',
              leftValue: '${snapshot.lowStockCount} 项',
              leftDetail: '今天需要先处理缺货和断货风险',
              rightTitle: '本周损耗',
              rightValue: formatMoney(snapshot.weekWaste),
              rightDetail: '所有损耗都会自动进入统计',
            ),
            const SizedBox(height: 14),
            const DividerLine(),
            const SizedBox(height: 14),
            TwoColumnMetric(
              leftTitle: '临期批次数',
              leftValue: '${snapshot.expiringCount} 个',
              leftDetail: '建议优先出清这些批次',
              rightTitle: '待补货清单',
              rightValue: '${snapshot.restockCount} 项',
              rightDetail: '补货清单每天自动刷新',
            ),
          ],
        ),
      ),
    );
  }
}

class SummaryHero extends StatelessWidget {
  const SummaryHero({super.key, required this.snapshot});

  final AnalyticsSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              snapshot.headline,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              snapshot.summary,
              style: const TextStyle(
                color: AppColors.subtleText,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: TinyMetric(
                    title: '损耗金额',
                    value: formatMoney(snapshot.wasteAmount),
                    detail: '上周期 ${formatMoney(snapshot.previousWasteAmount)}',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TinyMetric(
                    title: '低库存数量',
                    value: '${snapshot.lowStockCount} 项',
                    detail: '建议先补奶基底和烘焙原料',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class TrendPanel extends StatelessWidget {
  const TrendPanel({super.key, required this.points});

  final List<double> points;

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: SizedBox(
        height: 220,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '损耗金额走势',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: CustomPaint(
                  painter: TrendPainter(points),
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RankingPanel extends StatelessWidget {
  const RankingPanel({super.key, required this.entries});

  final List<RankingEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const EmptyPanel(message: '当前周期还没有损耗数据。');
    }

    final maxValue = entries.map((item) => item.value).reduce(math.max);
    return Panel(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: entries.map((item) {
            final ratio = maxValue == 0 ? 0.0 : item.value / maxValue;
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.label,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        formatMoney(item.value),
                        style: const TextStyle(
                          color: AppColors.subtleText,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 10,
                      backgroundColor: AppColors.matchaSoft,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _paletteForIndex(entries.indexOf(item)),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class ReasonPanel extends StatelessWidget {
  const ReasonPanel({super.key, required this.entries});

  final List<RankingEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const EmptyPanel(message: '当前周期还没有损耗原因数据。');
    }

    final total = entries.fold<double>(0, (sum, item) => sum + item.value);
    return Panel(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: entries.map((item) {
            final ratio = total == 0 ? 0.0 : item.value / total;
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _paletteForIndex(entries.indexOf(item)),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.label,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  Text(
                    '${(ratio * 100).round()}%',
                    style: const TextStyle(
                      color: AppColors.subtleText,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class ActivityFeed extends StatelessWidget {
  const ActivityFeed({super.key, required this.items});

  final List<ActivityItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const EmptyPanel(message: '还没有记录。');
    }
    return Panel(
      child: Column(
        children: List.generate(items.length * 2 - 1, (index) {
          if (index.isOdd) {
            return const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: DividerLine(),
            );
          }
          final item = items[index ~/ 2];
          return ActivityRow(item: item);
        }),
      ),
    );
  }
}

class WasteRecordList extends StatelessWidget {
  const WasteRecordList({super.key, required this.entries});

  final List<WasteEntry> entries;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    return Panel(
      child: Column(
        children: List.generate(entries.length * 2 - 1, (index) {
          if (index.isOdd) {
            return const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: DividerLine(),
            );
          }
          final item = entries[index ~/ 2];
          final material = controller.materialById(item.materialId);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _colorForReason(item.reason).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _iconForReason(item.reason),
                    color: _colorForReason(item.reason),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${material.name} ${formatQuantity(item.quantity, material.unit)}',
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${formatMoney(item.estimatedCost)} · ${item.note.isEmpty ? '无备注' : item.note}',
                        style: const TextStyle(
                          color: AppColors.subtleText,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      item.reason,
                      style: TextStyle(
                        color: _colorForReason(item.reason),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatDateTime(item.happenedAt),
                      style: const TextStyle(
                        color: AppColors.subtleText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class ActivityRow extends StatelessWidget {
  const ActivityRow({super.key, required this.item});

  final ActivityItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: item.kind.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(item.kind.icon, color: item.kind.color, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.detail,
                  style: const TextStyle(
                    color: AppColors.subtleText,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Text(
            formatDateTime(item.timestamp),
            style: const TextStyle(color: AppColors.subtleText, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class PriorityStrip extends StatelessWidget {
  const PriorityStrip({super.key, required this.item});

  final UrgentItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 44,
            decoration: BoxDecoration(
              color: item.level == UrgentLevel.alert
                  ? AppColors.alert
                  : AppColors.amber,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.detail,
                  style: const TextStyle(
                    color: AppColors.subtleText,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          StatusPill(
            label: item.tag,
            color: item.level == UrgentLevel.alert
                ? AppColors.alert
                : AppColors.amber,
          ),
        ],
      ),
    );
  }
}

class HeaderStrip extends StatelessWidget {
  const HeaderStrip({
    super.key,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.textColor,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              color: textColor.withValues(alpha: 0.86),
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: child,
    );
  }
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Text(
          message,
          style: const TextStyle(color: AppColors.subtleText, fontSize: 14),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.subtleText,
            fontSize: 13,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class HeroMetric extends StatelessWidget {
  const HeroMetric({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: CupertinoColors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: CupertinoColors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class TwoColumnMetric extends StatelessWidget {
  const TwoColumnMetric({
    super.key,
    required this.leftTitle,
    required this.leftValue,
    required this.leftDetail,
    required this.rightTitle,
    required this.rightValue,
    required this.rightDetail,
  });

  final String leftTitle;
  final String leftValue;
  final String leftDetail;
  final String rightTitle;
  final String rightValue;
  final String rightDetail;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TinyMetric(
            title: leftTitle,
            value: leftValue,
            detail: leftDetail,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: TinyMetric(
            title: rightTitle,
            value: rightValue,
            detail: rightDetail,
          ),
        ),
      ],
    );
  }
}

class TinyMetric extends StatelessWidget {
  const TinyMetric({
    super.key,
    required this.title,
    required this.value,
    required this.detail,
  });

  final String title;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(color: AppColors.subtleText, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          detail,
          style: const TextStyle(
            color: AppColors.subtleText,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class FilterChipPill extends StatelessWidget {
  const FilterChipPill({super.key, required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: active ? AppColors.matchaDeep : AppColors.surface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: active ? CupertinoColors.white : AppColors.ink,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class DividerLine extends StatelessWidget {
  const DividerLine({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 1,
      child: ColoredBox(color: AppColors.hairline),
    );
  }
}

class BatchRow extends StatelessWidget {
  const BatchRow({
    super.key,
    required this.title,
    required this.detail,
    required this.trailing,
  });

  final String title;
  final String detail;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: const TextStyle(
                    color: AppColors.subtleText,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Text(
            trailing,
            style: const TextStyle(
              color: AppColors.alert,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class RecordRow extends StatelessWidget {
  const RecordRow({
    super.key,
    required this.title,
    required this.detail,
    required this.trailing,
  });

  final String title;
  final String detail;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: const TextStyle(
                    color: AppColors.subtleText,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Text(
            trailing,
            style: const TextStyle(color: AppColors.subtleText, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class RestockRow extends StatelessWidget {
  const RestockRow({
    super.key,
    required this.title,
    required this.detail,
    required this.supplier,
    required this.checked,
    required this.onChanged,
  });

  final String title;
  final String detail;
  final String supplier;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: const TextStyle(
                    color: AppColors.subtleText,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  supplier,
                  style: const TextStyle(
                    color: AppColors.subtleText,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          CupertinoSwitch(
            activeTrackColor: AppColors.matcha,
            value: checked,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class TextInputRow extends StatelessWidget {
  const TextInputRow({
    super.key,
    required this.label,
    required this.controller,
    required this.placeholder,
    this.keyboardType,
  });

  final String label;
  final TextEditingController controller;
  final String placeholder;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          CupertinoTextField(
            controller: controller,
            placeholder: placeholder,
            keyboardType: keyboardType,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ],
      ),
    );
  }
}

class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: AppColors.subtleText,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              CupertinoIcons.chevron_forward,
              size: 16,
              color: AppColors.subtleText,
            ),
          ],
        ),
      ),
    );
  }
}

class TrendPainter extends CustomPainter {
  TrendPainter(this.points);

  final List<double> points;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppColors.hairline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final linePaint = Paint()
      ..color = AppColors.matchaDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final fillPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0x557CB342), Color(0x007CB342)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Offset.zero & size);

    for (var i = 0; i < 4; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final safePoints = points.isEmpty ? [0.0, 0.0] : points;
    final maxValue = safePoints.reduce(math.max);
    final minValue = safePoints.reduce(math.min);
    final span = math.max(1, maxValue - minValue);
    final path = Path();
    final fillPath = Path();

    for (var i = 0; i < safePoints.length; i++) {
      final x = size.width * i / math.max(1, safePoints.length - 1);
      final normalized = (safePoints[i] - minValue) / span;
      final y = size.height - normalized * (size.height - 16) - 8;
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
      canvas.drawCircle(
        Offset(x, y),
        4.5,
        Paint()..color = AppColors.matchaDeep,
      );
      canvas.drawCircle(
        Offset(x, y),
        2,
        Paint()..color = CupertinoColors.white,
      );
    }

    fillPath
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant TrendPainter oldDelegate) {
    return oldDelegate.points != points;
  }
}

extension on MaterialHealth {
  String get label {
    switch (this) {
      case MaterialHealth.critical:
        return '缺货';
      case MaterialHealth.lowStock:
        return '低库存';
      case MaterialHealth.expiringSoon:
        return '临期';
      case MaterialHealth.healthy:
        return '健康';
    }
  }

  Color get color {
    switch (this) {
      case MaterialHealth.critical:
      case MaterialHealth.lowStock:
        return AppColors.alert;
      case MaterialHealth.expiringSoon:
        return AppColors.amber;
      case MaterialHealth.healthy:
        return AppColors.matchaDeep;
    }
  }
}

extension on ActivityKind {
  IconData get icon {
    switch (this) {
      case ActivityKind.stock:
        return CupertinoIcons.tray_arrow_down_fill;
      case ActivityKind.waste:
        return CupertinoIcons.exclamationmark_triangle_fill;
      case ActivityKind.restock:
        return CupertinoIcons.doc_text_fill;
    }
  }

  Color get color {
    switch (this) {
      case ActivityKind.stock:
        return AppColors.matchaDeep;
      case ActivityKind.waste:
        return AppColors.alert;
      case ActivityKind.restock:
        return AppColors.amber;
    }
  }
}

Future<T?> showChoicePicker<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required T? currentValue,
  String Function(T value)? labelBuilder,
}) async {
  if (values.isEmpty) {
    return null;
  }

  var selectedIndex = currentValue == null ? 0 : values.indexOf(currentValue);
  if (selectedIndex < 0) {
    selectedIndex = 0;
  }
  var pendingIndex = selectedIndex;

  return showCupertinoModalPopup<T>(
    context: context,
    builder: (popupContext) {
      return Container(
        height: 300,
        color: CupertinoColors.systemBackground.resolveFrom(context),
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    onPressed: () => Navigator.of(popupContext).pop(),
                    child: const Text('取消'),
                  ),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    onPressed: () =>
                        Navigator.of(popupContext).pop(values[pendingIndex]),
                    child: const Text('确定'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: CupertinoPicker(
                scrollController: FixedExtentScrollController(
                  initialItem: selectedIndex,
                ),
                itemExtent: 40,
                onSelectedItemChanged: (index) => pendingIndex = index,
                children: values
                    .map(
                      (value) => Center(
                        child: Text(labelBuilder?.call(value) ?? '$value'),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      );
    },
  );
}

Future<DateTime?> showDatePickerSheet(
  BuildContext context, {
  required DateTime initial,
  required CupertinoDatePickerMode mode,
  DateTime? minimumDate,
}) async {
  var selected = initial;
  return showCupertinoModalPopup<DateTime>(
    context: context,
    builder: (popupContext) {
      return Container(
        height: 320,
        color: CupertinoColors.systemBackground.resolveFrom(context),
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    onPressed: () => Navigator.of(popupContext).pop(),
                    child: const Text('取消'),
                  ),
                  const Expanded(
                    child: Text(
                      '选择时间',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    onPressed: () => Navigator.of(popupContext).pop(selected),
                    child: const Text('确定'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: CupertinoDatePicker(
                mode: mode,
                initialDateTime: initial,
                minimumDate: minimumDate,
                use24hFormat: true,
                onDateTimeChanged: (value) => selected = value,
              ),
            ),
          ],
        ),
      );
    },
  );
}

Future<void> showAppDialog(
  BuildContext context, {
  required String title,
  required String message,
}) {
  return showCupertinoDialog<void>(
    context: context,
    builder: (dialogContext) {
      return CupertinoAlertDialog(
        title: Text(title),
        content: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(message),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('知道了'),
          ),
        ],
      );
    },
  );
}

Future<void> _confirmResetDemo(BuildContext context) async {
  final controller = AppScope.of(context);
  await showCupertinoDialog<void>(
    context: context,
    builder: (dialogContext) {
      return CupertinoAlertDialog(
        title: const Text('重置演示数据'),
        content: const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('这会清空本机当前记录并恢复演示门店数据。'),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await controller.resetToDemo();
            },
            child: const Text('确认重置'),
          ),
        ],
      );
    },
  );
}

Color _paletteForIndex(int index) {
  const palette = [
    AppColors.alert,
    AppColors.amber,
    AppColors.matchaDeep,
    AppColors.espresso,
  ];
  return palette[index % palette.length];
}

Color _colorForReason(String reason) {
  switch (reason) {
    case '过期':
      return AppColors.amber;
    case '试做':
      return AppColors.alert;
    case '员工失误':
      return AppColors.espresso;
    default:
      return AppColors.matchaDeep;
  }
}

IconData _iconForReason(String reason) {
  switch (reason) {
    case '过期':
      return CupertinoIcons.clock_fill;
    case '试做':
      return CupertinoIcons.drop_fill;
    case '员工失误':
      return CupertinoIcons.exclamationmark_triangle_fill;
    default:
      return CupertinoIcons.square_list_fill;
  }
}

class AppColors {
  static const canvas = Color(0xFFF7F1E3);
  static const surface = Color(0xFFFEFBF6);
  static const espresso = Color(0xFF3B2A21);
  static const ink = Color(0xFF2E241F);
  static const subtleText = Color(0xFF7F756D);
  static const hairline = Color(0xFFE8DECF);
  static const matcha = Color(0xFF7CB342);
  static const matchaDeep = Color(0xFF567F2B);
  static const matchaSoft = Color(0xFFE8F4DA);
  static const amber = Color(0xFFD9913B);
  static const alert = Color(0xFFC35B31);
  static const alertSoft = Color(0xFFF8E4D8);
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
