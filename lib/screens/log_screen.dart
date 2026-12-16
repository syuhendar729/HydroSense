import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/ble_service.dart';
import '../theme.dart';

/// Halaman log komunikasi BLE untuk debugging (diakses lewat Pengaturan).
class LogScreen extends StatefulWidget {
  const LogScreen({super.key, required this.ble});

  final BleService ble;

  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  final _scroll = ScrollController();
  int _lastCount = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom(int count) {
    if (count == _lastCount) return;
    _lastCount = count;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: const Text('Log Debug'),
        centerTitle: true,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        actions: [
          ListenableBuilder(
            listenable: widget.ble,
            builder: (context, _) {
              final logs = widget.ble.debugLogs;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Salin log',
                    onPressed: logs.isEmpty
                        ? null
                        : () {
                            Clipboard.setData(
                              ClipboardData(text: logs.join('\n')),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Log disalin')),
                            );
                          },
                    icon: const Icon(Icons.copy, color: AppTheme.ink),
                  ),
                  IconButton(
                    tooltip: 'Hapus log',
                    onPressed: logs.isEmpty ? null : widget.ble.clearDebugLogs,
                    icon: const Icon(Icons.delete_outline, color: AppTheme.ink),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.ble,
        builder: (_, _) {
          final logs = widget.ble.debugLogs;
          _scrollToBottom(logs.length);
          if (logs.isEmpty) {
            return const Center(
              child: Text(
                'Belum ada log dari ESP32...',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: Color(0xFF64748B),
                ),
              ),
            );
          }
          return ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            itemCount: logs.length,
            itemBuilder: (_, i) {
              final line = logs[i];
              final color = line.contains('] TX_ERR')
                  ? const Color(0xFFF87171)
                  : line.contains('] TX:')
                      ? const Color(0xFF38BDF8)
                      : line.contains('] LOG:')
                          ? const Color(0xFF4ADE80)
                          : const Color(0xFFE2E8F0);
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  line,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    height: 1.4,
                    color: color,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
