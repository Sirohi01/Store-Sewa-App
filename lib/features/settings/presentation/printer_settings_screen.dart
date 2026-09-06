import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/thermal_print_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_widgets.dart';

/// Lets the shopkeeper pick which paired Bluetooth thermal printer the app
/// should send receipts to. Pairing itself happens in Android's own
/// Bluetooth settings — this screen only lists what's already paired.
class PrinterSettingsScreen extends ConsumerStatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  ConsumerState<PrinterSettingsScreen> createState() =>
      _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends ConsumerState<PrinterSettingsScreen> {
  static const _service = ThermalPrintService();

  bool _loading = true;
  List<BluetoothInfo> _devices = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final granted = await _service.requestPermissions();
      if (!granted) {
        if (!mounted) return;
        setState(() {
          _error = context.s.bluetoothPermissionNeeded;
          _loading = false;
        });
        return;
      }

      final devices = await _service.pairedDevices;
      if (!mounted) return;
      setState(() {
        _devices = devices;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = context.s.couldNotLoadPairedPrinters;
        _loading = false;
      });
    }
  }

  Future<void> _select(BluetoothInfo device) async {
    final s = context.s;
    final prefs = ref.read(preferencesProvider);
    await prefs.setThermalPrinter(
      macAddress: device.macAdress,
      name: device.name,
    );
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.printerSaved(device.name))),
    );
  }

  Future<void> _forget() async {
    final prefs = ref.read(preferencesProvider);
    await prefs.clearThermalPrinter();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final prefs = ref.watch(preferencesProvider);
    final savedMac = prefs.thermalPrinterMac;

    return Scaffold(
      appBar: AppBar(title: Text(s.bluetoothPrinter)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    Text(
                      s.pairBluetoothPrinterHint,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (_error != null)
                      Text(
                        _error!,
                        style: Theme.of(context).textTheme.bodyMedium,
                      )
                    else if (_devices.isEmpty)
                      Text(
                        s.noPairedPrinters,
                        style: Theme.of(context).textTheme.bodyMedium,
                      )
                    else
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (final d in _devices) ...[
                              RadioListTile<String>(
                                title: Text(d.name),
                                subtitle: Text(d.macAdress),
                                value: d.macAdress,
                                groupValue: savedMac,
                                onChanged: (_) => _select(d),
                              ),
                              if (d != _devices.last) const Divider(height: 1),
                            ],
                          ],
                        ),
                      ),
                    if (savedMac != null) ...[
                      const SizedBox(height: AppSpacing.lg),
                      OutlinedButton.icon(
                        onPressed: _forget,
                        icon: const Icon(Icons.link_off),
                        label: Text(s.forgetPrinter),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
