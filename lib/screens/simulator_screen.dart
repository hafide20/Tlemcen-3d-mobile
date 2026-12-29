import 'package:material_ui/material_ui.dart';
import '../models/simulation.dart';
import '../state/survey_controller.dart';
import '../theme/app_theme.dart';

class SimulatorScreen extends StatefulWidget {
  final SurveyController controller;

  const SimulatorScreen({super.key, required this.controller});

  @override
  State<SimulatorScreen> createState() => _SimulatorScreenState();
}

class _SimulatorScreenState extends State<SimulatorScreen> {
  final TextEditingController _rawInputCtrl = TextEditingController();

  @override
  void dispose() {
    _rawInputCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final connected = ctrl.isSimConnected;
    final streaming = ctrl.isStreaming;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        // Connection Hero Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: connected
                  ? [
                      AppColors.accentEmerald.withValues(alpha: 0.2),
                      AppColors.bgCard,
                    ]
                  : [
                      AppColors.primaryDark.withValues(alpha: 0.2),
                      AppColors.bgCard,
                    ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: connected
                  ? AppColors.accentEmerald.withValues(alpha: 0.5)
                  : AppColors.borderBright,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: (connected
                              ? AppColors.accentEmerald
                              : AppColors.primary)
                          .withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      connected ? Icons.usb : Icons.usb_off,
                      color: connected
                          ? AppColors.accentEmerald
                          : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'محاكي جهاز الأردوينو (Serial / USB)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          streaming
                              ? 'جاري استقبال القراءات الحية (${ctrl.streamCursor}/28)...'
                              : connected
                                  ? 'متصل بمنفذ المحاكاة @ ${ctrl.baudRate} baud'
                                  : 'غير متصل — اضغط اتصال لبدء المحاكاة',
                          style: TextStyle(
                            fontSize: 12,
                            color: connected
                                ? AppColors.accentEmerald
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (streaming) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: ctrl.streamCursor / 28,
                    minHeight: 7,
                    backgroundColor: AppColors.bgDeep,
                    color: AppColors.accentEmerald,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: connected
                        ? ctrl.disconnectSimulator
                        : ctrl.connectSimulator,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: connected
                          ? AppColors.bgCardElevated
                          : AppColors.primaryDark,
                    ),
                    icon: Icon(connected ? Icons.link_off : Icons.usb, size: 18),
                    label: Text(connected ? 'قطع الاتصال' : 'اتصال بالمحاكي'),
                  ),
                  ElevatedButton.icon(
                    onPressed: streaming ? ctrl.stopStream : ctrl.startStream,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: streaming
                          ? AppColors.accentRed
                          : AppColors.accentEmerald,
                      foregroundColor:
                          streaming ? Colors.white : const Color(0xFF031A13),
                    ),
                    icon: Icon(streaming ? Icons.pause : Icons.play_arrow, size: 18),
                    label: Text(streaming ? 'إيقاف البث' : 'بث حي متتابع'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      ctrl.sendSingleBurstFrame();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تم استقبال إطار كامل (28 قراءة) من المحاكي.'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.bolt, size: 18),
                    label: const Text('إرسال إطار فوري'),
                  ),
                  OutlinedButton.icon(
                    onPressed: ctrl.injectRandomAnomaly,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.accentAmber,
                      side: BorderSide(
                        color: AppColors.accentAmber.withValues(alpha: 0.5),
                      ),
                    ),
                    icon: const Icon(Icons.warning_amber_rounded, size: 18),
                    label: const Text('حقن شذوذ'),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Stream settings (Speed, Noise, Baud rate)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.tune, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'إعدادات الإشارة والتشويش',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                    ),
                  ),
                  DropdownButton<int>(
                    value: ctrl.baudRate,
                    dropdownColor: AppColors.bgCardElevated,
                    underline: const SizedBox.shrink(),
                    style: const TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w700),
                    items: const [
                      DropdownMenuItem(value: 9600, child: Text('9600 baud')),
                      DropdownMenuItem(value: 19200, child: Text('19200 baud')),
                      DropdownMenuItem(value: 115200, child: Text('115200 baud')),
                    ],
                    onChanged: (v) {
                      if (v != null) ctrl.setBaudRate(v);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const SizedBox(
                    width: 88,
                    child: Text('سرعة البث', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ),
                  Expanded(
                    child: Slider(
                      value: ctrl.simIntervalMs.toDouble(),
                      min: 120,
                      max: 1400,
                      onChanged: (v) => ctrl.setSimIntervalMs(v.round()),
                    ),
                  ),
                  SizedBox(
                    width: 58,
                    child: Text(
                      '${ctrl.simIntervalMs} ms',
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.primary, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  const SizedBox(
                    width: 88,
                    child: Text('نسبة التشويش', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ),
                  Expanded(
                    child: Slider(
                      value: ctrl.simNoise,
                      min: 0.0,
                      max: 0.25,
                      activeColor: AppColors.accentAmber,
                      onChanged: ctrl.setSimNoise,
                    ),
                  ),
                  SizedBox(
                    width: 58,
                    child: Text(
                      '±${(ctrl.simNoise * 100).round()}%',
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.accentAmber, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Scenario Picker
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Text(
            'سيناريوهات المسح المحاكاة',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        ...SimulationScenario.values.map((s) {
          final selected = ctrl.simScenario == s;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.14)
                  : AppColors.bgCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: selected ? AppColors.primary : AppColors.border,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                dense: true,
                leading: Icon(
                  selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: selected ? AppColors.primary : AppColors.textMuted,
                ),
                title: Text(
                  s.arabicName,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: selected ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  s.subtitle,
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
                onTap: () => ctrl.setSimScenario(s),
              ),
            ),
          );
        }),

        const SizedBox(height: 12),

        // Manual Raw Serial Frame Paste
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'إدخال إطار Serial خام (28 قيمة مفصولة بفاصلة)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _rawInputCtrl,
                maxLines: 2,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: const InputDecoration(
                  hintText: '210,195,180,165,220,...',
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: ElevatedButton.icon(
                  onPressed: () {
                    final ok = ctrl.ingestRawSerialText(_rawInputCtrl.text);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? 'تم تحليل وتطبيق 28 قراءة من الإطار!'
                              : 'يجب إدخال 28 رقم صالح على الأقل.',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.input, size: 16),
                  label: const Text('تحليل وتطبيق'),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Serial Console Log
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF040811),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderBright),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.terminal, size: 16, color: AppColors.accentEmerald),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'سجل المنفذ التسلسلي (Serial Monitor)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accentEmerald,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: ctrl.clearLogs,
                    child: const Text('مسح', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
              const Divider(height: 10),
              SizedBox(
                height: 180,
                child: ctrl.serialLogs.isEmpty
                    ? const Center(
                        child: Text(
                          'لا توجد رسائل بعد...',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                        ),
                      )
                    : ListView.builder(
                        itemCount: ctrl.serialLogs.length,
                        itemBuilder: (context, idx) {
                          final log = ctrl.serialLogs[idx];
                          final t = log.timestamp;
                          final ts =
                              '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';
                          final color = log.isWarning
                              ? AppColors.accentAmber
                              : log.isIncoming
                                  ? AppColors.accentEmerald
                                  : AppColors.primary;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text(
                              '[$ts] ${log.message}',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                color: color,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
