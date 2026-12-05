import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:wristcheck/ui/wrist_recap/animated_recap_preview_page.dart';

class DeveloperRewindConfigPage extends StatefulWidget {
  const DeveloperRewindConfigPage({
    super.key,
    this.initialInputsOverride,
  });

  final AnimatedRecapInputs? initialInputsOverride;

  static const List<String> watchIconOptions = [
    'EMPTY',
    'DIGITAL',
    'DIVER',
    'DRESS',
    'FIELD',
    'PILOT',
    'SPORTS',
    'SMART',
  ];

  static const List<String> dayOptions = [
    'MON',
    'TUE',
    'WED',
    'THU',
    'FRI',
    'SAT',
    'SUN',
  ];

  @override
  State<DeveloperRewindConfigPage> createState() =>
      _DeveloperRewindConfigPageState();
}

class _DeveloperRewindConfigPageState extends State<DeveloperRewindConfigPage> {
  late bool _enoughData;
  late bool _categoryTracked;
  late bool _useCurrentDeviceTime;

  late final TextEditingController _daysTrackedCtrl;
  late final TextEditingController _totalWearsCtrl;
  late final TextEditingController _watchesWornCtrl;
  late final TextEditingController _totalBoughtCtrl;
  late final TextEditingController _totalSoldCtrl;

  late final TextEditingController _topStyleTextCtrl;
  late final TextEditingController _topStyleCountCtrl;
  late String _topStyleIcon;

  late final TextEditingController _top1TextCtrl;
  late final TextEditingController _top1WornCtrl;
  late String _top1Icon;

  late final TextEditingController _top2TextCtrl;
  late final TextEditingController _top2WornCtrl;
  late String _top2Icon;

  late final TextEditingController _top3TextCtrl;
  late final TextEditingController _top3WornCtrl;
  late String _top3Icon;

  late final TextEditingController _springTextCtrl;
  late String _springIcon;

  late final TextEditingController _summerTextCtrl;
  late String _summerIcon;

  late final TextEditingController _autumnTextCtrl;
  late String _autumnIcon;

  late final TextEditingController _winterTextCtrl;
  late String _winterIcon;

  late final TextEditingController _timeSecCtrl;
  late final TextEditingController _timeMinCtrl;
  late final TextEditingController _timeHourCtrl;
  late final TextEditingController _timeHourDigCtrl;
  late String _timeDay;
  late final TextEditingController _timeDateCtrl;

  @override
  void initState() {
    super.initState();
    _useCurrentDeviceTime = true;

    _daysTrackedCtrl = TextEditingController();
    _totalWearsCtrl = TextEditingController();
    _watchesWornCtrl = TextEditingController();
    _totalBoughtCtrl = TextEditingController();
    _totalSoldCtrl = TextEditingController();
    _topStyleTextCtrl = TextEditingController();
    _topStyleCountCtrl = TextEditingController();
    _top1TextCtrl = TextEditingController();
    _top1WornCtrl = TextEditingController();
    _top2TextCtrl = TextEditingController();
    _top2WornCtrl = TextEditingController();
    _top3TextCtrl = TextEditingController();
    _top3WornCtrl = TextEditingController();
    _springTextCtrl = TextEditingController();
    _summerTextCtrl = TextEditingController();
    _autumnTextCtrl = TextEditingController();
    _winterTextCtrl = TextEditingController();
    _timeSecCtrl = TextEditingController();
    _timeMinCtrl = TextEditingController();
    _timeHourCtrl = TextEditingController();
    _timeHourDigCtrl = TextEditingController();
    _timeDateCtrl = TextEditingController();

    final initial = widget.initialInputsOverride ?? _tryLoadCurrentInputs() ?? _sampleInputs();
    _applyInputsToForm(initial);
  }

  AnimatedRecapInputs? _tryLoadCurrentInputs() {
    try {
      return AnimatedRecapPreviewPage.compute2026Inputs();
    } catch (_) {
      return null;
    }
  }

  AnimatedRecapInputs _sampleInputs() {
    final now = DateTime.now();
    return AnimatedRecapInputs(
      enoughData: true,
      categoryTracked: true,
      daysTracked: 210,
      totalWearsTracked: 245,
      watchesWorn: 8,
      totalBought: 2,
      totalSold: 1,
      topWatchStyle: 'Diver',
      topStyleCount: 95,
      topStyleICON: 'DIVER',
      top1Watch: 'Omega Seamaster 300M',
      top1WatchWorn: 72,
      topWatch1ICON: 'DIVER',
      top2Watch: 'Rolex Explorer',
      top2WatchWorn: 51,
      topWatch2ICON: 'FIELD',
      top3Watch: 'Casio G-Shock',
      top3WatchWorn: 34,
      topWatch3ICON: 'DIGITAL',
      springWatchTEXT: 'Rolex Explorer',
      springWatch: 'FIELD',
      summerWatchTEXT: 'Omega Seamaster 300M',
      summerWatch: 'DIVER',
      autumnWatchTEXT: 'Tudor Black Bay 58',
      autumnWatch: 'DIVER',
      winterWatchTEXT: 'Cartier Tank',
      winterWatch: 'DRESS',
      timeSec: now.second.toDouble(),
      timeMin: now.minute.toDouble(),
      timeHour: now.hour.toDouble(),
      timeHourDIG: (now.hour * 60 + now.minute).toDouble(),
      timeDay: DeveloperRewindConfigPage.dayOptions[now.weekday - 1],
      timeDate: now.day.toDouble(),
    );
  }

  AnimatedRecapInputs _emptyInputs() {
    final now = DateTime.now();
    return AnimatedRecapInputs(
      enoughData: false,
      categoryTracked: false,
      daysTracked: 0,
      totalWearsTracked: 0,
      watchesWorn: 0,
      totalBought: 0,
      totalSold: 0,
      topWatchStyle: 'N/A',
      topStyleCount: 0,
      topStyleICON: 'DIVER',
      top1Watch: 'N/A',
      top1WatchWorn: 0,
      topWatch1ICON: 'DIVER',
      top2Watch: 'N/A',
      top2WatchWorn: 0,
      topWatch2ICON: 'DIVER',
      top3Watch: 'N/A',
      top3WatchWorn: 0,
      topWatch3ICON: 'DIVER',
      springWatchTEXT: AnimatedRecapPreviewPage.springNoDataText,
      springWatch: AnimatedRecapPreviewPage.emptyWatchIcon,
      summerWatchTEXT: AnimatedRecapPreviewPage.summerNoDataText,
      summerWatch: AnimatedRecapPreviewPage.emptyWatchIcon,
      autumnWatchTEXT: AnimatedRecapPreviewPage.autumnNoDataText,
      autumnWatch: AnimatedRecapPreviewPage.emptyWatchIcon,
      winterWatchTEXT: AnimatedRecapPreviewPage.winterNoDataText,
      winterWatch: AnimatedRecapPreviewPage.emptyWatchIcon,
      timeSec: now.second.toDouble(),
      timeMin: now.minute.toDouble(),
      timeHour: now.hour.toDouble(),
      timeHourDIG: (now.hour * 60 + now.minute).toDouble(),
      timeDay: DeveloperRewindConfigPage.dayOptions[now.weekday - 1],
      timeDate: now.day.toDouble(),
    );
  }

  String _validIcon(String? icon) {
    if (icon != null && DeveloperRewindConfigPage.watchIconOptions.contains(icon)) {
      return icon;
    }
    return 'DIVER';
  }

  String _validDay(String? day) {
    if (day != null && DeveloperRewindConfigPage.dayOptions.contains(day)) {
      return day;
    }
    return 'MON';
  }

  String _formatNum(double val) {
    return val == val.roundToDouble() ? val.toInt().toString() : val.toString();
  }

  void _applyInputsToForm(AnimatedRecapInputs inputs) {
    _enoughData = inputs.enoughData;
    _categoryTracked = inputs.categoryTracked;
    _daysTrackedCtrl.text = _formatNum(inputs.daysTracked);
    _totalWearsCtrl.text = _formatNum(inputs.totalWearsTracked);
    _watchesWornCtrl.text = _formatNum(inputs.watchesWorn);
    _totalBoughtCtrl.text = _formatNum(inputs.totalBought);
    _totalSoldCtrl.text = _formatNum(inputs.totalSold);

    _topStyleTextCtrl.text = inputs.topWatchStyle;
    _topStyleCountCtrl.text = _formatNum(inputs.topStyleCount);
    _topStyleIcon = _validIcon(inputs.topStyleICON ?? inputs.topWatch1ICON);

    _top1TextCtrl.text = inputs.top1Watch;
    _top1WornCtrl.text = _formatNum(inputs.top1WatchWorn);
    _top1Icon = _validIcon(inputs.topWatch1ICON);

    _top2TextCtrl.text = inputs.top2Watch;
    _top2WornCtrl.text = _formatNum(inputs.top2WatchWorn);
    _top2Icon = _validIcon(inputs.topWatch2ICON);

    _top3TextCtrl.text = inputs.top3Watch;
    _top3WornCtrl.text = _formatNum(inputs.top3WatchWorn);
    _top3Icon = _validIcon(inputs.topWatch3ICON);

    _springTextCtrl.text = inputs.springWatchTEXT;
    _springIcon = _validIcon(inputs.springWatch);

    _summerTextCtrl.text = inputs.summerWatchTEXT;
    _summerIcon = _validIcon(inputs.summerWatch);

    _autumnTextCtrl.text = inputs.autumnWatchTEXT;
    _autumnIcon = _validIcon(inputs.autumnWatch);

    _winterTextCtrl.text = inputs.winterWatchTEXT;
    _winterIcon = _validIcon(inputs.winterWatch);

    _timeSecCtrl.text = _formatNum(inputs.timeSec);
    _timeMinCtrl.text = _formatNum(inputs.timeMin);
    _timeHourCtrl.text = _formatNum(inputs.timeHour);
    _timeHourDigCtrl.text = _formatNum(inputs.timeHourDIG);
    _timeDay = _validDay(inputs.timeDay);
    _timeDateCtrl.text = _formatNum(inputs.timeDate);
  }

  double _parseNum(TextEditingController ctrl) {
    return double.tryParse(ctrl.text.trim()) ?? 0;
  }

  AnimatedRecapInputs _buildCustomInputs() {
    final now = DateTime.now();
    return AnimatedRecapInputs(
      enoughData: _enoughData,
      categoryTracked: _categoryTracked,
      daysTracked: _parseNum(_daysTrackedCtrl),
      totalWearsTracked: _parseNum(_totalWearsCtrl),
      watchesWorn: _parseNum(_watchesWornCtrl),
      totalBought: _parseNum(_totalBoughtCtrl),
      totalSold: _parseNum(_totalSoldCtrl),
      topWatchStyle: _topStyleTextCtrl.text,
      topStyleCount: _parseNum(_topStyleCountCtrl),
      topStyleICON: _topStyleIcon,
      top1Watch: _top1TextCtrl.text,
      top1WatchWorn: _parseNum(_top1WornCtrl),
      topWatch1ICON: _top1Icon,
      top2Watch: _top2TextCtrl.text,
      top2WatchWorn: _parseNum(_top2WornCtrl),
      topWatch2ICON: _top2Icon,
      top3Watch: _top3TextCtrl.text,
      top3WatchWorn: _parseNum(_top3WornCtrl),
      topWatch3ICON: _top3Icon,
      springWatchTEXT: _springTextCtrl.text,
      springWatch: _springIcon,
      summerWatchTEXT: _summerTextCtrl.text,
      summerWatch: _summerIcon,
      autumnWatchTEXT: _autumnTextCtrl.text,
      autumnWatch: _autumnIcon,
      winterWatchTEXT: _winterTextCtrl.text,
      winterWatch: _winterIcon,
      timeSec: _useCurrentDeviceTime ? now.second.toDouble() : _parseNum(_timeSecCtrl),
      timeMin: _useCurrentDeviceTime ? now.minute.toDouble() : _parseNum(_timeMinCtrl),
      timeHour: _useCurrentDeviceTime ? now.hour.toDouble() : _parseNum(_timeHourCtrl),
      timeHourDIG: _useCurrentDeviceTime
          ? (now.hour * 60 + now.minute).toDouble()
          : _parseNum(_timeHourDigCtrl),
      timeDay: _useCurrentDeviceTime
          ? DeveloperRewindConfigPage.dayOptions[now.weekday - 1]
          : _timeDay,
      timeDate: _useCurrentDeviceTime ? now.day.toDouble() : _parseNum(_timeDateCtrl),
    );
  }

  @override
  void dispose() {
    _daysTrackedCtrl.dispose();
    _totalWearsCtrl.dispose();
    _watchesWornCtrl.dispose();
    _totalBoughtCtrl.dispose();
    _totalSoldCtrl.dispose();
    _topStyleTextCtrl.dispose();
    _topStyleCountCtrl.dispose();
    _top1TextCtrl.dispose();
    _top1WornCtrl.dispose();
    _top2TextCtrl.dispose();
    _top2WornCtrl.dispose();
    _top3TextCtrl.dispose();
    _top3WornCtrl.dispose();
    _springTextCtrl.dispose();
    _summerTextCtrl.dispose();
    _autumnTextCtrl.dispose();
    _winterTextCtrl.dispose();
    _timeSecCtrl.dispose();
    _timeMinCtrl.dispose();
    _timeHourCtrl.dispose();
    _timeHourDigCtrl.dispose();
    _timeDateCtrl.dispose();
    super.dispose();
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }

  Widget _buildNumberField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  Widget _buildIconDropdown(
    String label,
    String value,
    ValueChanged<String> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        items: DeveloperRewindConfigPage.watchIconOptions
            .map((icon) => DropdownMenuItem(value: icon, child: Text(icon)))
            .toList(),
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rewind Animation Launcher'),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ElevatedButton.icon(
            icon: const Icon(Icons.play_arrow),
            label: const Text('Launch with Custom Inputs'),
            onPressed: () {
              final custom = _buildCustomInputs();
              Get.to(() => AnimatedRecapPreviewPage(customInputs: custom));
            },
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.watch),
              title: const Text('Use Current Watch Data'),
              subtitle: const Text(
                'Launch the animation using your live 2026 watch database',
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Get.to(() => const AnimatedRecapPreviewPage());
              },
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Load Current Data'),
                onPressed: () {
                  final current = _tryLoadCurrentInputs();
                  if (current != null) {
                    setState(() => _applyInputsToForm(current));
                  } else {
                    Get.snackbar(
                      'Unavailable',
                      'Watch database is not loaded; keeping current form values.',
                      snackPosition: SnackPosition.BOTTOM,
                    );
                  }
                },
              ),
              OutlinedButton(
                child: const Text('Preset: Sample Full'),
                onPressed: () => setState(() => _applyInputsToForm(_sampleInputs())),
              ),
              OutlinedButton(
                child: const Text('Preset: Empty / Low Data'),
                onPressed: () => setState(() => _applyInputsToForm(_emptyInputs())),
              ),
            ],
          ),
          _buildSectionHeader('Flags'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('enoughData'),
            value: _enoughData,
            onChanged: (v) => setState(() => _enoughData = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('categoryTracked'),
            value: _categoryTracked,
            onChanged: (v) => setState(() => _categoryTracked = v),
          ),
          _buildSectionHeader('Summary Stats'),
          _buildNumberField('daysTracked', _daysTrackedCtrl),
          _buildNumberField('totalWearsTracked', _totalWearsCtrl),
          _buildNumberField('watchesWorn', _watchesWornCtrl),
          _buildNumberField('totalBought', _totalBoughtCtrl),
          _buildNumberField('totalSold', _totalSoldCtrl),
          _buildSectionHeader('Top Category / Style'),
          _buildTextField('topStyleTEXT', _topStyleTextCtrl),
          _buildNumberField('topStyleCount', _topStyleCountCtrl),
          _buildIconDropdown(
            'topStyleICON',
            _topStyleIcon,
            (v) => setState(() => _topStyleIcon = v),
          ),
          _buildSectionHeader('Top 1 Watch'),
          _buildTextField('top1WatchTEXT', _top1TextCtrl),
          _buildNumberField('top1WatchWorn', _top1WornCtrl),
          _buildIconDropdown(
            'topWatch1ICON',
            _top1Icon,
            (v) => setState(() => _top1Icon = v),
          ),
          _buildSectionHeader('Top 2 Watch'),
          _buildTextField('top2WatchTEXT', _top2TextCtrl),
          _buildNumberField('top2WatchWorn', _top2WornCtrl),
          _buildIconDropdown(
            'topWatch2ICON',
            _top2Icon,
            (v) => setState(() => _top2Icon = v),
          ),
          _buildSectionHeader('Top 3 Watch'),
          _buildTextField('top3WatchTEXT', _top3TextCtrl),
          _buildNumberField('top3WatchWorn', _top3WornCtrl),
          _buildIconDropdown(
            'topWatch3ICON',
            _top3Icon,
            (v) => setState(() => _top3Icon = v),
          ),
          _buildSectionHeader('Seasonal Watches'),
          _buildTextField('springWatchTEXT', _springTextCtrl),
          _buildIconDropdown(
            'springWatchICON',
            _springIcon,
            (v) => setState(() => _springIcon = v),
          ),
          _buildTextField('summerWatchTEXT', _summerTextCtrl),
          _buildIconDropdown(
            'summerWatchICON',
            _summerIcon,
            (v) => setState(() => _summerIcon = v),
          ),
          _buildTextField('autumnWatchTEXT', _autumnTextCtrl),
          _buildIconDropdown(
            'autumnWatchICON',
            _autumnIcon,
            (v) => setState(() => _autumnIcon = v),
          ),
          _buildTextField('winterWatchTEXT', _winterTextCtrl),
          _buildIconDropdown(
            'winterWatchICON',
            _winterIcon,
            (v) => setState(() => _winterIcon = v),
          ),
          _buildSectionHeader('Clock / Date Inputs'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Use Current Device Time'),
            value: _useCurrentDeviceTime,
            onChanged: (v) => setState(() => _useCurrentDeviceTime = v),
          ),
          if (!_useCurrentDeviceTime) ...[
            _buildNumberField('timeSec', _timeSecCtrl),
            _buildNumberField('timeMin', _timeMinCtrl),
            _buildNumberField('timeHour', _timeHourCtrl),
            _buildNumberField('timeHourDIG', _timeHourDigCtrl),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DropdownButtonFormField<String>(
                initialValue: _timeDay,
                decoration: const InputDecoration(
                  labelText: 'timeDay',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: DeveloperRewindConfigPage.dayOptions
                    .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _timeDay = v);
                },
              ),
            ),
            _buildNumberField('timeDate', _timeDateCtrl),
          ],
        ],
      ),
    );
  }
}
