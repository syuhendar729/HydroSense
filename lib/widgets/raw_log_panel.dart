import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/ble_service.dart';

/// Panel log mentah (raw) komunikasi BLE dengan ESP32 untuk debugging.
class RawBleLogPanel extends StatefulWidget {
  const RawBleLogPanel({super.key, required this.ble});

  final BleService ble;

  @override
  State<RawBleLogPanel> createState() => _RawBleLogPanelState();
}

class _RawBleLogPanelState extends State<RawBleLogPanel> {
  final _scroll = ScrollController();
  bool _expanded = true;
  int _lastCount = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottomIfNeeded(int count) {
    if (!_expanded || count == _lastCount) return;
    _lastCount = count;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final logs = widget.ble.rawLogs;
    _scrollToBottomIfNeeded(logs.length);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.terminal, size: 16, color: Color(0xFF38BDF8)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'ESP32 Raw Log (${logs.length})',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (logs.isNotEmpty) ...[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Salin log',
                      icon: const Icon(Icons.copy, size: 16, color: Color(0xFF94A3B8)),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: logs.join('\n')));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Raw log disalin')),
                        );
                      },
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Hapus log',
                      icon: const Icon(Icons.delete_outline,
                          size: 16, color: Color(0xFF94A3B8)),
                      onPressed: widget.ble.clearRawLogs,
                    ),
                  ],
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: const Color(0xFF94A3B8),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Container(
              height: 170,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: logs.isEmpty
                  ? const Center(
                      child: Text(
                        'Belum ada data raw dari ESP32...',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scroll,
                      itemCount: logs.length,
                      itemBuilder: (_, i) {
                        final line = logs[i];
                        final color = line.contains('] TX')
                            ? const Color(0xFF38BDF8)
                            : line.contains('] LOG:')
                                ? const Color(0xFF4ADE80)
                                : const Color(0xFFE2E8F0);
                        return Text(
                          line,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            height: 1.35,
                            color: color,
                          ),
                        );
                      },
                    ),
            ),
        ],
      ),
    );
  }
}
