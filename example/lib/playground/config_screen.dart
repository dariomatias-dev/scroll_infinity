/// @docImport 'package:scroll_infinity/scroll_infinity.dart';
library;

import 'dart:async';

import 'package:example/playground/display_screen.dart';
import 'package:example/playground/example_config.dart';
import 'package:example/playground/widgets/config_row.dart';
import 'package:example/playground/widgets/field_title.dart';
import 'package:example/playground/widgets/quantity_selector.dart';
import 'package:example/playground/widgets/threshold_selector.dart';
import 'package:flutter/material.dart';

/// Screen for configuring the [ScrollInfinity] example before viewing it.
class ConfigScreen extends StatefulWidget {
  /// Creates a [ConfigScreen].
  const ConfigScreen({super.key});

  @override
  State<ConfigScreen> createState() => _ConfigScreenState();
}

class _ConfigScreenState extends State<ConfigScreen> {
  // Notifiers for numeric values.
  final _maxItemsNotifier = ValueNotifier<int>(10);
  final _initialPageIndexNotifier = ValueNotifier<int>(0);
  final _intervalNotifier = ValueNotifier<int>(2);
  final _maxRetriesNotifier = ValueNotifier<int>(3);
  final _thresholdNotifier = ValueNotifier<double>(200);

  // Selection state.
  Axis _scrollDirection = Axis.vertical;
  bool _enableHeader = false;
  bool _enableSeparators = false;
  bool _reverse = false;
  bool _scrollbars = true;
  bool _enablePullToRefresh = false;
  bool _enableFixedExtent = false;
  bool _enableBouncingPhysics = false;
  bool _enableInitialItems = false;
  bool _enableEmptyList = false;
  bool _automaticLoading = true;
  bool _enableInterval = false;
  bool _useRealItemIndex = true;
  bool _simulateErrors = true;
  bool _enableRetry = true;
  bool _enableRetryLimit = false;
  bool _enableCustomBuilders = false;

  bool get _isVertical => _scrollDirection == Axis.vertical;

  @override
  void dispose() {
    _maxItemsNotifier.dispose();
    _initialPageIndexNotifier.dispose();
    _intervalNotifier.dispose();
    _maxRetriesNotifier.dispose();
    _thresholdNotifier.dispose();

    super.dispose();
  }

  void _navigateToExample() {
    final config = ExampleConfig(
      scrollDirection: _scrollDirection,
      maxItems: _maxItemsNotifier.value,
      initialPageIndex: _initialPageIndexNotifier.value,
      interval: _intervalNotifier.value,
      maxRetries: _maxRetriesNotifier.value,
      loadMoreThreshold: _thresholdNotifier.value,
      enableHeader: _enableHeader,
      enableSeparators: _enableSeparators,
      reverse: _reverse,
      scrollbars: _scrollbars,
      // RefreshIndicator only responds to vertical drags.
      enablePullToRefresh: _isVertical && _enablePullToRefresh,
      enableInterval: _enableInterval,
      useRealItemIndex: _useRealItemIndex,
      // Separators do not share the extent of the items.
      enableFixedExtent: _enableFixedExtent && !_enableSeparators,
      enableBouncingPhysics: _enableBouncingPhysics,
      enableInitialItems: _enableInitialItems,
      enableEmptyList: _enableEmptyList,
      automaticLoading: _automaticLoading,
      simulateErrors: _simulateErrors,
      enableRetry: _enableRetry,
      enableRetryLimit: _enableRetryLimit,
      enableCustomBuilders: _enableCustomBuilders,
    );

    unawaited(
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (context) => DisplayScreen(config: config),
        ),
      ),
    );
  }

  SwitchListTile _buildSwitch({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
    String? subtitle,
    bool enabled = true,
  }) {
    return SwitchListTile(
      title: Text(title),
      subtitle: subtitle != null ? Text(subtitle) : null,
      value: value,
      onChanged: enabled
          ? (newValue) => setState(() => onChanged(newValue))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ScrollInfinity Config'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const FieldTitle(title: 'Scroll Direction'),
              const Divider(),
              RadioGroup<Axis>(
                groupValue: _scrollDirection,
                onChanged: (value) => setState(() => _scrollDirection = value!),
                child: const Column(
                  children: [
                    RadioListTile<Axis>(
                      title: Text('Vertical'),
                      value: Axis.vertical,
                    ),
                    RadioListTile<Axis>(
                      title: Text('Horizontal'),
                      value: Axis.horizontal,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const FieldTitle(title: 'Layout & Appearance'),
              const Divider(),
              _buildSwitch(
                title: 'Header',
                value: _enableHeader,
                onChanged: (value) => _enableHeader = value,
              ),
              _buildSwitch(
                title: 'Separators',
                value: _enableSeparators,
                onChanged: (value) => _enableSeparators = value,
              ),
              _buildSwitch(
                title: 'Reverse (chat-style)',
                value: _reverse,
                onChanged: (value) => _reverse = value,
              ),
              _buildSwitch(
                title: 'Show Scrollbars',
                value: _scrollbars,
                onChanged: (value) => _scrollbars = value,
              ),
              _buildSwitch(
                title: 'Pull-to-Refresh',
                subtitle: _isVertical ? null : 'Vertical lists only',
                value: _isVertical && _enablePullToRefresh,
                enabled: _isVertical,
                onChanged: (value) => _enablePullToRefresh = value,
              ),
              _buildSwitch(
                title: 'Fixed Item Extent',
                subtitle: _enableSeparators
                    ? 'Not available with separators'
                    : 'Also applies to the header and the footer',
                value: _enableFixedExtent && !_enableSeparators,
                enabled: !_enableSeparators,
                onChanged: (value) => _enableFixedExtent = value,
              ),
              _buildSwitch(
                title: 'Bouncing Physics',
                value: _enableBouncingPhysics,
                onChanged: (value) => _enableBouncingPhysics = value,
              ),
              const SizedBox(height: 24),
              const FieldTitle(title: 'Data & Pagination'),
              const Divider(),
              ConfigRow(
                label: 'Max Items Per Fetch',
                control: QuantitySelector(notifier: _maxItemsNotifier),
              ),
              ConfigRow(
                label: 'Initial Page Index',
                control: QuantitySelector(
                  notifier: _initialPageIndexNotifier,
                  min: 0,
                  max: 5,
                ),
              ),
              _buildSwitch(
                title: 'Initial Items',
                subtitle: 'Seed the list before the first fetch',
                value: _enableInitialItems,
                onChanged: (value) => _enableInitialItems = value,
              ),
              _buildSwitch(
                title: 'Empty List',
                subtitle: 'The first page comes back without items',
                value: _enableEmptyList,
                onChanged: (value) => _enableEmptyList = value,
              ),
              _buildSwitch(
                title: 'Automatic Loading',
                subtitle: 'Off shows a "Load More" button',
                value: _automaticLoading,
                onChanged: (value) => _automaticLoading = value,
              ),
              if (_automaticLoading)
                ConfigRow(
                  label: 'Load More Threshold (px)',
                  control: ThresholdSelector(notifier: _thresholdNotifier),
                ),
              _buildSwitch(
                title: 'Intervals',
                subtitle: 'Insert a placeholder every N items',
                value: _enableInterval,
                onChanged: (value) => _enableInterval = value,
              ),
              if (_enableInterval) ...[
                ConfigRow(
                  label: 'Item Interval',
                  control: QuantitySelector(notifier: _intervalNotifier),
                ),
                _buildSwitch(
                  title: 'Use Real Item Index',
                  subtitle: 'Independent indexes for items and placeholders',
                  value: _useRealItemIndex,
                  onChanged: (value) => _useRealItemIndex = value,
                ),
              ],
              const SizedBox(height: 24),
              const FieldTitle(title: 'Error Handling'),
              const Divider(),
              _buildSwitch(
                title: 'Simulate Errors',
                subtitle: 'Random failures after the first page',
                value: _simulateErrors,
                onChanged: (value) => _simulateErrors = value,
              ),
              if (_simulateErrors) ...[
                _buildSwitch(
                  title: 'Enable Retry',
                  value: _enableRetry,
                  onChanged: (value) => _enableRetry = value,
                ),
                if (_enableRetry) ...[
                  _buildSwitch(
                    title: 'Enable Retries Limit',
                    value: _enableRetryLimit,
                    onChanged: (value) => _enableRetryLimit = value,
                  ),
                  if (_enableRetryLimit)
                    ConfigRow(
                      label: 'Max Retries Count',
                      control: QuantitySelector(
                        notifier: _maxRetriesNotifier,
                        min: 1,
                        max: 5,
                      ),
                    ),
                ],
              ],
              const SizedBox(height: 24),
              const FieldTitle(title: 'Customization'),
              const Divider(),
              _buildSwitch(
                title: 'Custom Builders',
                subtitle: 'Custom loading, empty, retry and load-more widgets',
                value: _enableCustomBuilders,
                onChanged: (value) => _enableCustomBuilders = value,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                vertical: 16,
              ),
            ),
            onPressed: _navigateToExample,
            child: const Text('Show Example'),
          ),
        ),
      ),
    );
  }
}
